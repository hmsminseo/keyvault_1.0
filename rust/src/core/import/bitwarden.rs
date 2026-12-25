//! Bitwarden CSV, plain JSON, and password-protected encrypted JSON.

use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use zeroize::Zeroize;

use super::super::csv;
use super::super::error::Error;
use super::kcrypto::{
    aes256_cbc_decrypt, hkdf_expand_sha256, hmac_equal, hmac_sha256, pbkdf2_sha256, pkcs7_unpad,
    sha256,
};
use super::{empty_parsed, json_str, push_extra, push_login_tagged, ImportSource, ParsedImport};
use std::collections::HashMap;

pub(crate) fn encrypted_kind(text: &str) -> Option<EncryptedKind> {
    let trimmed = text.trim_start_matches('\u{feff}').trim_start();
    if !trimmed.starts_with('{') {
        return None;
    }
    let value: serde_json::Value = serde_json::from_str(trimmed).ok()?;
    if value.get("encrypted").and_then(|flag| flag.as_bool()) != Some(true) {
        return None;
    }
    let password_protected = value
        .get("passwordProtected")
        .and_then(|flag| flag.as_bool())
        .unwrap_or(false);
    let has_salt = value.get("salt").and_then(|v| v.as_str()).is_some();
    let has_validation = value
        .get("encKeyValidation_MAC")
        .or_else(|| value.get("encKeyValidation_DO_NOT_EDIT"))
        .and_then(|v| v.as_str())
        .is_some();
    if !password_protected || !has_salt || !has_validation {
        Some(EncryptedKind::Account)
    } else {
        Some(EncryptedKind::Password)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum EncryptedKind {
    Password,
    Account,
}

pub(crate) fn parse_plain_json(text: &str) -> Result<ParsedImport, Error> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    if let Some(kind) = encrypted_kind(text) {
        return Err(match kind {
            EncryptedKind::Account => Error::BitwardenAccountEncrypted,
            EncryptedKind::Password => Error::NeedsPassword,
        });
    }
    if value.get("data").and_then(|data| data.as_str()).is_some() && value.get("items").is_none() {
        return Err(Error::BitwardenAccountEncrypted);
    }
    parse_items(&value)
}

pub(crate) fn parse_encrypted(text: &str, password: &str) -> Result<ParsedImport, Error> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    match encrypted_kind(text) {
        Some(EncryptedKind::Account) => return Err(Error::BitwardenAccountEncrypted),
        Some(EncryptedKind::Password) => {}
        None => return parse_plain_json(text),
    }
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    let salt = value
        .get("salt")
        .and_then(|v| v.as_str())
        .ok_or(Error::InvalidInput)?;
    let kdf_type = value.get("kdfType").and_then(|v| v.as_u64()).unwrap_or(0);
    let iterations = value
        .get("kdfIterations")
        .and_then(|v| v.as_u64())
        .ok_or(Error::InvalidInput)? as u32;
    let mut master = [0u8; 32];
    match kdf_type {
        0 => {
            if !(5_000..=5_000_000).contains(&iterations) {
                return Err(Error::InvalidInput);
            }
            // Bitwarden uses the UTF-8 bytes of the base64 salt string.
            pbkdf2_sha256(
                password.as_bytes(),
                salt.as_bytes(),
                iterations,
                &mut master,
            );
        }
        1 => {
            let memory = value
                .get("kdfMemory")
                .and_then(|v| v.as_u64())
                .ok_or(Error::InvalidInput)? as u32;
            let parallelism = value
                .get("kdfParallelism")
                .and_then(|v| v.as_u64())
                .ok_or(Error::InvalidInput)? as u32;
            argon2id(
                password.as_bytes(),
                salt.as_bytes(),
                iterations,
                memory,
                parallelism,
                &mut master,
            )?;
        }
        _ => return Err(Error::InvalidInput),
    }
    let mut enc = [0u8; 32];
    let mut mac = [0u8; 32];
    hkdf_expand_sha256(&master, b"enc", &mut enc)?;
    hkdf_expand_sha256(&master, b"mac", &mut mac)?;
    master.zeroize();

    let validation = value
        .get("encKeyValidation_MAC")
        .or_else(|| value.get("encKeyValidation_DO_NOT_EDIT"))
        .and_then(|v| v.as_str())
        .ok_or(Error::InvalidInput)?;
    let data = value
        .get("data")
        .and_then(|v| v.as_str())
        .ok_or(Error::InvalidInput)?;
    if decrypt_enc_string(validation, &enc, &mac).is_err() {
        enc.zeroize();
        mac.zeroize();
        return Err(Error::WrongPassword);
    }
    let mut plain = decrypt_enc_string(data, &enc, &mac).map_err(|_| Error::WrongPassword)?;
    enc.zeroize();
    mac.zeroize();
    let parsed_json: serde_json::Value =
        serde_json::from_slice(&plain).map_err(|_| Error::InvalidInput)?;
    plain.zeroize();
    parse_items(&parsed_json)
}

