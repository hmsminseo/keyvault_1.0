//! CTAP2 framing for FIDO2 hardware keys.
//!
//! Commands are CBOR maps. hmac-secret is requested at enrollment and
//! evaluated at assertion time. PIN/UV protocols 1 and 2 wrap the PIN
//! token with P-256 ECDH when the authenticator requires it.

use aes::cipher::{BlockCipherDecrypt, BlockCipherEncrypt, KeyInit as AesKeyInit};
use aes::Aes256;
use ciborium::value::Value;
use hmac::{Hmac, KeyInit as HmacKeyInit, Mac};
use p256::elliptic_curve::sec1::ToSec1Point;
use p256::{PublicKey, SecretKey};
use sha2::{Digest, Sha256};
use zeroize::Zeroizing;

use super::crypto;
use super::error::Error;

type HmacSha256 = Hmac<Sha256>;

pub(crate) const CMD_MAKE_CREDENTIAL: u8 = 0x01;
pub(crate) const CMD_GET_ASSERTION: u8 = 0x02;
pub(crate) const CMD_GET_INFO: u8 = 0x04;
pub(crate) const CMD_CLIENT_PIN: u8 = 0x06;

pub(crate) const STATUS_OK: u8 = 0x00;
pub(crate) const STATUS_PIN_REQUIRED: u8 = 0x36;
pub(crate) const STATUS_PIN_INVALID: u8 = 0x31;
pub(crate) const STATUS_DENIED: u8 = 0x27;

const RP_ID: &str = "keyvault.local";

#[derive(Clone, Debug)]
pub(crate) struct MakeCredentialResult {
    pub(crate) credential_id: Vec<u8>,
}

#[derive(Clone, Debug)]
pub(crate) struct AssertionResult {
    pub(crate) credential_id: Vec<u8>,
    pub(crate) hmac_secret: Zeroizing<Vec<u8>>,
}

pub(crate) fn encode_command(cmd: u8, body: &Value) -> Result<Vec<u8>, Error> {
    let mut out = vec![cmd];
    ciborium::ser::into_writer(body, &mut out).map_err(|_| Error::InvalidInput)?;
    Ok(out)
}

pub(crate) fn get_info_command() -> Vec<u8> {
    vec![CMD_GET_INFO]
}

pub(crate) fn client_pin_command(body: &Value) -> Result<Vec<u8>, Error> {
    encode_command(CMD_CLIENT_PIN, body)
}

pub(crate) fn make_credential_command(
    client_data_hash: &[u8; 32],
    user_id: &[u8],
    pin: Option<&PinAuth>,
) -> Result<Vec<u8>, Error> {
    let mut map = vec![
        (
            Value::Integer(1.into()),
            Value::Bytes(client_data_hash.to_vec()),
        ),
        (
            Value::Integer(2.into()),
            Value::Map(vec![
                (Value::Text("id".into()), Value::Text(RP_ID.into())),
                (Value::Text("name".into()), Value::Text("Keyvault".into())),
            ]),
        ),
        (
            Value::Integer(3.into()),
            Value::Map(vec![
                (Value::Text("id".into()), Value::Bytes(user_id.to_vec())),
                (Value::Text("name".into()), Value::Text("vault".into())),
                (
                    Value::Text("displayName".into()),
                    Value::Text("Keyvault".into()),
                ),
            ]),
        ),
        (
            Value::Integer(4.into()),
            Value::Array(vec![Value::Map(vec![
                (Value::Text("type".into()), Value::Text("public-key".into())),
                (Value::Text("alg".into()), Value::Integer((-7).into())),
            ])]),
        ),
        (
            Value::Integer(7.into()),
            Value::Map(vec![(Value::Text("hmac-secret".into()), Value::Bool(true))]),
        ),
    ];
    if let Some(pin) = pin {
        map.push((Value::Integer(8.into()), Value::Bytes(pin.param.clone())));
        map.push((
            Value::Integer(9.into()),
            Value::Integer(pin.protocol.into()),
        ));
    }
    encode_command(CMD_MAKE_CREDENTIAL, &Value::Map(map))
}

