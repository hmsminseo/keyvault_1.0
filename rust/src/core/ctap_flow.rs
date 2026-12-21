//! Stateful CTAP2 client used by Flutter. Android only transports bytes.

use std::sync::Mutex;

use super::crypto;
use super::ctap::{
    client_pin_command, client_pin_get_key_agreement, get_assertion_command, get_info_command,
    make_credential_command, parse_assertion, parse_get_info, parse_key_agreement,
    parse_make_credential, parse_pin_token, pin_auth_param, pin_token_request, PinAuth,
    SharedSecret,
};
use super::error::Error;

struct Flow {
    kind: String,
    credential_id: Vec<u8>,
    salt: [u8; 32],
    hash: [u8; 32],
    protocol: u8,
    pin_required: bool,
    shared: Option<SharedSecret>,
    pin_auth: Option<PinAuth>,
    stage: Stage,
}

#[derive(Clone, Copy)]
enum Stage {
    Info,
    KeyAgreement,
    PinToken,
    Operation,
    Done,
}

static FLOW: Mutex<Option<Flow>> = Mutex::new(None);

pub(crate) struct CtapStep {
    pub(crate) done: bool,
    pub(crate) command: Vec<u8>,
    pub(crate) credential_id: Vec<u8>,
    pub(crate) hmac_secret: Vec<u8>,
}

pub(crate) fn start(kind: &str, credential_id: Vec<u8>, salt: Vec<u8>) -> Result<Vec<u8>, Error> {
    if kind != "enroll" && kind != "assert" {
        return Err(Error::InvalidInput);
    }
    let mut salt_bytes = [0u8; 32];
    if kind == "assert" {
        if salt.len() != 32 || credential_id.is_empty() {
            return Err(Error::InvalidInput);
        }
        salt_bytes.copy_from_slice(&salt);
    } else {
        crypto::fill_random(&mut salt_bytes)?;
    }
    let mut hash = [0u8; 32];
    crypto::fill_random(&mut hash)?;
    let command = get_info_command();
    *FLOW.lock().map_err(|_| Error::Io)? = Some(Flow {
        kind: kind.to_string(),
        credential_id,
        salt: salt_bytes,
        hash,
        protocol: 1,
        pin_required: false,
        shared: None,
        pin_auth: None,
        stage: Stage::Info,
    });
    Ok(command)
}

pub(crate) fn current_salt() -> Result<Vec<u8>, Error> {
    let guard = FLOW.lock().map_err(|_| Error::Io)?;
    let flow = guard.as_ref().ok_or(Error::InvalidInput)?;
    Ok(flow.salt.to_vec())
}

pub(crate) fn feed(response: &[u8], pin: &str) -> Result<CtapStep, Error> {
    let mut guard = FLOW.lock().map_err(|_| Error::Io)?;
    let flow = guard.as_mut().ok_or(Error::InvalidInput)?;
    match flow.stage {
        Stage::Info => {
            let info = parse_get_info(response)?;
            if !info.hmac_secret {
                return Err(Error::HardwareUnsupported);
            }
            flow.protocol = info.pin_protocol;
            flow.pin_required = info.client_pin;
            if flow.kind == "assert" || flow.pin_required {
                flow.stage = Stage::KeyAgreement;
                Ok(CtapStep {
                    done: false,
                    command: client_pin_command(&client_pin_get_key_agreement(flow.protocol))?,
                    credential_id: Vec::new(),
                    hmac_secret: Vec::new(),
                })
            } else {
                flow.stage = Stage::Operation;
                Ok(CtapStep {
                    done: false,
                    command: make_credential_command(&flow.hash, b"keyvault", None)?,
                    credential_id: Vec::new(),
                    hmac_secret: Vec::new(),
                })
            }
        }
        Stage::KeyAgreement => {
            let peer = parse_key_agreement(response)?;
            if flow.pin_required {
                if pin.is_empty() {
                    return Err(Error::HardwarePinRequired);
                }
                let (body, shared) = pin_token_request(flow.protocol, pin, &peer)?;
                flow.shared = Some(shared);
                flow.stage = Stage::PinToken;
                Ok(CtapStep {
                    done: false,
                    command: client_pin_command(&body)?,
                    credential_id: Vec::new(),
                    hmac_secret: Vec::new(),
                })
            } else {
                let (shared, _) = SharedSecret::new(flow.protocol, &peer)?;
                let command = get_assertion_command(
                    &flow.hash,
                    &flow.credential_id,
                    &flow.salt,
                    &shared,
                    None,
                )?;
                flow.shared = Some(shared);
                flow.stage = Stage::Operation;
                Ok(CtapStep {
                    done: false,
                    command,
                    credential_id: Vec::new(),
                    hmac_secret: Vec::new(),
                })
            }
        }
        Stage::PinToken => {
            let shared = flow.shared.as_ref().ok_or(Error::InvalidInput)?;
            let token = parse_pin_token(response, shared)?;
            flow.pin_auth = Some(pin_auth_param(flow.protocol, &token, &flow.hash)?);
            flow.stage = Stage::Operation;
            let command = if flow.kind == "enroll" {
                make_credential_command(&flow.hash, b"keyvault", flow.pin_auth.as_ref())?
            } else {
                get_assertion_command(
                    &flow.hash,
                    &flow.credential_id,
                    &flow.salt,
                    flow.shared.as_ref().ok_or(Error::InvalidInput)?,
                    flow.pin_auth.as_ref(),
                )?
            };
            Ok(CtapStep {
                done: false,
                command,
                credential_id: Vec::new(),
                hmac_secret: Vec::new(),
            })
        }
        Stage::Operation => {
            if flow.kind == "enroll" {
                let made = parse_make_credential(response)?;
                flow.credential_id = made.credential_id.clone();
                // Enrollment still needs an assertion to obtain hmac-secret for the slot salt.
                let peer_needed = flow.shared.is_none();
                if peer_needed {
                    flow.kind = "assert-after-enroll".to_string();
                    flow.stage = Stage::KeyAgreement;
                    return Ok(CtapStep {
                        done: false,
                        command: client_pin_command(&client_pin_get_key_agreement(flow.protocol))?,
                        credential_id: Vec::new(),
                        hmac_secret: Vec::new(),
                    });
                }
                let command = get_assertion_command(
                    &flow.hash,
                    &flow.credential_id,
                    &flow.salt,
                    flow.shared.as_ref().ok_or(Error::InvalidInput)?,
                    flow.pin_auth.as_ref(),
                )?;
                flow.kind = "assert".to_string();
                Ok(CtapStep {
                    done: false,
                    command,
                    credential_id: Vec::new(),
                    hmac_secret: Vec::new(),
                })
            } else {
                let shared = flow.shared.as_ref().ok_or(Error::InvalidInput)?;
                let asserted = parse_assertion(response, shared)?;
                flow.stage = Stage::Done;
                Ok(CtapStep {
                    done: true,
                    command: Vec::new(),
                    credential_id: if asserted.credential_id.is_empty() {
                        flow.credential_id.clone()
                    } else {
                        asserted.credential_id
                    },
                    hmac_secret: asserted.hmac_secret.to_vec(),
                })
            }
        }
        Stage::Done => Err(Error::InvalidInput),
    }
}
