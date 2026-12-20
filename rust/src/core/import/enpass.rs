//! Enpass JSON and encrypted vault.enpassdb / .enpassbackup.

use zeroize::Zeroize;

use super::super::csv;
use super::super::error::Error;
use super::kcrypto::{aes256_gcm_decrypt, hex_decode, pbkdf2_sha512};
use super::sqlcipher;
use super::sqlite::{self, SqlValue, SqliteDb};
use super::zip;
use super::{empty_parsed, first_nonempty, json_str, push_login, ImportSource, ParsedImport};

const ITER_FALLBACKS: [u32; 3] = [320_000, 100_000, 24_000];

pub(crate) fn looks_encrypted(bytes: &[u8]) -> bool {
    zip::is_zip(bytes) || (!bytes.is_empty() && std::str::from_utf8(bytes).is_err())
}

pub(crate) fn inspect_needs_keyfile() -> bool {
    true
}

pub(crate) fn parse_json(text: &str) -> Result<ParsedImport, Error> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    let items = value
        .get("items")
        .and_then(|items| items.as_array())
        .ok_or(Error::InvalidInput)?;
    let mut parsed = empty_parsed(ImportSource::Enpass);
    for item in items {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        let category = json_str(item, "category").to_ascii_lowercase();
        let template = json_str(item, "template").to_ascii_lowercase();
        let looks_login = category.is_empty()
            || category.contains("login")
            || category.contains("password")
            || template.contains("login")
            || item.get("fields").is_some();
        if !looks_login {
            parsed.skipped += 1;
            continue;
        }
        let title = first_nonempty(&[json_str(item, "title"), json_str(item, "name")]);
        let mut username = String::new();
        let mut password = String::new();
        let mut url = String::new();
        let mut totp = String::new();
        if let Some(fields) = item.get("fields").and_then(|fields| fields.as_array()) {
            for field in fields {
                let kind = first_nonempty(&[
                    json_str(field, "type"),
                    json_str(field, "label"),
                    json_str(field, "name"),
                ])
                .to_ascii_lowercase();
                let value = json_str(field, "value");
                if username.is_empty()
                    && (kind.contains("user") || kind.contains("email") || kind == "login")
                {
                    username = value;
                } else if password.is_empty() && kind.contains("password") {
                    password = value;
                } else if url.is_empty() && (kind.contains("url") || kind.contains("website")) {
                    url = value;
                } else if totp.is_empty() && (kind.contains("totp") || kind.contains("otp")) {
                    totp = value;
                }
            }
        }
        if username.is_empty() {
            username = json_str(item, "username");
        }
        if password.is_empty() {
            password = json_str(item, "password");
        }
        if url.is_empty() {
            url = first_nonempty(&[json_str(item, "url"), json_str(item, "website")]);
        }
        let notes = first_nonempty(&[json_str(item, "note"), json_str(item, "notes")]);
        if password.is_empty() && username.is_empty() && url.is_empty() {
            parsed.skipped += 1;
            continue;
        }
        push_login(&mut parsed, title, username, password, url, notes, totp);
    }
    Ok(parsed)
}

pub(crate) fn parse_encrypted(
    bytes: &[u8],
    password: &str,
    keyfile: Option<&[u8]>,
) -> Result<ParsedImport, Error> {
    let vaults = extract_vaults(bytes)?;
    let mut secret = password.as_bytes().to_vec();
    if let Some(keyfile) = keyfile {
        secret.extend_from_slice(&keyfile_material(keyfile)?);
    }
    let mut merged = empty_parsed(ImportSource::Enpass);
    let mut opened = 0usize;
    let mut last = Error::WrongPassword;
    let mut stage_err = None;
    for vault in vaults {
        match open_vault(&vault, &secret) {
            Ok(parsed) => {
                merged.logins.extend(parsed.logins);
                merged.skipped = merged.skipped.saturating_add(parsed.skipped);
                merged.warnings.extend(parsed.warnings);
                opened += 1;
            }
            Err(err @ (Error::InvalidInputStage(_) | Error::InvalidInputDetail(_))) => {
                stage_err = Some(err);
            }
            Err(err) => last = err,
        }
    }
    secret.zeroize();
    if opened > 0 {
        Ok(merged)
    } else if let Some(err) = stage_err {
        Err(err)
    } else {
        Err(last)
    }
}

struct VaultBlob {
    db: Vec<u8>,
    vault_json: Option<Vec<u8>>,
    sync_header: bool,
}

