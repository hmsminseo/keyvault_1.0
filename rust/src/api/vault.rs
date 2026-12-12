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
use crate::core::vault::{self, Field, ItemDraft, ItemQuery};

pub struct SessionInfo {
    pub session_id: u64,
    pub vault_id: String,
}

pub struct ItemSummary {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub category: String,
    pub favorite: bool,
    pub has_totp: bool,
    pub tags: Vec<String>,
    pub revision: u64,
    pub modified_ms: i64,
}

pub struct FieldValue {
    pub key: String,
    pub value: String,
    pub sensitive: bool,
}

pub struct ItemDetail {
    pub id: String,
    pub category: String,
    pub favorite: bool,
    pub audit_excluded: bool,
    pub tags: Vec<String>,
    pub fields: Vec<FieldValue>,
    pub revision: u64,
    pub modified_ms: i64,
}

pub struct ItemInput {
    pub id: Option<String>,
    pub category: String,
    pub favorite: bool,
    pub audit_excluded: bool,
    pub tags: Vec<String>,
    pub fields: Vec<FieldValue>,
}

pub struct AuditCounts {
    pub weak: u32,
    pub reused: u32,
    pub old: u32,
    pub totp: u32,
    pub excluded: u32,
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
pub fn list_items(
    session_id: u64,
    query: String,
    favorites_only: bool,
    category: Option<String>,
    tag: Option<String>,
) -> Result<Vec<ItemSummary>, String> {
    session::list_items(
        session_id,
        &ItemQuery {
            text: query,
            favorites_only,
            category,
            tag,
        },
    )
    .map(|rows| rows.into_iter().map(summary_out).collect())
    .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_tags(session_id: u64) -> Result<Vec<String>, String> {
    session::item_tags(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn field_template(category: String) -> Result<Vec<FieldValue>, String> {
    vault::blank_fields(&category)
        .map(|fields| fields.into_iter().map(field_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn read_secret(session_id: u64, id: String, key: String) -> Result<String, String> {
    session::get_item(session_id, &id)
        .map(|item| item.value(&key).to_string())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn get_item(session_id: u64, id: String) -> Result<ItemDetail, String> {
    session::get_item(session_id, &id)
        .map(|item| ItemDetail {
            id: item.id,
            category: item.category,
            favorite: item.favorite,
            audit_excluded: item.audit_excluded,
            tags: item.tags,
            fields: item.fields.into_iter().map(field_out).collect(),
            revision: item.revision,
            modified_ms: item.modified_ms,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn save_item(session_id: u64, input: ItemInput) -> Result<String, String> {
    if let Some(secret) = input
        .fields
        .iter()
        .find(|field| field.key == "totp" && !field.value.trim().is_empty())
    {
        totp::totp_code(secret.value.trim(), now_ms() / 1000).map_err(Error::token)?;
    }
    let draft = ItemDraft {
        id: input.id,
        category: input.category,
        favorite: input.favorite,
        tags: input.tags,
        audit_excluded: input.audit_excluded,
        fields: input
            .fields
            .into_iter()
            .map(|field| Field {
                key: field.key,
                value: field.value,
                sensitive: field.sensitive,
            })
            .collect(),
    };
    session::save_item(session_id, draft, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_favorite(session_id: u64, id: String, favorite: bool) -> Result<(), String> {
    session::set_favorite(session_id, &id, favorite, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_audit_excluded(session_id: u64, id: String, excluded: bool) -> Result<(), String> {
    session::set_audit_excluded(session_id, &id, excluded, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_item(session_id: u64, id: String) -> Result<(), String> {
    session::delete_item(session_id, &id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn audit_counts(
    session_id: u64,
    now_ms: i64,
    max_age_days: u32,
) -> Result<AuditCounts, String> {
    session::audit_counts(session_id, now_ms, max_age_days)
        .map(|counts| AuditCounts {
            weak: counts.weak,
            reused: counts.reused,
            old: counts.old,
            totp: counts.totp,
            excluded: counts.excluded,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn audit_items(
    session_id: u64,
    kind: String,
    now_ms: i64,
    max_age_days: u32,
) -> Result<Vec<ItemSummary>, String> {
    session::audit_items(session_id, &kind, now_ms, max_age_days)
        .map(|rows| rows.into_iter().map(summary_out).collect())
        .map_err(Error::token)
}

fn summary_out(row: vault::ItemRow) -> ItemSummary {
    ItemSummary {
        id: row.id,
        title: row.title,
        subtitle: row.subtitle,
        category: row.category,
        favorite: row.favorite,
        has_totp: row.has_totp,
        tags: row.tags,
        revision: row.revision,
        modified_ms: row.modified_ms,
    }
}

fn field_out(field: Field) -> FieldValue {
    FieldValue {
        key: field.key,
        value: field.value,
        sensitive: field.sensitive,
    }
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

#[flutter_rust_bridge::frb(sync)]
pub fn restore_backup(src: String, dest: String, password: String) -> Result<(), String> {
    let password = SecretString::from(password);
    session::restore_backup(Path::new(&src), Path::new(&dest), password).map_err(Error::token)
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