pub(crate) fn get_assertion_command(
    client_data_hash: &[u8; 32],
    credential_id: &[u8],
    salt: &[u8; 32],
    shared: &SharedSecret,
    pin: Option<&PinAuth>,
) -> Result<Vec<u8>, Error> {
    let salt_enc = shared.encrypt(salt)?;
    let salt_auth = shared.authenticate(&salt_enc)?;
    let mut extensions = vec![
        (Value::Integer(1.into()), shared.cose_key()),
        (Value::Integer(2.into()), Value::Bytes(salt_enc)),
        (Value::Integer(3.into()), Value::Bytes(salt_auth)),
    ];
    let _ = &mut extensions;
    let mut map = vec![
        (Value::Integer(1.into()), Value::Text(RP_ID.into())),
        (
            Value::Integer(2.into()),
            Value::Bytes(client_data_hash.to_vec()),
        ),
        (
            Value::Integer(3.into()),
            Value::Array(vec![Value::Map(vec![
                (Value::Text("type".into()), Value::Text("public-key".into())),
                (
                    Value::Text("id".into()),
                    Value::Bytes(credential_id.to_vec()),
                ),
            ])]),
        ),
        (
            Value::Integer(4.into()),
            Value::Map(vec![(
                Value::Text("hmac-secret".into()),
                Value::Map(vec![
                    (Value::Integer(1.into()), shared.cose_key()),
                    (
                        Value::Integer(2.into()),
                        Value::Bytes(shared.encrypt(salt)?),
                    ),
                    (
                        Value::Integer(3.into()),
                        Value::Bytes(shared.authenticate(&shared.encrypt(salt)?)?),
                    ),
                ]),
            )]),
        ),
    ];
    if let Some(pin) = pin {
        map.push((Value::Integer(6.into()), Value::Bytes(pin.param.clone())));
        map.push((
            Value::Integer(7.into()),
            Value::Integer(pin.protocol.into()),
        ));
    }
    encode_command(CMD_GET_ASSERTION, &Value::Map(map))
}

pub(crate) fn parse_status(response: &[u8]) -> Result<&[u8], Error> {
    let Some((status, rest)) = response.split_first() else {
        return Err(Error::HardwareUnsupported);
    };
    match *status {
        STATUS_OK => Ok(rest),
        STATUS_PIN_REQUIRED => Err(Error::HardwarePinRequired),
        STATUS_PIN_INVALID => Err(Error::HardwarePinInvalid),
        STATUS_DENIED => Err(Error::HardwareCancelled),
        _ => Err(Error::HardwareUnsupported),
    }
}

pub(crate) fn parse_make_credential(response: &[u8]) -> Result<MakeCredentialResult, Error> {
    let body = parse_status(response)?;
    let value: Value = ciborium::de::from_reader(body).map_err(|_| Error::HardwareUnsupported)?;
    let auth_data = map_bytes(&value, 2).ok_or(Error::HardwareUnsupported)?;
    let credential_id = credential_id_from_auth_data(&auth_data)?;
    let hmac_secret = auth_data_has_hmac_secret(&auth_data);
    if !hmac_secret {
        return Err(Error::HardwareUnsupported);
    }
    let _ = hmac_secret;
    Ok(MakeCredentialResult { credential_id })
}

pub(crate) fn parse_assertion(
    response: &[u8],
    shared: &SharedSecret,
) -> Result<AssertionResult, Error> {
    let body = parse_status(response)?;
    let value: Value = ciborium::de::from_reader(body).map_err(|_| Error::HardwareUnsupported)?;
    let credential_id = credential_id_from_assertion(&value)?;
    let auth_data = map_bytes(&value, 2).ok_or(Error::HardwareUnsupported)?;
    let encrypted = hmac_secret_from_auth_data(&auth_data).ok_or(Error::HardwareUnsupported)?;
    let plain = shared.decrypt(&encrypted)?;
    if plain.len() < 32 {
        return Err(Error::HardwareUnsupported);
    }
    Ok(AssertionResult {
        credential_id,
        hmac_secret: Zeroizing::new(plain[..32].to_vec()),
    })
}