fn extract_vaults(bytes: &[u8]) -> Result<Vec<VaultBlob>, Error> {
    if zip::is_zip(bytes) {
        let entries = zip::list_entry_suffixes(
            bytes,
            &[
                "vault.enpassdb",
                ".enpassdb",
                ".enpassvault",
                ".enpassdbsync",
            ],
        )?;
        if entries.is_empty() {
            return Err(Error::InvalidInputStage("enpass_zip_no_db"));
        }
        let mut vaults = Vec::new();
        for (path, db) in entries {
            let vault_json = zip::read_sibling(bytes, &path, "vault.json").ok().flatten();
            vaults.push(VaultBlob {
                sync_header: path.to_ascii_lowercase().ends_with(".enpassdbsync"),
                db,
                vault_json,
            });
        }
        return Ok(vaults);
    }
    Ok(vec![VaultBlob {
        db: bytes.to_vec(),
        vault_json: json_from_sync_header(bytes),
        sync_header: true,
    }])
}

fn json_from_sync_header(bytes: &[u8]) -> Option<Vec<u8>> {
    let header = bytes.get(..1024)?;
    let end = header.iter().position(|b| *b == 0).unwrap_or(header.len());
    let text = std::str::from_utf8(&header[..end]).ok()?.trim();
    if text.starts_with('{') {
        Some(text.as_bytes().to_vec())
    } else {
        None
    }
}

fn open_vault(vault: &VaultBlob, secret: &[u8]) -> Result<ParsedImport, Error> {
    match open_db(&vault.db, vault.vault_json.as_deref(), secret) {
        Ok(parsed) => Ok(parsed),
        Err(first) => {
            if vault.db.len() > 1024
                && (vault.sync_header
                    || sqlite::is_sqlite(&vault.db[1024..])
                    || first == Error::WrongPassword)
            {
                let json = vault
                    .vault_json
                    .clone()
                    .or_else(|| json_from_sync_header(&vault.db));
                match open_db(&vault.db[1024..], json.as_deref(), secret) {
                    Ok(parsed) => Ok(parsed),
                    Err(_) => Err(first),
                }
            } else {
                Err(first)
            }
        }
    }
}

fn open_db(db: &[u8], vault_json: Option<&[u8]>, secret: &[u8]) -> Result<ParsedImport, Error> {
    if sqlite::is_sqlite(db) {
        return parse_sqlite(db);
    }
    if db.len() < 1024 {
        return Err(Error::InvalidInputStage("enpass_db_short"));
    }
    let iterations = kdf_iterations(vault_json);
    let salt = db
        .get(..16)
        .ok_or(Error::InvalidInputStage("enpass_db_short"))?;
    let mut last = Error::WrongPassword;
    for rounds in iterations {
        let mut derived = [0u8; 64];
        pbkdf2_sha512(secret, salt, rounds, &mut derived);
        let mut key = [0u8; 32];
        key.copy_from_slice(&derived[..32]);
        derived.zeroize();
        match sqlcipher::decrypt_raw(db, &key) {
            Ok(mut plain) => {
                key.zeroize();
                let parsed = parse_sqlite(&plain);
                plain.zeroize();
                return parsed;
            }
            Err(err) => {
                key.zeroize();
                last = if err == Error::InvalidInput {
                    Error::WrongPassword
                } else {
                    err
                };
            }
        }
    }
    Err(last)
}

fn kdf_iterations(vault_json: Option<&[u8]>) -> Vec<u32> {
    let mut rounds = Vec::new();
    if let Some(bytes) = vault_json {
        if let Ok(text) = std::str::from_utf8(bytes) {
            let text = text.strip_prefix('\u{feff}').unwrap_or(text);
            if let Ok(value) = serde_json::from_str::<serde_json::Value>(text) {
                if let Some(iter) = json_u32(value.get("kdf_iter")) {
                    if iter > 0 && iter <= 5_000_000 {
                        rounds.push(iter);
                    }
                }
            }
        }
    }
    for fallback in ITER_FALLBACKS {
        if !rounds.contains(&fallback) {
            rounds.push(fallback);
        }
    }
    rounds
}

fn json_u32(value: Option<&serde_json::Value>) -> Option<u32> {
    let value = value?;
    if let Some(number) = value.as_u64() {
        return u32::try_from(number).ok();
    }
    value.as_str()?.trim().parse().ok()
}