fn argon2id(
    password: &[u8],
    salt_b64: &[u8],
    iterations: u32,
    memory_mib: u32,
    parallelism: u32,
    out: &mut [u8; 32],
) -> Result<(), Error> {
    let production = (1..=10).contains(&iterations)
        && (15..=256).contains(&memory_mib)
        && (1..=16).contains(&parallelism);
    let fixture = cfg!(test)
        && (1..=10).contains(&iterations)
        && (1..=256).contains(&memory_mib)
        && parallelism > 0;
    if !production && !fixture {
        return Err(Error::InvalidInput);
    }
    let salt = sha256(salt_b64);
    let params = argon2::Params::new(
        memory_mib.saturating_mul(1024),
        iterations,
        parallelism,
        Some(32),
    )
    .map_err(|_| Error::InvalidInput)?;
    let argon = argon2::Argon2::new(argon2::Algorithm::Argon2id, argon2::Version::V0x13, params);
    argon
        .hash_password_into(password, &salt, out)
        .map_err(|_| Error::InvalidInput)
}

fn decrypt_enc_string(value: &str, enc: &[u8; 32], mac_key: &[u8; 32]) -> Result<Vec<u8>, Error> {
    let rest = value.strip_prefix("2.").ok_or(Error::InvalidInput)?;
    let mut parts = rest.split('|');
    let iv_b64 = parts.next().ok_or(Error::InvalidInput)?;
    let ct_b64 = parts.next().ok_or(Error::InvalidInput)?;
    let mac_b64 = parts.next().ok_or(Error::InvalidInput)?;
    if parts.next().is_some() {
        return Err(Error::InvalidInput);
    }
    let iv = STANDARD.decode(iv_b64).map_err(|_| Error::InvalidInput)?;
    let ct = STANDARD.decode(ct_b64).map_err(|_| Error::InvalidInput)?;
    let mac = STANDARD.decode(mac_b64).map_err(|_| Error::InvalidInput)?;
    if iv.len() != 16 {
        return Err(Error::InvalidInput);
    }
    let mut mac_input = iv.clone();
    mac_input.extend_from_slice(&ct);
    let expected = hmac_sha256(mac_key, &mac_input);
    mac_input.zeroize();
    if !hmac_equal(&expected, &mac) {
        return Err(Error::WrongPassword);
    }
    let mut iv_arr = [0u8; 16];
    iv_arr.copy_from_slice(&iv);
    let padded = aes256_cbc_decrypt(enc, &iv_arr, &ct)?;
    pkcs7_unpad(&padded)
}

fn parse_items(value: &serde_json::Value) -> Result<ParsedImport, Error> {
    let items = value
        .get("items")
        .and_then(|items| items.as_array())
        .ok_or(Error::InvalidInput)?;
    let folders = folder_map(value);
    let mut parsed = empty_parsed(ImportSource::Bitwarden);
    for item in items {
        if parsed.logins.len() + parsed.extras.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        if item.get("deletedDate").and_then(|v| v.as_str()).is_some() {
            parsed.skipped += 1;
            continue;
        }
        let tags = item_tags(item, &folders);
        let kind = item.get("type").and_then(|kind| kind.as_u64()).unwrap_or(1);
        let title = json_str(item, "name");
        let notes = json_str(item, "notes");
        match kind {
            1 => {
                let login = item.get("login");
                let username = login
                    .map(|login| json_str(login, "username"))
                    .unwrap_or_default();
                let password = login
                    .map(|login| json_str(login, "password"))
                    .unwrap_or_default();
                let totp = login
                    .map(|login| json_str(login, "totp"))
                    .unwrap_or_default();
                let url = login
                    .and_then(|login| login.get("uris"))
                    .and_then(|uris| uris.as_array())
                    .and_then(|uris| uris.first())
                    .map(|uri| json_str(uri, "uri"))
                    .unwrap_or_default();
                push_login_tagged(
                    &mut parsed,
                    title,
                    username,
                    password,
                    url,
                    notes,
                    totp,
                    tags,
                );
            }
            2 => {
                push_extra(
                    &mut parsed,
                    "note",
                    title,
                    vec![("body".to_string(), notes)],
                    tags,
                );
            }
            3 => {
                let card = item.get("card");
                let holder = card
                    .map(|card| json_str(card, "cardholderName"))
                    .unwrap_or_default();
                let number = card
                    .map(|card| json_str(card, "number"))
                    .unwrap_or_default();
                let month = card
                    .map(|card| json_str(card, "expMonth"))
                    .unwrap_or_default();
                let year = card
                    .map(|card| json_str(card, "expYear"))
                    .unwrap_or_default();
                let expiry = if month.is_empty() && year.is_empty() {
                    String::new()
                } else {
                    format!("{month}/{year}")
                };
                let cvv = card.map(|card| json_str(card, "code")).unwrap_or_default();
                push_extra(
                    &mut parsed,
                    "card",
                    title,
                    vec![
                        ("holder".to_string(), holder),
                        ("number".to_string(), number),
                        ("expiry".to_string(), expiry),
                        ("cvv".to_string(), cvv),
                        ("notes".to_string(), notes),
                    ],
                    tags,
                );
            }
            4 => {
                let identity = item.get("identity");
                let first = identity
                    .map(|identity| json_str(identity, "firstName"))
                    .unwrap_or_default();
                let last = identity
                    .map(|identity| json_str(identity, "lastName"))
                    .unwrap_or_default();
                let email = identity
                    .map(|identity| json_str(identity, "email"))
                    .unwrap_or_default();
                let phone = identity
                    .map(|identity| json_str(identity, "phone"))
                    .unwrap_or_default();
                let address = identity
                    .map(|identity| {
                        [
                            json_str(identity, "address1"),
                            json_str(identity, "city"),
                            json_str(identity, "state"),
                            json_str(identity, "postalCode"),
                            json_str(identity, "country"),
                        ]
                        .into_iter()
                        .filter(|part| !part.trim().is_empty())
                        .collect::<Vec<_>>()
                        .join(", ")
                    })
                    .unwrap_or_default();
                let id_number = identity
                    .map(|identity| {
                        let ssn = json_str(identity, "ssn");
                        if ssn.is_empty() {
                            json_str(identity, "passportNumber")
                        } else {
                            ssn
                        }
                    })
                    .unwrap_or_default();
                push_extra(
                    &mut parsed,
                    "identity",
                    title,
                    vec![
                        ("first_name".to_string(), first),
                        ("last_name".to_string(), last),
                        ("email".to_string(), email),
                        ("phone".to_string(), phone),
                        ("address".to_string(), address),
                        ("id_number".to_string(), id_number),
                        ("notes".to_string(), notes),
                    ],
                    tags,
                );
            }
            _ => {
                parsed.skipped += 1;
            }
        }
    }
    Ok(parsed)
}