pub(crate) fn parse_get_info(response: &[u8]) -> Result<AuthInfo, Error> {
    let body = parse_status(response)?;
    let value: Value = ciborium::de::from_reader(body).map_err(|_| Error::HardwareUnsupported)?;
    let extensions = map_array_text(&value, 2);
    let client_pin = map_option_bool(&value, 4)
        .or_else(|| option_bool_in_map(&value, "clientPin"))
        .unwrap_or(false);
    let pin_protocols = map_array_u64(&value, 6);
    Ok(AuthInfo {
        hmac_secret: extensions.iter().any(|item| item == "hmac-secret"),
        client_pin,
        pin_protocol: if pin_protocols.contains(&2) { 2 } else { 1 },
    })
}

#[derive(Clone, Debug)]
pub(crate) struct AuthInfo {
    pub(crate) hmac_secret: bool,
    pub(crate) client_pin: bool,
    pub(crate) pin_protocol: u8,
}

#[derive(Clone)]
pub(crate) struct PinAuth {
    pub(crate) protocol: u8,
    pub(crate) param: Vec<u8>,
}

pub(crate) struct SharedSecret {
    protocol: u8,
    aes: Zeroizing<[u8; 32]>,
    hmac: Zeroizing<[u8; 32]>,
    public: PublicKey,
}

impl SharedSecret {
    pub(crate) fn new(protocol: u8, peer: &PublicKey) -> Result<(Self, SecretKey), Error> {
        let secret = random_secret()?;
        let shared = p256::ecdh::diffie_hellman(secret.to_nonzero_scalar(), peer.as_affine());
        let raw = shared.raw_secret_bytes();
        let (aes, hmac) = derive_shared(protocol, raw.as_slice())?;
        Ok((
            Self {
                protocol,
                aes,
                hmac,
                public: secret.public_key(),
            },
            secret,
        ))
    }

    #[cfg(test)]
    pub(crate) fn from_secret(
        protocol: u8,
        secret: SecretKey,
        peer: &PublicKey,
    ) -> Result<Self, Error> {
        let shared = p256::ecdh::diffie_hellman(secret.to_nonzero_scalar(), peer.as_affine());
        let (aes, hmac) = derive_shared(protocol, shared.raw_secret_bytes().as_slice())?;
        Ok(Self {
            protocol,
            aes,
            hmac,
            public: secret.public_key(),
        })
    }

    pub(crate) fn cose_key(&self) -> Value {
        let point = self.public.to_sec1_point(false);
        let bytes = point.as_bytes();
        Value::Map(vec![
            (Value::Integer(1.into()), Value::Integer(2.into())),
            (Value::Integer(3.into()), Value::Integer((-25).into())),
            (Value::Integer((-1).into()), Value::Integer(1.into())),
            (
                Value::Integer((-2).into()),
                Value::Bytes(bytes[1..33].to_vec()),
            ),
            (
                Value::Integer((-3).into()),
                Value::Bytes(bytes[33..65].to_vec()),
            ),
        ])
    }

    pub(crate) fn encrypt(&self, plain: &[u8]) -> Result<Vec<u8>, Error> {
        if !plain.len().is_multiple_of(16) {
            return Err(Error::InvalidInput);
        }
        if self.protocol == 2 {
            let mut iv = [0u8; 16];
            crypto::fill_random(&mut iv)?;
            let ct = aes_cbc_encrypt(&self.aes, &iv, plain)?;
            let mut out = iv.to_vec();
            out.extend_from_slice(&ct);
            Ok(out)
        } else {
            aes_cbc_encrypt(&self.aes, &[0u8; 16], plain)
        }
    }

    pub(crate) fn decrypt(&self, data: &[u8]) -> Result<Vec<u8>, Error> {
        if self.protocol == 2 {
            if data.len() < 32 || !data.len().is_multiple_of(16) {
                return Err(Error::HardwareUnsupported);
            }
            let (iv, ct) = data.split_at(16);
            let iv: [u8; 16] = iv.try_into().map_err(|_| Error::HardwareUnsupported)?;
            aes_cbc_decrypt(&self.aes, &iv, ct)
        } else {
            aes_cbc_decrypt(&self.aes, &[0u8; 16], data)
        }
    }