fn keyfile_material(bytes: &[u8]) -> Result<Vec<u8>, Error> {
    if let Ok(text) = std::str::from_utf8(bytes) {
        let lower = text.to_ascii_lowercase();
        if let Some(start) = lower.find("<key>") {
            if let Some(end) = lower[start + 5..].find("</key>") {
                let hex = text[start + 5..start + 5 + end].trim();
                return hex_decode(hex).ok_or(Error::InvalidInputStage("enpass_keyfile"));
            }
        }
    }
    Ok(bytes.to_vec())
}

fn parse_sqlite(bytes: &[u8]) -> Result<ParsedImport, Error> {
    let db = SqliteDb::open(bytes)?;
    let items = db
        .table("item")
        .map_err(map_missing_table("enpass_sqlite_no_item"))?;
    let fields = db
        .table("itemfield")
        .map_err(map_missing_table("enpass_sqlite_no_itemfield"))?;
    let mut parsed = empty_parsed(ImportSource::Enpass);
    for row in &items.rows {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        let deleted = items.col(row, "deleted").map(SqlValue::as_i64).unwrap_or(0);
        let trashed = items.col(row, "trashed").map(SqlValue::as_i64).unwrap_or(0);
        if deleted != 0 || trashed != 0 {
            parsed.skipped += 1;
            continue;
        }
        let uuid = items
            .col(row, "uuid")
            .map(SqlValue::as_text)
            .unwrap_or_default();
        let title = items
            .col(row, "title")
            .map(SqlValue::as_text)
            .unwrap_or_default();
        let notes = items
            .col(row, "note")
            .map(SqlValue::as_text)
            .unwrap_or_default();
        let item_key = items
            .col(row, "key")
            .map(SqlValue::as_blob)
            .unwrap_or_default();
        let mut username = String::new();
        let mut password = String::new();
        let mut url = String::new();
        let mut totp = String::new();
        for field in &fields.rows {
            let field_deleted = fields
                .col(field, "deleted")
                .map(SqlValue::as_i64)
                .unwrap_or(0);
            if field_deleted != 0 {
                continue;
            }
            let item_uuid = fields
                .col(field, "item_uuid")
                .map(SqlValue::as_text)
                .unwrap_or_default();
            if item_uuid != uuid {
                continue;
            }
            let kind = first_nonempty(&[
                fields
                    .col(field, "type")
                    .map(SqlValue::as_text)
                    .unwrap_or_default(),
                fields
                    .col(field, "label")
                    .map(SqlValue::as_text)
                    .unwrap_or_default(),
            ])
            .to_ascii_lowercase();
            let raw = fields
                .col(field, "value")
                .map(SqlValue::as_text)
                .unwrap_or_default();
            let sensitive = fields
                .col(field, "sensitive")
                .map(SqlValue::as_i64)
                .unwrap_or(0)
                != 0;
            let value = if sensitive {
                decrypt_field(&uuid, &item_key, &raw).unwrap_or_default()
            } else {
                raw
            };
            if username.is_empty()
                && (kind.contains("user") || kind.contains("email") || kind == "login")
            {
                username = value;
            } else if password.is_empty() && kind.contains("password") {
                password = value;
            } else if url.is_empty() && (kind.contains("url") || kind.contains("website")) {
                url = value;
            } else if totp.is_empty() && (kind.contains("totp") || kind.contains("otp")) {
                totp = value;
            }
        }
        if password.is_empty()
            && username.is_empty()
            && url.is_empty()
            && totp.is_empty()
            && notes.trim().is_empty()
        {
            parsed.skipped += 1;
            continue;
        }
        push_login(&mut parsed, title, username, password, url, notes, totp);
    }
    Ok(parsed)
}

fn decrypt_field(uuid: &str, item_key: &[u8], value: &str) -> Result<String, Error> {
    if item_key.len() < 44 {
        return Ok(value.to_string());
    }
    let Some(raw) = hex_decode(value) else {
        return Ok(value.to_string());
    };
    if raw.len() < 16 {
        return Ok(value.to_string());
    }
    let aad = hex_decode(&uuid.replace('-', "")).unwrap_or_default();
    let plain = aes256_gcm_decrypt(&item_key[..32], &item_key[32..44], &raw, &aad)?;
    String::from_utf8(plain).map_err(|_| Error::InvalidInput)
}

fn map_missing_table(stage: &'static str) -> impl Fn(Error) -> Error {
    move |err| match err {
        Error::InvalidInputStage("enpass_sqlite_missing_table") => Error::InvalidInputStage(stage),
        other => other,
    }
}