fn folder_map(value: &serde_json::Value) -> HashMap<String, String> {
    let mut folders = HashMap::new();
    if let Some(list) = value.get("folders").and_then(|folders| folders.as_array()) {
        for folder in list {
            let id = json_str(folder, "id");
            let name = json_str(folder, "name");
            if !id.is_empty() && !name.is_empty() {
                folders.insert(id, name);
            }
        }
    }
    folders
}

fn item_tags(item: &serde_json::Value, folders: &HashMap<String, String>) -> Vec<String> {
    let mut tags = Vec::new();
    let folder_id = json_str(item, "folderId");
    if let Some(name) = folders.get(&folder_id) {
        tags.push(name.clone());
    }
    tags
}

#[cfg(test)]
pub(crate) fn encrypt_export(plain_json: &str, password: &str, argon: bool) -> String {
    let salt_raw = [7u8; 16];
    let salt = STANDARD.encode(salt_raw);
    let mut master = [0u8; 32];
    let (kdf_type, iterations, memory, parallelism) = if argon {
        argon2id(password.as_bytes(), salt.as_bytes(), 1, 8, 1, &mut master).unwrap();
        (1, 1, Some(8), Some(1))
    } else {
        pbkdf2_sha256(password.as_bytes(), salt.as_bytes(), 5000, &mut master);
        (0, 5000, None, None)
    };
    let mut enc = [0u8; 32];
    let mut mac = [0u8; 32];
    hkdf_expand_sha256(&master, b"enc", &mut enc).unwrap();
    hkdf_expand_sha256(&master, b"mac", &mut mac).unwrap();
    let validation = encrypt_enc_string(b"aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", &enc, &mac);
    let data = encrypt_enc_string(plain_json.as_bytes(), &enc, &mac);
    serde_json::json!({
        "encrypted": true,
        "passwordProtected": true,
        "salt": salt,
        "kdfType": kdf_type,
        "kdfIterations": iterations,
        "kdfMemory": memory,
        "kdfParallelism": parallelism,
        "encKeyValidation_DO_NOT_EDIT": validation,
        "data": data,
    })
    .to_string()
}

#[cfg(test)]
fn encrypt_enc_string(plain: &[u8], enc: &[u8; 32], mac_key: &[u8; 32]) -> String {
    use super::kcrypto::{aes256_cbc_encrypt, pkcs7_pad};
    let iv = [9u8; 16];
    let padded = pkcs7_pad(plain);
    let ct = aes256_cbc_encrypt(enc, &iv, &padded);
    let mut mac_input = iv.to_vec();
    mac_input.extend_from_slice(&ct);
    let mac = hmac_sha256(mac_key, &mac_input);
    format!(
        "2.{}|{}|{}",
        STANDARD.encode(iv),
        STANDARD.encode(ct),
        STANDARD.encode(mac)
    )
}