    pub(crate) fn authenticate(&self, data: &[u8]) -> Result<Vec<u8>, Error> {
        let mut mac = <HmacSha256 as HmacKeyInit>::new_from_slice(self.hmac.as_slice())
            .map_err(|_| Error::InvalidInput)?;
        mac.update(data);
        let full = mac.finalize().into_bytes();
        if self.protocol == 2 {
            Ok(full.to_vec())
        } else {
            Ok(full[..16].to_vec())
        }
    }
}

pub(crate) fn pin_token_request(
    protocol: u8,
    pin: &str,
    peer: &PublicKey,
) -> Result<(Value, SharedSecret), Error> {
    let (shared, _) = SharedSecret::new(protocol, peer)?;
    let hash = Sha256::digest(pin.as_bytes());
    let pin_hash_enc = shared.encrypt(&hash[..16])?;
    let body = Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(protocol.into())),
        (Value::Integer(2.into()), Value::Integer(5.into())),
        (Value::Integer(3.into()), shared.cose_key()),
        (Value::Integer(6.into()), Value::Bytes(pin_hash_enc)),
    ]);
    Ok((body, shared))
}

pub(crate) fn parse_pin_token(
    response: &[u8],
    shared: &SharedSecret,
) -> Result<Zeroizing<Vec<u8>>, Error> {
    let body = parse_status(response)?;
    let value: Value = ciborium::de::from_reader(body).map_err(|_| Error::HardwareUnsupported)?;
    let enc = map_bytes(&value, 2).ok_or(Error::HardwareUnsupported)?;
    Ok(Zeroizing::new(shared.decrypt(&enc)?))
}

pub(crate) fn pin_auth_param(
    protocol: u8,
    token: &[u8],
    client_data_hash: &[u8],
) -> Result<PinAuth, Error> {
    let mut mac =
        <HmacSha256 as HmacKeyInit>::new_from_slice(token).map_err(|_| Error::InvalidInput)?;
    mac.update(client_data_hash);
    let full = mac.finalize().into_bytes();
    Ok(PinAuth {
        protocol,
        param: if protocol == 2 {
            full.to_vec()
        } else {
            full[..16].to_vec()
        },
    })
}

pub(crate) fn client_pin_get_key_agreement(protocol: u8) -> Value {
    Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(protocol.into())),
        (Value::Integer(2.into()), Value::Integer(2.into())),
    ])
}

pub(crate) fn parse_key_agreement(response: &[u8]) -> Result<PublicKey, Error> {
    let body = parse_status(response)?;
    let value: Value = ciborium::de::from_reader(body).map_err(|_| Error::HardwareUnsupported)?;
    cose_to_public(map_value(&value, 1).ok_or(Error::HardwareUnsupported)?)
}

fn random_secret() -> Result<SecretKey, Error> {
    let mut bytes = [0u8; 32];
    crypto::fill_random(&mut bytes)?;
    SecretKey::from_slice(&bytes).map_err(|_| Error::InvalidInput)
}

fn aes_cbc_encrypt(key: &[u8; 32], iv: &[u8; 16], plain: &[u8]) -> Result<Vec<u8>, Error> {
    if !plain.len().is_multiple_of(16) {
        return Err(Error::InvalidInput);
    }
    let cipher = Aes256::new_from_slice(key).map_err(|_| Error::InvalidInput)?;
    let mut out = plain.to_vec();
    let mut prev = *iv;
    for chunk in out.chunks_exact_mut(16) {
        for i in 0..16 {
            chunk[i] ^= prev[i];
        }
        let mut block = [0u8; 16];
        block.copy_from_slice(chunk);
        cipher.encrypt_block((&mut block).into());
        chunk.copy_from_slice(&block);
        prev.copy_from_slice(&block);
    }
    Ok(out)
}

fn aes_cbc_decrypt(key: &[u8; 32], iv: &[u8; 16], data: &[u8]) -> Result<Vec<u8>, Error> {
    if !data.len().is_multiple_of(16) {
        return Err(Error::HardwareUnsupported);
    }
    let cipher = Aes256::new_from_slice(key).map_err(|_| Error::InvalidInput)?;
    let mut out = data.to_vec();
    let mut prev = *iv;
    for chunk in out.chunks_exact_mut(16) {
        let mut block = [0u8; 16];
        block.copy_from_slice(chunk);
        cipher.decrypt_block((&mut block).into());
        for i in 0..16 {
            block[i] ^= prev[i];
        }
        prev.copy_from_slice(chunk);
        chunk.copy_from_slice(&block);
    }
    Ok(out)
}

