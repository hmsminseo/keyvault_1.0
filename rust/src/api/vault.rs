//! Thin bridge. Dart draws the screens. These functions only move
//! already-checked values into the core and back.

use std::path::Path;

use secrecy::SecretString;
use zeroize::Zeroize;

use crate::core::crypto::{self, VaultKey};
use crate::core::error::Error;
use crate::core::format::now_ms;
use crate::core::generator::{self, PasswordOptions};
use crate::core::session;
use crate::core::strength;
use crate::core::totp;
use crate::core::vault::LoginDraft;

pub struct SessionInfo {
    pub session_id: u64,
    pub vault_id: String,
}

pub struct LoginSummary {
    pub id: String,
    pub title: String,
    pub username: String,
    pub url: String,
    pub has_totp: bool,
    pub revision: u64,
    pub modified_ms: i64,
}

pub struct LoginDetail {
    pub id: String,
    pub title: String,
    pub username: String,
    pub password: String,
    pub url: String,
    pub notes: String,
    pub totp: Option<String>,
    pub revision: u64,
    pub modified_ms: i64,
}

pub struct LoginInput {
    pub id: Option<String>,
    pub title: String,
    pub username: String,
    pub password: String,
    pub url: String,
    pub notes: String,
    pub totp: Option<String>,
}

pub struct TotpView {
    pub code: String,
    pub period: u16,
    pub seconds_remaining: u16,
}

pub struct PasswordRequest {
    pub length: u16,
    pub lower: bool,
    pub upper: bool,
    pub digits: bool,
    pub symbols: bool,
    pub exclude_ambiguous: bool,
}

pub async fn create_vault(path: String, password: String) -> Result<SessionInfo, String> {
    let password = SecretString::from(password);
    session::create_session(Path::new(&path), password, now_ms())
        .and_then(info)
        .map_err(Error::token)
}

pub async fn unlock_vault(path: String, password: String) -> Result<SessionInfo, String> {
    let password = SecretString::from(password);
    session::unlock_session(Path::new(&path), password, now_ms())
        .and_then(info)
        .map_err(Error::token)
}

pub fn unlock_with_key(path: String, mut vault_key: Vec<u8>) -> Result<SessionInfo, String> {
    let key = VaultKey::from_bytes(&vault_key).map_err(Error::token)?;
    vault_key.zeroize();
    session::unlock_with_vault_key(Path::new(&path), key)
        .and_then(info)
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn lock_vault(session_id: u64) {
    session::lock_session(session_id);
}

#[flutter_rust_bridge::frb(sync)]
pub fn copy_vault_key(session_id: u64) -> Result<Vec<u8>, String> {
    session::copy_vault_key(session_id).map_err(Error::token)
}

pub async fn change_master_password(session_id: u64, new_password: String) -> Result<(), String> {
    let new_password = SecretString::from(new_password);
    session::change_master_password(session_id, new_password).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_logins(session_id: u64, query: String) -> Result<Vec<LoginSummary>, String> {
    session::list_logins(session_id, &query)
        .map(|rows| {
            rows.into_iter()
                .map(|row| LoginSummary {
                    id: row.id,
                    title: row.title,
                    username: row.username,
                    url: row.url,
                    has_totp: row.has_totp,
                    revision: row.revision,
                    modified_ms: row.modified_ms,
                })
                .collect()
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn get_login(session_id: u64, id: String) -> Result<LoginDetail, String> {
    session::get_login(session_id, &id)
        .map(|mut item| {
            let view = LoginDetail {
                id: item.id.clone(),
                title: item.title.clone(),
                username: item.username.clone(),
                password: item.password.clone(),
                url: item.url.clone(),
                notes: item.notes.clone(),
                totp: item.totp.clone(),
                revision: item.revision,
                modified_ms: item.modified_ms,
            };
            item.password.zeroize();
            item.notes.zeroize();
            if let Some(secret) = &mut item.totp {
                secret.zeroize();
            }
            view
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn save_login(session_id: u64, input: LoginInput) -> Result<String, String> {
    let totp = input.totp.and_then(|value| {
        let trimmed = value.trim().to_string();
        if trimmed.is_empty() {
            None
        } else {
            Some(trimmed)
        }
    });
    if let Some(secret) = &totp {
        totp::totp_code(secret, now_ms() / 1000).map_err(Error::token)?;
    }
    let draft = LoginDraft {
        id: input.id,
        title: input.title,
        username: input.username,
        password: input.password,
        url: input.url,
        notes: input.notes,
        totp,
    };
    session::save_login(session_id, draft, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_login(session_id: u64, id: String) -> Result<(), String> {
    session::delete_login(session_id, &id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn generate_password(request: PasswordRequest) -> Result<String, String> {
    generator::generate_password(&PasswordOptions {
        length: request.length,
        lower: request.lower,
        upper: request.upper,
        digits: request.digits,
        symbols: request.symbols,
        exclude_ambiguous: request.exclude_ambiguous,
    })
    .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn generate_passphrase(words: u16, separator: String) -> Result<String, String> {
    generator::generate_passphrase(words, &separator).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn password_strength(mut password: String) -> u8 {
    let score = strength::password_strength(&password);
    password.zeroize();
    score
}

#[flutter_rust_bridge::frb(sync)]
pub fn totp_now(secret: String, unix_seconds: i64) -> Result<TotpView, String> {
    totp::totp_code(&secret, unix_seconds)
        .map(|code| TotpView {
            code: code.code,
            period: code.period,
            seconds_remaining: code.seconds_remaining,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn export_vault(session_id: u64, dest: String) -> Result<(), String> {
    session::export_vault(session_id, Path::new(&dest)).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn import_vault(src: String, dest: String) -> Result<(), String> {
    session::import_vault(Path::new(&src), Path::new(&dest)).map_err(Error::token)
}

fn info(id: u64) -> Result<SessionInfo, Error> {
    Ok(SessionInfo {
        session_id: id,
        vault_id: session::vault_id(id)?,
    })
}

// Silence a warning if a future edit stops calling the crypto module from
// this file. The constant is the length the UI explains.
#[flutter_rust_bridge::frb(sync)]
pub fn minimum_master_length() -> u16 {
    crypto::MIN_MASTER_CHARS as u16
}