type SharedKeys = (Zeroizing<[u8; 32]>, Zeroizing<[u8; 32]>);

fn derive_shared(protocol: u8, secret: &[u8]) -> Result<SharedKeys, Error> {
    let mut aes = Zeroizing::new([0u8; 32]);
    let mut hmac = Zeroizing::new([0u8; 32]);
    if protocol == 2 {
        let hk = hkdf::Hkdf::<Sha256>::new(Some(&[0u8; 32]), secret);
        hk.expand(b"CTAP2 HMAC key", hmac.as_mut())
            .map_err(|_| Error::InvalidInput)?;
        hk.expand(b"CTAP2 AES key", aes.as_mut())
            .map_err(|_| Error::InvalidInput)?;
    } else {
        let digest = Sha256::digest(secret);
        aes.copy_from_slice(&digest);
        hmac.copy_from_slice(&digest);
    }
    Ok((aes, hmac))
}

fn credential_id_from_auth_data(auth_data: &[u8]) -> Result<Vec<u8>, Error> {
    if auth_data.len() < 55 {
        return Err(Error::HardwareUnsupported);
    }
    let len = u16::from_be_bytes([auth_data[53], auth_data[54]]) as usize;
    let start: usize = 55;
    let end = start.checked_add(len).ok_or(Error::HardwareUnsupported)?;
    if auth_data.len() < end {
        return Err(Error::HardwareUnsupported);
    }
    Ok(auth_data[start..end].to_vec())
}

fn auth_data_has_hmac_secret(auth_data: &[u8]) -> bool {
    hmac_secret_from_auth_data(auth_data).is_some() || extensions_flag(auth_data)
}

fn extensions_flag(auth_data: &[u8]) -> bool {
    auth_data.len() > 32 && auth_data[32] & 0x80 != 0
}

fn hmac_secret_from_auth_data(auth_data: &[u8]) -> Option<Vec<u8>> {
    if auth_data.len() < 37 || auth_data[32] & 0x80 == 0 {
        return None;
    }
    let mut offset = 37;
    if auth_data[32] & 0x40 != 0 {
        if auth_data.len() < 55 {
            return None;
        }
        let len = u16::from_be_bytes([auth_data[53], auth_data[54]]) as usize;
        offset = 55 + len;
        // skip COSE key: parse CBOR length roughly by decoding
        let rest = auth_data.get(offset..)?;
        let mut cursor = rest;
        let _: Value = ciborium::de::from_reader(&mut cursor).ok()?;
        offset = auth_data.len() - cursor.len();
    }
    let ext: Value = ciborium::de::from_reader(auth_data.get(offset..)?).ok()?;
    map_bytes(&ext, -1).or_else(|| text_bytes(&ext, "hmac-secret"))
}

fn credential_id_from_assertion(value: &Value) -> Result<Vec<u8>, Error> {
    let cred = map_value(value, 1).ok_or(Error::HardwareUnsupported)?;
    text_bytes(cred, "id").ok_or(Error::HardwareUnsupported)
}

fn map_value(value: &Value, key: i128) -> Option<&Value> {
    let Value::Map(entries) = value else {
        return None;
    };
    entries.iter().find_map(|(k, v)| match k {
        Value::Integer(n) if i128::from(*n) == key => Some(v),
        _ => None,
    })
}

fn map_bytes(value: &Value, key: i128) -> Option<Vec<u8>> {
    match map_value(value, key)? {
        Value::Bytes(bytes) => Some(bytes.clone()),
        _ => None,
    }
}

fn text_bytes(value: &Value, key: &str) -> Option<Vec<u8>> {
    let Value::Map(entries) = value else {
        return None;
    };
    entries.iter().find_map(|(k, v)| match (k, v) {
        (Value::Text(text), Value::Bytes(bytes)) if text == key => Some(bytes.clone()),
        _ => None,
    })
}

fn map_array_text(value: &Value, key: i128) -> Vec<String> {
    match map_value(value, key) {
        Some(Value::Array(items)) => items
            .iter()
            .filter_map(|item| match item {
                Value::Text(text) => Some(text.clone()),
                _ => None,
            })
            .collect(),
        _ => Vec::new(),
    }
}

fn map_array_u64(value: &Value, key: i128) -> Vec<u64> {
    match map_value(value, key) {
        Some(Value::Array(items)) => items
            .iter()
            .filter_map(|item| match item {
                Value::Integer(n) => u64::try_from(i128::from(*n)).ok(),
                _ => None,
            })
            .collect(),
        _ => Vec::new(),
    }
}

fn map_option_bool(value: &Value, key: i128) -> Option<bool> {
    match map_value(value, key)? {
        Value::Map(entries) => entries.iter().find_map(|(k, v)| match (k, v) {
            (Value::Text(text), Value::Bool(flag)) if text == "clientPin" => Some(*flag),
            _ => None,
        }),
        Value::Bool(flag) => Some(*flag),
        _ => None,
    }
}

fn option_bool_in_map(value: &Value, name: &str) -> Option<bool> {
    let options = map_value(value, 4)?;
    let Value::Map(entries) = options else {
        return None;
    };
    entries.iter().find_map(|(k, v)| match (k, v) {
        (Value::Text(text), Value::Bool(flag)) if text == name => Some(*flag),
        _ => None,
    })
}

fn cose_to_public(value: &Value) -> Result<PublicKey, Error> {
    let x = map_bytes(value, -2).ok_or(Error::HardwareUnsupported)?;
    let y = map_bytes(value, -3).ok_or(Error::HardwareUnsupported)?;
    if x.len() != 32 || y.len() != 32 {
        return Err(Error::HardwareUnsupported);
    }
    let mut sec1 = vec![0x04];
    sec1.extend_from_slice(&x);
    sec1.extend_from_slice(&y);
    PublicKey::from_sec1_bytes(&sec1).map_err(|_| Error::HardwareUnsupported)
}

/// In-memory CTAP2 authenticator used by unit tests.
#[cfg(test)]
pub(crate) struct MockAuthenticator {
    cred_random: [u8; 32],
    credential_id: Vec<u8>,
    pin: Option<String>,
    key: SecretKey,
}

#[cfg(test)]
impl MockAuthenticator {
    pub(crate) fn new() -> Self {
        let mut cred_random = [0u8; 32];
        crypto::fill_random(&mut cred_random).unwrap();
        let mut credential_id = vec![0u8; 16];
        crypto::fill_random(&mut credential_id).unwrap();
        Self {
            cred_random,
            credential_id,
            pin: None,
            key: random_secret().unwrap(),
        }
    }

    pub(crate) fn with_pin(pin: &str) -> Self {
        let mut mock = Self::new();
        mock.pin = Some(pin.to_string());
        mock
    }

    pub(crate) fn credential_id(&self) -> &[u8] {
        &self.credential_id
    }

    pub(crate) fn hmac_for_salt(&self, salt: &[u8]) -> [u8; 32] {
        let mut mac = <HmacSha256 as HmacKeyInit>::new_from_slice(&self.cred_random).unwrap();
        mac.update(salt);
        mac.finalize().into_bytes().into()
    }

    pub(crate) fn transceive(&self, command: &[u8]) -> Vec<u8> {
        let Some((cmd, body)) = command.split_first() else {
            return vec![0x01];
        };
        match *cmd {
            CMD_GET_INFO => self.get_info(),
            CMD_CLIENT_PIN => self.client_pin(body),
            CMD_MAKE_CREDENTIAL => self.make_credential(body),
            CMD_GET_ASSERTION => self.get_assertion(body),
            _ => vec![0x01],
        }
    }

    fn get_info(&self) -> Vec<u8> {
        let value = Value::Map(vec![
            (
                Value::Integer(1.into()),
                Value::Array(vec![Value::Text("FIDO_2_0".into())]),
            ),
            (
                Value::Integer(2.into()),
                Value::Array(vec![Value::Text("hmac-secret".into())]),
            ),
            (
                Value::Integer(4.into()),
                Value::Map(vec![(
                    Value::Text("clientPin".into()),
                    Value::Bool(self.pin.is_some()),
                )]),
            ),
            (
                Value::Integer(6.into()),
                Value::Array(vec![Value::Integer(1.into()), Value::Integer(2.into())]),
            ),
        ]);
        let mut out = vec![STATUS_OK];
        ciborium::ser::into_writer(&value, &mut out).unwrap();
        out
    }

    fn client_pin(&self, body: &[u8]) -> Vec<u8> {
        let value: Value = ciborium::de::from_reader(body).unwrap();
        let sub = match map_value(&value, 2) {
            Some(Value::Integer(n)) => i128::from(*n),
            _ => return vec![0x01],
        };
        if sub == 2 {
            let cose = cose_from_secret(&self.key);
            let resp = Value::Map(vec![(Value::Integer(1.into()), cose)]);
            let mut out = vec![STATUS_OK];
            ciborium::ser::into_writer(&resp, &mut out).unwrap();
            return out;
        }
        if sub == 5 {
            let Some(pin) = &self.pin else {
                return vec![STATUS_PIN_INVALID];
            };
            let protocol = match map_value(&value, 1) {
                Some(Value::Integer(n)) => u8::try_from(i128::from(*n)).unwrap_or(1),
                _ => 1,
            };
            let peer = cose_to_public(map_value(&value, 3).unwrap()).unwrap();
            let shared = SharedSecret::from_secret(protocol, self.key.clone(), &peer).unwrap();
            let enc = map_bytes(&value, 6).unwrap();
            let plain = shared.decrypt(&enc).unwrap();
            let expect = Sha256::digest(pin.as_bytes());
            if plain != expect[..16] {
                return vec![STATUS_PIN_INVALID];
            }
            let token = [0x11u8; 16];
            let token_enc = shared.encrypt(&token).unwrap();
            let resp = Value::Map(vec![(Value::Integer(2.into()), Value::Bytes(token_enc))]);
            let mut out = vec![STATUS_OK];
            ciborium::ser::into_writer(&resp, &mut out).unwrap();
            return out;
        }
        vec![0x01]
    }

    fn make_credential(&self, body: &[u8]) -> Vec<u8> {
        let value: Value = ciborium::de::from_reader(body).unwrap();
        if self.pin.is_some() && map_value(&value, 8).is_none() {
            return vec![STATUS_PIN_REQUIRED];
        }
        let auth_data = attested_auth_data(&self.credential_id, true);
        let resp = Value::Map(vec![
            (Value::Integer(1.into()), Value::Text("packed".into())),
            (Value::Integer(2.into()), Value::Bytes(auth_data)),
            (Value::Integer(3.into()), Value::Map(vec![])),
        ]);
        let mut out = vec![STATUS_OK];
        ciborium::ser::into_writer(&resp, &mut out).unwrap();
        out
    }

    fn get_assertion(&self, body: &[u8]) -> Vec<u8> {
        let value: Value = ciborium::de::from_reader(body).unwrap();
        if self.pin.is_some() && map_value(&value, 6).is_none() {
            return vec![STATUS_PIN_REQUIRED];
        }
        let ext = map_value(&value, 4).unwrap();
        let hmac = text_map(ext, "hmac-secret").unwrap();
        let peer = cose_to_public(map_value(hmac, 1).unwrap()).unwrap();
        let salt_enc = map_bytes(hmac, 2).unwrap();
        // Protocol is not in the hmac-secret map; try protocol 1 then 2 by IV prefix.
        let protocol = if salt_enc.len() == 48 { 2 } else { 1 };
        let shared = SharedSecret::from_secret(protocol, self.key.clone(), &peer).unwrap();
        let salt = shared.decrypt(&salt_enc).unwrap();
        let output = self.hmac_for_salt(&salt);
        let encrypted = shared.encrypt(&output).unwrap();
        let mut auth_data = vec![0u8; 37];
        auth_data[32] = 0x80;
        let extensions = Value::Map(vec![(
            Value::Text("hmac-secret".into()),
            Value::Bytes(encrypted),
        )]);
        ciborium::ser::into_writer(&extensions, &mut auth_data).unwrap();
        let resp = Value::Map(vec![
            (
                Value::Integer(1.into()),
                Value::Map(vec![
                    (Value::Text("type".into()), Value::Text("public-key".into())),
                    (
                        Value::Text("id".into()),
                        Value::Bytes(self.credential_id.clone()),
                    ),
                ]),
            ),
            (Value::Integer(2.into()), Value::Bytes(auth_data)),
            (Value::Integer(3.into()), Value::Bytes(vec![0u8; 8])),
        ]);
        let mut out = vec![STATUS_OK];
        ciborium::ser::into_writer(&resp, &mut out).unwrap();
        out
    }
}

#[cfg(test)]
fn cose_from_secret(secret: &SecretKey) -> Value {
    let point = secret.public_key().to_sec1_point(false);
    let bytes = point.as_bytes();
    Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(2.into())),
        (Value::Integer(3.into()), Value::Integer((-25).into())),
        (Value::Integer((-1).into()), Value::Integer(1.into())),
        (
            Value::Integer((-2).into()),
            Value::Bytes(bytes[1..33].to_vec()),
        ),
        (
            Value::Integer((-3).into()),
            Value::Bytes(bytes[33..65].to_vec()),
        ),
    ])
}

#[cfg(test)]
fn attested_auth_data(credential_id: &[u8], hmac: bool) -> Vec<u8> {
    let mut auth = vec![0u8; 37];
    auth[32] = 0x40 | if hmac { 0x80 } else { 0 };
    auth.extend_from_slice(&[0u8; 16]);
    auth.extend_from_slice(&(credential_id.len() as u16).to_be_bytes());
    auth.extend_from_slice(credential_id);
    // minimal COSE EC2 key
    let cose = Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(2.into())),
        (Value::Integer(3.into()), Value::Integer((-7).into())),
        (Value::Integer((-1).into()), Value::Integer(1.into())),
        (Value::Integer((-2).into()), Value::Bytes(vec![1u8; 32])),
        (Value::Integer((-3).into()), Value::Bytes(vec![2u8; 32])),
    ]);
    ciborium::ser::into_writer(&cose, &mut auth).unwrap();
    if hmac {
        let ext = Value::Map(vec![(Value::Text("hmac-secret".into()), Value::Bool(true))]);
        ciborium::ser::into_writer(&ext, &mut auth).unwrap();
    }
    auth
}

#[cfg(test)]
fn text_map<'a>(value: &'a Value, key: &str) -> Option<&'a Value> {
    let Value::Map(entries) = value else {
        return None;
    };
    entries.iter().find_map(|(k, v)| match k {
        Value::Text(text) if text == key => Some(v),
        _ => None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mock_make_credential_and_assertion_round_trip_hmac_secret() {
        let mock = MockAuthenticator::new();
        let info = parse_get_info(&mock.transceive(&get_info_command())).unwrap();
        assert!(info.hmac_secret);
        let mut hash = [0u8; 32];
        crypto::fill_random(&mut hash).unwrap();
        let made = parse_make_credential(
            &mock.transceive(&make_credential_command(&hash, b"user", None).unwrap()),
        )
        .unwrap();
        assert_eq!(made.credential_id, mock.credential_id());
        let peer_resp =
            mock.transceive(&client_pin_command(&client_pin_get_key_agreement(1)).unwrap());
        let peer = parse_key_agreement(&peer_resp).unwrap();
        let (shared, _) = SharedSecret::new(1, &peer).unwrap();
        let salt = [7u8; 32];
        let asserted = parse_assertion(
            &mock.transceive(
                &get_assertion_command(&hash, made.credential_id.as_slice(), &salt, &shared, None)
                    .unwrap(),
            ),
            &shared,
        )
        .unwrap();
        assert_eq!(asserted.hmac_secret.as_slice(), mock.hmac_for_salt(&salt));
    }

    #[test]
    fn pin_protocol_rejects_a_wrong_pin() {
        let mock = MockAuthenticator::with_pin("123456");
        let peer = parse_key_agreement(
            &mock.transceive(&client_pin_command(&client_pin_get_key_agreement(2)).unwrap()),
        )
        .unwrap();
        let (body, shared) = pin_token_request(2, "000000", &peer).unwrap();
        let response = mock.transceive(&client_pin_command(&body).unwrap());
        assert_eq!(
            parse_pin_token(&response, &shared).unwrap_err(),
            Error::HardwarePinInvalid
        );
    }
}
