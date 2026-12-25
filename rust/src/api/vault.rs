//! Thin bridge. Dart draws the screens. These functions only move
//! already-checked values into the core and back.

use std::path::Path;

use secrecy::SecretString;
use zeroize::Zeroize;

use crate::core::autofill::{self, SavedApp, SavedWeb};
use crate::core::crypto::{self, VaultKey};
use crate::core::error::Error;
use crate::core::folder;
use crate::core::format::now_ms;
use crate::core::generator::{self, PasswordOptions};
use crate::core::hibp;
use crate::core::icons;
use crate::core::otpauth;
use crate::core::passkey::PasskeySummary as CorePasskeySummary;
use crate::core::session;
use crate::core::strength;
use crate::core::totp;
use crate::core::vault::{self, Field, ItemDraft, ItemQuery};
use crate::core::wifi;

pub struct SessionInfo {
    pub session_id: u64,
    pub vault_id: String,
}

pub struct ItemSummary {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub url: String,
    pub category: String,
    pub favorite: bool,
    pub has_totp: bool,
    pub tags: Vec<String>,
    pub revision: u64,
    pub modified_ms: i64,
    pub expires_at: Option<String>,
    pub travel_safe: bool,
    pub custom_icon: Option<Vec<u8>>,
    pub has_attachments: bool,
    pub expiry_badge: Option<String>,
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
    pub expires_at: Option<String>,
    pub travel_safe: bool,
    pub attachments: Vec<AttachmentInfo>,
    pub custom_icon: Option<Vec<u8>>,
    pub custom_fields: Vec<CustomFieldValue>,
}

pub struct CustomFieldValue {
    pub id: String,
    pub label: String,
    pub kind: String,
    pub value: String,
}

pub struct ItemInput {
    pub id: Option<String>,
    pub category: String,
    pub favorite: bool,
    pub audit_excluded: bool,
    pub tags: Vec<String>,
    pub fields: Vec<FieldValue>,
    pub expires_at: Option<String>,
    pub travel_safe: bool,
    pub custom_icon: Option<Vec<u8>>,
    pub custom_fields: Vec<CustomFieldValue>,
}

pub struct AuditCounts {
    pub weak: u32,
    pub reused: u32,
    pub old: u32,
    pub totp: u32,
    pub excluded: u32,
    pub expiring: u32,
}

pub struct AttachmentInfo {
    pub id: String,
    pub filename: String,
    pub mime_type: String,
    pub size_bytes: u64,
    pub sha256: String,
    pub created_at: i64,
}

pub struct AttachmentUsage {
    pub used_bytes: u64,
    pub limit_bytes: u64,
}

pub struct ExpiryStatus {
    pub expires_at: String,
    pub days_remaining: i32,
    pub expired: bool,
}

pub struct TotpView {
    pub code: String,
    pub period: u16,
    pub seconds_remaining: u16,
}

pub struct OtpAuthView {
    pub secret: String,
    pub issuer: String,
    pub account: String,
    pub digits: u8,
    pub period: u16,
    pub algorithm: String,
}

pub struct TrashItem {
    pub id: String,
    pub title: String,
    pub category: String,
    pub deleted_at: i64,
    pub days_remaining: u32,
}

pub struct DuplicateGroupView {
    pub key: String,
    pub host: String,
    pub username: String,
    pub items: Vec<ItemSummary>,
}

pub struct ConflictFieldView {
    pub key: String,
    pub local_value: String,
    pub remote_value: String,
    pub sensitive: bool,
}

pub struct ConflictView {
    pub id: String,
    pub title: String,
    pub category: String,
    pub fields: Vec<ConflictFieldView>,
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

pub async fn unlock_vault(
    path: String,
    password: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<SessionInfo, String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::unlock_session(Path::new(&path), password, clock)
        .and_then(info)
        .map_err(Error::token)
}

pub async fn unlock_vault_with_hardware(
    path: String,
    password: String,
    credential_id: Vec<u8>,
    hmac_secret: Vec<u8>,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<SessionInfo, String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::unlock_session_with_hardware(
        Path::new(&path),
        password,
        &credential_id,
        &hmac_secret,
        clock,
    )
    .and_then(info)
    .map_err(Error::token)
}

pub async fn unlock_vault_with_recovery(
    path: String,
    mut recovery_key: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<SessionInfo, String> {
    let secret = SecretString::from(recovery_key.clone());
    recovery_key.zeroize();
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::unlock_session_with_recovery(Path::new(&path), secret, clock)
        .and_then(info)
        .map_err(Error::token)
}

pub async fn confirm_master_password(
    session_id: u64,
    password: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::confirm_master_password(session_id, password, clock).map_err(Error::token)
}

fn attempt_clock(wall_ms: i64, elapsed_ms: u64, boot_count: u32) -> session::AttemptClock {
    if wall_ms == 0 && elapsed_ms == 0 && boot_count == 0 {
        return session::AttemptClock::wall(now_ms());
    }
    session::AttemptClock {
        wall_ms: if wall_ms == 0 { now_ms() } else { wall_ms },
        elapsed_ms,
        boot_count,
    }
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

pub async fn change_master_password(
    session_id: u64,
    current_password: String,
    new_password: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let current_password = SecretString::from(current_password);
    let new_password = SecretString::from(new_password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::change_master_password(session_id, current_password, new_password, clock)
        .map_err(Error::token)
}

pub async fn reset_master_password(session_id: u64, new_password: String) -> Result<(), String> {
    let new_password = SecretString::from(new_password);
    session::reset_master_password(session_id, new_password).map_err(Error::token)
}

pub struct VaultSecurityView {
    pub format_v2: bool,
    pub kdf_m_kib: u32,
    pub kdf_t: u32,
    pub kdf_p: u32,
    pub kdf_preset: String,
    pub has_recovery_key: bool,
    pub hardware_required: bool,
    pub hardware_keys: Vec<HardwareKeyView>,
}

pub struct HardwareKeyView {
    pub id: String,
    pub nickname: String,
    pub transport: String,
    pub created_at: i64,
    pub credential_id: Vec<u8>,
    pub salt: Vec<u8>,
}

pub struct RecoveryKeyView {
    pub grouped: String,
    pub qr_size: u16,
    pub qr_dark: Vec<bool>,
}

fn security_out(view: session::VaultSecurity) -> VaultSecurityView {
    VaultSecurityView {
        format_v2: view.format_v2,
        kdf_m_kib: view.kdf_m_kib,
        kdf_t: view.kdf_t,
        kdf_p: view.kdf_p,
        kdf_preset: view.kdf_preset,
        has_recovery_key: view.has_recovery_key,
        hardware_required: view.hardware_required,
        hardware_keys: view
            .hardware_keys
            .into_iter()
            .map(|key| HardwareKeyView {
                id: key.id,
                nickname: key.nickname,
                transport: key.transport,
                created_at: key.created_at,
                credential_id: key.credential_id,
                salt: key.salt,
            })
            .collect(),
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn vault_security(session_id: u64) -> Result<VaultSecurityView, String> {
    session::vault_security(session_id)
        .map(security_out)
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn inspect_vault_security(path: String) -> Result<VaultSecurityView, String> {
    session::inspect_vault_security(Path::new(&path))
        .map(security_out)
        .map_err(Error::token)
}

pub struct QrView {
    pub size: u16,
    pub dark: Vec<bool>,
}

/// Encodes [text] as an ISO/IEC 18004 QR matrix. Used to draw recovery keys.
#[flutter_rust_bridge::frb(sync)]
pub fn encode_qr_text(text: String) -> Result<QrView, String> {
    crate::core::share::qr_matrix(text.as_bytes())
        .map(|matrix| QrView {
            size: matrix.size,
            dark: matrix.dark,
        })
        .map_err(Error::token)
}

pub async fn generate_recovery_key(
    session_id: u64,
    password: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<RecoveryKeyView, String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::generate_recovery_key(session_id, password, clock)
        .map(|reveal| RecoveryKeyView {
            grouped: reveal.grouped,
            qr_size: reveal.qr_size,
            qr_dark: reveal.qr_dark,
        })
        .map_err(Error::token)
}

pub async fn upgrade_vault_kdf(
    session_id: u64,
    password: String,
    preset: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::upgrade_vault_kdf(session_id, password, &preset, clock).map_err(Error::token)
}

pub async fn benchmark_kdf(preset: String) -> Result<u64, String> {
    session::benchmark_kdf(&preset).map_err(Error::token)
}

#[allow(clippy::too_many_arguments)]
pub async fn enroll_hardware_key(
    session_id: u64,
    password: String,
    nickname: String,
    transport: String,
    credential_id: Vec<u8>,
    salt: Vec<u8>,
    hmac_secret: Vec<u8>,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::enroll_hardware_key(
        session_id,
        password,
        nickname,
        transport,
        credential_id,
        salt,
        hmac_secret,
        clock,
    )
    .map_err(Error::token)
}

pub async fn remove_hardware_key(
    session_id: u64,
    password: String,
    slot_id: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::remove_hardware_key(session_id, password, slot_id, clock).map_err(Error::token)
}

pub async fn set_hardware_required(
    session_id: u64,
    password: String,
    required: bool,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::set_hardware_required(session_id, password, required, clock).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn remember_hardware_secret(
    session_id: u64,
    credential_id: Vec<u8>,
    hmac_secret: Vec<u8>,
) -> Result<(), String> {
    session::remember_hardware_secret(session_id, credential_id, hmac_secret).map_err(Error::token)
}

/// Runs one CTAP2 step against a mock or returns the next command bytes.
/// Flutter sends `command` to the Android transport and feeds the response
/// back with [hardware_ctap_feed].
#[flutter_rust_bridge::frb(sync)]
pub fn hardware_ctap_start(
    kind: String,
    credential_id: Vec<u8>,
    salt: Vec<u8>,
) -> Result<Vec<u8>, String> {
    crate::core::ctap_flow::start(&kind, credential_id, salt).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn hardware_ctap_salt() -> Result<Vec<u8>, String> {
    crate::core::ctap_flow::current_salt().map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn hardware_ctap_feed(response: Vec<u8>, pin: String) -> Result<CtapStepView, String> {
    let step = crate::core::ctap_flow::feed(&response, &pin).map_err(Error::token)?;
    Ok(CtapStepView {
        done: step.done,
        command: step.command,
        credential_id: step.credential_id,
        hmac_secret: step.hmac_secret,
        transport_hint: String::new(),
    })
}

pub struct CtapStepView {
    pub done: bool,
    pub command: Vec<u8>,
    pub credential_id: Vec<u8>,
    pub hmac_secret: Vec<u8>,
    pub transport_hint: String,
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
            smart: None,
            now_ms: 0,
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
            fields: item
                .fields
                .into_iter()
                .filter(|field| field.key != "password_history")
                .map(field_out)
                .collect(),
            revision: item.revision,
            modified_ms: item.modified_ms,
            expires_at: item.expires_at,
            travel_safe: item.travel_safe,
            custom_icon: item.custom_icon,
            custom_fields: item
                .custom_fields
                .into_iter()
                .map(|field| CustomFieldValue {
                    id: field.id,
                    label: field.label,
                    kind: field.kind,
                    value: field.value,
                })
                .collect(),
            attachments: item
                .attachments
                .into_iter()
                .map(|attachment| AttachmentInfo {
                    id: attachment.id,
                    filename: attachment.filename,
                    mime_type: attachment.mime_type,
                    size_bytes: attachment.size_bytes,
                    sha256: attachment.sha256,
                    created_at: attachment.created_at,
                })
                .collect(),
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
        let raw = secret.value.trim();
        if raw.to_ascii_lowercase().starts_with("otpauth://") {
            otpauth::parse_otpauth(raw).map_err(Error::token)?;
        } else {
            totp::totp_code(raw, now_ms() / 1000).map_err(Error::token)?;
        }
    }
    let draft = ItemDraft {
        id: input.id,
        category: input.category,
        favorite: input.favorite,
        tags: input.tags,
        audit_excluded: input.audit_excluded,
        expires_at: input.expires_at,
        travel_safe: input.travel_safe,
        custom_icon: input.custom_icon,
        custom_fields: input
            .custom_fields
            .into_iter()
            .map(|field| vault::CustomField {
                id: field.id,
                label: field.label,
                kind: field.kind,
                value: field.value,
            })
            .collect(),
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
            expiring: 0,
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
        url: row.url,
        category: row.category,
        favorite: row.favorite,
        has_totp: row.has_totp,
        tags: row.tags,
        revision: row.revision,
        modified_ms: row.modified_ms,
        expires_at: row.expires_at,
        travel_safe: row.travel_safe,
        custom_icon: row.custom_icon,
        has_attachments: row.has_attachments,
        expiry_badge: row.expiry_badge,
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn normalize_custom_icon(bytes: Vec<u8>) -> Result<Vec<u8>, String> {
    crate::core::icon::normalize_custom_icon(&bytes).map_err(Error::token)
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
pub fn password_strength_for(mut password: String, mut hints: Vec<String>) -> u8 {
    let hint_refs: Vec<&str> = hints.iter().map(String::as_str).collect();
    let score = strength::password_strength_with_hints(&password, &hint_refs);
    password.zeroize();
    for hint in &mut hints {
        hint.zeroize();
    }
    score
}

pub fn breach_count(mut password: String) -> Result<u32, String> {
    let count = hibp::breach_count(&password).map_err(Error::token);
    password.zeroize();
    count
}

pub fn breached_item_titles(session_id: u64) -> Result<Vec<String>, String> {
    session::breached_item_titles(session_id).map_err(Error::token)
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
pub fn import_vault(src: String, dest: String, password: String) -> Result<(), String> {
    let password = SecretString::from(password);
    session::import_vault(Path::new(&src), Path::new(&dest), password).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn restore_backup(src: String, dest: String, password: String) -> Result<(), String> {
    let password = SecretString::from(password);
    session::restore_backup(Path::new(&src), Path::new(&dest), password).map_err(Error::token)
}

pub struct SharingKeyView {
    pub public_key: Vec<u8>,
    pub card: Vec<u8>,
    pub hex_groups: String,
    pub words: Vec<String>,
    pub qr_size: u16,
    pub qr_dark: Vec<bool>,
}

pub struct ContactSummary {
    pub id: String,
    pub name: String,
    pub verified: bool,
    pub hex_groups: String,
    pub words: Vec<String>,
}

pub struct SharePreview {
    pub sender_name: String,
    pub verified: bool,
    pub known: bool,
    pub already_imported: bool,
    pub hex_groups: String,
    pub words: Vec<String>,
    pub category: String,
    pub fields: Vec<FieldValue>,
}

pub struct SharePackage {
    pub bytes: Vec<u8>,
    pub qr_size: u16,
    pub qr_dark: Vec<bool>,
}

#[flutter_rust_bridge::frb(sync)]
pub fn sharing_key(session_id: u64) -> Result<SharingKeyView, String> {
    session::sharing_card(session_id)
        .map(|card| SharingKeyView {
            public_key: card.public_key,
            card: card.card,
            hex_groups: card.fingerprint.hex_groups,
            words: card.fingerprint.words.to_vec(),
            qr_size: card.qr.size,
            qr_dark: card.qr.dark,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_sharing_contacts(session_id: u64) -> Result<Vec<ContactSummary>, String> {
    session::sharing_contacts(session_id)
        .map(|rows| rows.into_iter().map(contact_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn add_sharing_contact(
    session_id: u64,
    name: String,
    bytes: Vec<u8>,
) -> Result<String, String> {
    session::add_sharing_contact(session_id, &name, &bytes).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_contact_verified(
    session_id: u64,
    contact_id: String,
    verified: bool,
) -> Result<(), String> {
    session::set_sharing_contact_verified(session_id, &contact_id, verified).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn seal_item_for_contact(
    session_id: u64,
    item_id: String,
    contact_id: String,
    omit_totp: bool,
) -> Result<SharePackage, String> {
    session::seal_item_for_contact(session_id, &item_id, &contact_id, omit_totp)
        .map(|sealed| SharePackage {
            bytes: sealed.bytes,
            qr_size: sealed.qr.as_ref().map(|qr| qr.size).unwrap_or(0),
            qr_dark: sealed.qr.map(|qr| qr.dark).unwrap_or_default(),
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_shared_item(session_id: u64, bytes: Vec<u8>) -> Result<SharePreview, String> {
    let (opened, contact, already) =
        session::preview_share(session_id, &bytes).map_err(Error::token)?;
    let fingerprint = crate::core::share::fingerprint(&opened.sender).map_err(Error::token)?;
    let (name, verified, known, hex_groups, words) = match contact {
        Some(row) => (
            row.name,
            row.verified,
            true,
            row.fingerprint.hex_groups,
            row.fingerprint.words.to_vec(),
        ),
        None => (
            String::new(),
            false,
            false,
            fingerprint.hex_groups,
            fingerprint.words.to_vec(),
        ),
    };
    Ok(SharePreview {
        sender_name: name,
        verified,
        known,
        already_imported: already,
        hex_groups,
        words,
        category: opened.category,
        fields: opened
            .fields
            .into_iter()
            .map(|field| FieldValue {
                key: field.key,
                value: field.value,
                sensitive: field.sensitive,
            })
            .collect(),
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn import_shared_item(session_id: u64, bytes: Vec<u8>) -> Result<String, String> {
    session::import_share(session_id, &bytes, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn decode_qr_bitmap(width: u32, height: u32, pixels: Vec<u8>) -> Result<Vec<u8>, String> {
    if pixels.len() > 4_000_000 {
        return Err(Error::TooLarge.token());
    }
    let decoded = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        crate::core::share::decode_qr_luma(width as usize, height as usize, &pixels)
    }));
    match decoded {
        Ok(result) => result.map_err(Error::token),
        Err(_) => Err(Error::Damaged.token()),
    }
}

fn contact_out(contact: crate::core::share::ContactView) -> ContactSummary {
    ContactSummary {
        id: contact.id,
        name: contact.name,
        verified: contact.verified,
        hex_groups: contact.fingerprint.hex_groups,
        words: contact.fingerprint.words.to_vec(),
    }
}

fn info(id: u64) -> Result<SessionInfo, Error> {
    Ok(SessionInfo {
        session_id: id,
        vault_id: session::vault_id(id)?,
    })
}

/// Empty when [host] is not a name with a registrable domain.
#[flutter_rust_bridge::frb(sync)]
pub fn registrable_domain(host: String) -> String {
    autofill::registrable_domain(&host).unwrap_or_default()
}

pub struct AppFill {
    /// `none`, `offers`, or `signer_changed`.
    pub status: String,
    pub ids: Vec<String>,
    pub saved_cert: String,
    pub seen_cert: String,
}

#[flutter_rust_bridge::frb(sync)]
pub fn match_web_logins(host: String, ids: Vec<String>, domains: Vec<String>) -> Vec<String> {
    let saved: Vec<SavedWeb> = ids
        .into_iter()
        .zip(domains)
        .map(|(id, registrable)| SavedWeb { id, registrable })
        .collect();
    autofill::match_web(&host, &saved)
}

#[flutter_rust_bridge::frb(sync)]
pub fn match_app_logins(
    package: String,
    cert_sha256: String,
    ids: Vec<String>,
    packages: Vec<String>,
    certs: Vec<String>,
) -> AppFill {
    let saved: Vec<SavedApp> = ids
        .into_iter()
        .zip(packages)
        .zip(certs)
        .map(|((id, package), cert_sha256)| SavedApp {
            id,
            package,
            cert_sha256,
        })
        .collect();
    match autofill::match_app(&package, &cert_sha256, &saved) {
        autofill::AppMatch::None => AppFill {
            status: "none".to_string(),
            ids: Vec::new(),
            saved_cert: String::new(),
            seen_cert: String::new(),
        },
        autofill::AppMatch::Offers(ids) => AppFill {
            status: "offers".to_string(),
            ids,
            saved_cert: String::new(),
            seen_cert: String::new(),
        },
        autofill::AppMatch::SignerChanged { saved, seen, ids } => AppFill {
            status: "signer_changed".to_string(),
            ids,
            saved_cert: saved,
            seen_cert: seen,
        },
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn active_session_id() -> u64 {
    session::active_session().unwrap_or(0)
}

pub struct FillLookup {
    pub status: String,
    pub ids: Vec<String>,
    pub titles: Vec<String>,
    pub usernames: Vec<String>,
    pub saved_cert: String,
    pub seen_cert: String,
}

#[flutter_rust_bridge::frb(sync)]
pub fn lookup_autofill(
    session_id: u64,
    package: String,
    cert_sha256: String,
    host: String,
) -> Result<FillLookup, String> {
    session::lookup_autofill(session_id, &package, &cert_sha256, &host)
        .map(|hit| FillLookup {
            status: hit.status.to_string(),
            ids: hit.ids,
            titles: hit.titles,
            usernames: hit.usernames,
            saved_cert: hit.saved_cert,
            seen_cert: hit.seen_cert,
        })
        .map_err(Error::token)
}

pub struct FillCredential {
    pub username: String,
    pub password: String,
}

#[flutter_rust_bridge::frb(sync)]
pub fn autofill_credential(session_id: u64, item_id: String) -> Result<FillCredential, String> {
    session::autofill_secret(session_id, &item_id)
        .map(|secret| FillCredential {
            username: secret.username,
            password: secret.password,
        })
        .map_err(Error::token)
}

pub struct SaveResult {
    pub id: String,
    pub updated: bool,
}

/// True when the save would replace the password of an existing login.
#[flutter_rust_bridge::frb(sync)]
pub fn autofill_save_would_update(
    session_id: u64,
    package: String,
    cert_sha256: String,
    host: String,
    username: String,
) -> Result<bool, String> {
    let request = autofill::SaveRequest {
        package,
        cert_sha256,
        host,
        username,
    };
    session::plan_autofill_save(session_id, &request).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn commit_autofill_save(
    session_id: u64,
    package: String,
    cert_sha256: String,
    host: String,
    title: String,
    username: String,
    password: String,
) -> Result<SaveResult, String> {
    let request = autofill::SaveRequest {
        package,
        cert_sha256,
        host,
        username,
    };
    session::commit_autofill_save(session_id, request, &title, password, now_ms())
        .map(|saved| SaveResult {
            id: saved.id,
            updated: saved.updated,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb]
pub async fn trust_app_signature(
    session_id: u64,
    package: String,
    new_cert: String,
    password: String,
    wall_ms: i64,
    elapsed_ms: u64,
    boot_count: u32,
) -> Result<(), String> {
    let password = SecretString::from(password);
    let clock = attempt_clock(wall_ms, elapsed_ms, boot_count);
    session::trust_app_signature(session_id, &package, &new_cert, password, clock, now_ms())
        .map_err(Error::token)
}

// Silence a warning if a future edit stops calling the crypto module from
// this file. The constant is the length the UI explains.
pub struct PasswordHistoryEntry {
    pub replaced_ms: i64,
    pub password: String,
}

pub struct ImportPreviewView {
    pub source: String,
    pub to_add: u32,
    pub duplicates: u32,
    pub skipped: u32,
    pub warnings: Vec<String>,
    pub logins: u32,
    pub cards: u32,
    pub identities: u32,
    pub notes: u32,
}

pub struct ImportInspectResult {
    pub encrypted: bool,
    pub needs_password: bool,
    pub supports_keyfile: bool,
}

pub struct ImportResultView {
    pub added: u32,
    pub updated: u32,
    pub skipped: u32,
}

#[flutter_rust_bridge::frb(sync)]
pub fn password_history(session_id: u64, id: String) -> Result<Vec<PasswordHistoryEntry>, String> {
    session::password_history(session_id, &id)
        .map(|entries| {
            entries
                .into_iter()
                .map(|entry| PasswordHistoryEntry {
                    replaced_ms: entry.replaced_ms,
                    password: entry.password.clone(),
                })
                .collect()
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn restore_password_history(session_id: u64, id: String, index: u32) -> Result<(), String> {
    session::restore_password_history(session_id, &id, index as usize, now_ms())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn clear_password_history(session_id: u64, id: String) -> Result<(), String> {
    session::clear_password_history(session_id, &id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn inspect_import_file(source: String, bytes: Vec<u8>) -> Result<ImportInspectResult, String> {
    session::inspect_import(&source, &bytes)
        .map(|inspect| ImportInspectResult {
            encrypted: inspect.encrypted,
            needs_password: inspect.needs_password,
            supports_keyfile: inspect.supports_keyfile,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_import(
    session_id: u64,
    source: String,
    bytes: Vec<u8>,
) -> Result<ImportPreviewView, String> {
    session::preview_import(session_id, &source, &bytes)
        .map(preview_view)
        .map_err(Error::token)
}

fn preview_view(preview: crate::core::import::ImportPreview) -> ImportPreviewView {
    ImportPreviewView {
        source: preview.source,
        to_add: preview.to_add,
        duplicates: preview.duplicates,
        skipped: preview.skipped,
        warnings: preview.warnings,
        logins: preview.logins,
        cards: preview.cards,
        identities: preview.identities,
        notes: preview.notes,
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_import_with_password(
    session_id: u64,
    source: String,
    bytes: Vec<u8>,
    mut password: String,
    mut keyfile_bytes: Vec<u8>,
) -> Result<ImportPreviewView, String> {
    let keyfile = if keyfile_bytes.is_empty() {
        None
    } else {
        Some(keyfile_bytes.as_slice())
    };
    let result = session::preview_import_with_secret(
        session_id,
        &source,
        &bytes,
        Some(password.as_str()),
        keyfile,
    )
    .map(preview_view)
    .map_err(Error::token);
    password.zeroize();
    keyfile_bytes.zeroize();
    result
}

#[flutter_rust_bridge::frb(sync)]
pub fn commit_import(session_id: u64, update_duplicates: bool) -> Result<ImportResultView, String> {
    session::commit_import(session_id, update_duplicates, now_ms())
        .map(|result| ImportResultView {
            added: result.added,
            updated: result.updated,
            skipped: result.skipped,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn commit_import_policy(session_id: u64, policy: String) -> Result<ImportResultView, String> {
    session::commit_import_policy(session_id, &policy, now_ms())
        .map(|result| ImportResultView {
            added: result.added,
            updated: result.updated,
            skipped: result.skipped,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn detect_import_format(bytes: Vec<u8>, filename: String) -> String {
    session::detect_import(&bytes, &filename)
}

#[flutter_rust_bridge::frb(sync)]
pub fn export_kvbackup(session_id: u64, dest: String, mut password: String) -> Result<(), String> {
    let secret = SecretString::from(password.clone());
    password.zeroize();
    session::export_kvbackup(session_id, Path::new(&dest), secret).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn restore_kvbackup(
    src: String,
    dest: String,
    mut backup_password: String,
    mut master_password: String,
) -> Result<(), String> {
    let backup = SecretString::from(backup_password.clone());
    let master = SecretString::from(master_password.clone());
    backup_password.zeroize();
    master_password.zeroize();
    session::restore_kvbackup(Path::new(&src), Path::new(&dest), backup, master)
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn looks_like_kvbackup(bytes: Vec<u8>) -> bool {
    session::looks_like_kvbackup(&bytes)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_export_file(path: String) -> bool {
    session::delete_export_file(&path)
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_needs_child(picked_name: String) -> bool {
    folder::needs_child_folder(&picked_name)
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_sync_display(picked_display: String) -> String {
    folder::display_sync_path(&picked_display)
}

#[flutter_rust_bridge::frb(sync)]
pub fn ensure_sync_folder(picked: String) -> Result<String, String> {
    folder::ensure_sync_folder(std::path::Path::new(&picked))
        .map(|path| path.to_string_lossy().into_owned())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn find_restore_vault(picked: String) -> Result<String, String> {
    folder::find_restore_vault(std::path::Path::new(&picked))
        .map(|path| path.to_string_lossy().into_owned())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn write_folder_vault(sync_dir: String, bytes: Vec<u8>) -> Result<(), String> {
    folder::write_vault_with_backups(std::path::Path::new(&sync_dir), &bytes).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn write_folder_manifest(sync_dir: String, bytes: Vec<u8>) -> Result<(), String> {
    folder::write_manifest(std::path::Path::new(&sync_dir), &bytes).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_backup_name(index: u32) -> String {
    folder::backup_name(index)
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_backup_copies() -> u32 {
    folder::BACKUP_COPIES
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_manifest_name() -> String {
    folder::MANIFEST_FILE.to_string()
}

#[flutter_rust_bridge::frb(sync)]
pub fn build_sync_manifest(session_id: u64, now_ms: i64) -> Result<Vec<u8>, String> {
    session::build_sync_manifest(session_id, now_ms).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn parse_sync_manifest_attachment_count(bytes: Vec<u8>) -> Result<u32, String> {
    folder::parse_live_manifest(&bytes)
        .map(|manifest| manifest.attachment_ids.len() as u32)
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn folder_attachments_dir_name() -> String {
    folder::ATTACHMENTS_DIR.to_string()
}

#[flutter_rust_bridge::frb(sync)]
pub fn ensure_folder_attachments(sync_dir: String) -> Result<String, String> {
    folder::ensure_attachments_dir(Path::new(&sync_dir))
        .map(|path| path.to_string_lossy().into_owned())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn minimum_master_length() -> u16 {
    crypto::MIN_MASTER_CHARS as u16
}

#[flutter_rust_bridge::frb(sync)]
pub fn travel_mode_enabled(session_id: u64) -> Result<bool, String> {
    session::travel_mode(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_travel_mode(session_id: u64, enabled: bool) -> Result<(), String> {
    session::set_travel_mode(session_id, enabled).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_travel_safe(session_id: u64, id: String, travel_safe: bool) -> Result<(), String> {
    session::set_travel_safe(session_id, &id, travel_safe, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn expiring_items(
    session_id: u64,
    now_ms: i64,
    lead_days: u32,
) -> Result<Vec<ItemSummary>, String> {
    session::expiring_items(session_id, now_ms, lead_days)
        .map(|rows| rows.into_iter().map(summary_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn expiry_status(expires_at: String, now_ms: i64) -> Result<ExpiryStatus, String> {
    let days = session::expiry_days(&expires_at, now_ms).map_err(Error::token)?;
    Ok(ExpiryStatus {
        expires_at,
        days_remaining: days,
        expired: days < 0,
    })
}

#[flutter_rust_bridge::frb(sync)]
pub fn attachment_usage(session_id: u64) -> Result<AttachmentUsage, String> {
    session::attachment_usage(session_id)
        .map(|(used_bytes, limit_bytes)| AttachmentUsage {
            used_bytes,
            limit_bytes,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn add_attachment(
    session_id: u64,
    item_id: String,
    filename: String,
    bytes: Vec<u8>,
) -> Result<AttachmentInfo, String> {
    session::add_attachment(session_id, &item_id, &filename, &bytes, now_ms())
        .map(|attachment| AttachmentInfo {
            id: attachment.id,
            filename: attachment.filename,
            mime_type: attachment.mime_type,
            size_bytes: attachment.size_bytes,
            sha256: attachment.sha256,
            created_at: attachment.created_at,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_attachment(
    session_id: u64,
    item_id: String,
    attachment_id: String,
) -> Result<(), String> {
    session::delete_attachment(session_id, &item_id, &attachment_id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn read_attachment(
    session_id: u64,
    item_id: String,
    attachment_id: String,
) -> Result<Vec<u8>, String> {
    session::read_attachment(session_id, &item_id, &attachment_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_attachments(session_id: u64, item_id: String) -> Result<Vec<AttachmentInfo>, String> {
    session::list_attachments(session_id, &item_id)
        .map(|rows| {
            rows.into_iter()
                .map(|attachment| AttachmentInfo {
                    id: attachment.id,
                    filename: attachment.filename,
                    mime_type: attachment.mime_type,
                    size_bytes: attachment.size_bytes,
                    sha256: attachment.sha256,
                    created_at: attachment.created_at,
                })
                .collect()
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn copy_attachments(session_id: u64, dest_vault: String) -> Result<(), String> {
    session::copy_attachments(session_id, Path::new(&dest_vault)).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn live_attachment_ids(session_id: u64) -> Result<Vec<String>, String> {
    session::live_attachment_ids(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn sync_attachment_folder(
    local_vault: String,
    remote_attachments_dir: String,
    live_ids: Vec<String>,
) -> Result<(), String> {
    session::sync_attachment_dirs(
        Path::new(&local_vault),
        Path::new(&remote_attachments_dir),
        &live_ids,
    )
    .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn attachment_limit_file() -> u64 {
    crate::core::attachments::MAX_FILE_BYTES
}

#[flutter_rust_bridge::frb(sync)]
pub fn attachment_limit_vault() -> u64 {
    crate::core::attachments::MAX_VAULT_BYTES
}

/// Bare public host for a website icon lookup. Empty when the value is not usable.
#[flutter_rust_bridge::frb(sync)]
pub fn icon_bare_host(url: String) -> Option<String> {
    icons::bare_host(&url)
}

/// Cached icon bytes, fetching over HTTPS only when `allow_network` is true.
pub fn website_icon(
    url: String,
    cache_dir: String,
    allow_network: bool,
) -> Result<Option<Vec<u8>>, String> {
    icons::website_icon(&url, Path::new(&cache_dir), allow_network).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn clear_icon_cache(cache_dir: String) -> Result<(), String> {
    icons::clear_icon_cache(Path::new(&cache_dir)).map_err(Error::token)
}

pub struct PasskeyInfo {
    pub credential_id: String,
    pub rp_id: String,
    pub rp_name: String,
    pub user_name: String,
    pub user_display_name: String,
    pub algorithm: String,
    pub sign_count: u32,
    pub discoverable: bool,
    pub backup_eligible: bool,
    pub backup_state: bool,
    pub created_at: i64,
    pub last_used_at: Option<i64>,
    pub linked_item_id: Option<String>,
}

fn passkey_out(row: CorePasskeySummary) -> PasskeyInfo {
    PasskeyInfo {
        credential_id: row.credential_id,
        rp_id: row.rp_id,
        rp_name: row.rp_name,
        user_name: row.user_name,
        user_display_name: row.user_display_name,
        algorithm: row.algorithm,
        sign_count: row.sign_count,
        discoverable: row.discoverable,
        backup_eligible: row.backup_eligible,
        backup_state: row.backup_state,
        created_at: row.created_at,
        last_used_at: row.last_used_at,
        linked_item_id: row.linked_item_id,
    }
}

/// Create a passkey and return the WebAuthn registration response JSON.
#[flutter_rust_bridge::frb(sync)]
pub fn create_passkey(
    session_id: u64,
    request_json: String,
    origin: String,
    calling_package_sig_hash: Option<String>,
    client_data_hash: Option<Vec<u8>>,
) -> Result<String, String> {
    session::create_passkey(
        session_id,
        &request_json,
        &origin,
        calling_package_sig_hash.as_deref(),
        client_data_hash.as_deref(),
        now_ms(),
    )
    .map_err(Error::token)
}

/// Sign a WebAuthn assertion and return the response JSON.
#[flutter_rust_bridge::frb(sync)]
pub fn get_passkey_assertion(
    session_id: u64,
    request_json: String,
    credential_id: String,
    origin: String,
    calling_package_sig_hash: Option<String>,
    client_data_hash: Option<Vec<u8>>,
) -> Result<String, String> {
    session::get_passkey_assertion(
        session_id,
        &request_json,
        &credential_id,
        &origin,
        calling_package_sig_hash.as_deref(),
        client_data_hash.as_deref(),
        now_ms(),
    )
    .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_passkeys_for_rp(session_id: u64, rp_id: String) -> Result<Vec<PasskeyInfo>, String> {
    session::list_passkeys_for_rp(session_id, &rp_id)
        .map(|rows| rows.into_iter().map(passkey_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_all_passkeys(session_id: u64) -> Result<Vec<PasskeyInfo>, String> {
    session::list_all_passkeys(session_id)
        .map(|rows| rows.into_iter().map(passkey_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_passkeys_for_item(
    session_id: u64,
    item_id: String,
) -> Result<Vec<PasskeyInfo>, String> {
    session::list_passkeys_for_item(session_id, &item_id)
        .map(|rows| rows.into_iter().map(passkey_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_passkey(session_id: u64, credential_id: String) -> Result<(), String> {
    session::delete_passkey(session_id, &credential_id, now_ms()).map_err(Error::token)
}

/// Link a passkey to a Login, or unlink it when `item_id` is empty.
#[flutter_rust_bridge::frb(sync)]
pub fn link_passkey_to_item(
    session_id: u64,
    credential_id: String,
    item_id: Option<String>,
) -> Result<(), String> {
    session::link_passkey_to_item(session_id, &credential_id, item_id.as_deref(), now_ms())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_status_json(session_id: u64) -> Result<String, String> {
    session::cloud_status_json(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_save_config_json(session_id: u64, json: String) -> Result<(), String> {
    session::cloud_save_config_json(session_id, &json).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_oauth_start(session_id: u64, provider: String) -> Result<String, String> {
    session::cloud_oauth_start(session_id, &provider).map_err(Error::token)
}

pub async fn cloud_oauth_finish(session_id: u64, code: String) -> Result<(), String> {
    session::cloud_oauth_finish(session_id, &code).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_refresh_token(session_id: u64) -> Result<String, String> {
    session::cloud_refresh_token(session_id).map_err(Error::token)
}

pub async fn cloud_test_connection(session_id: u64) -> Result<(), String> {
    session::cloud_test_connection(session_id).map_err(Error::token)
}

pub async fn cloud_sync_now(session_id: u64, now_ms: i64) -> Result<String, String> {
    session::cloud_sync_now(session_id, now_ms).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_disconnect(session_id: u64) -> Result<(), String> {
    session::cloud_disconnect(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_merge_remote_bytes(
    session_id: u64,
    remote: Vec<u8>,
    now_ms: i64,
) -> Result<Vec<u8>, String> {
    session::cloud_merge_remote_bytes(session_id, remote, now_ms).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn cloud_read_merged_bytes(session_id: u64) -> Result<Vec<u8>, String> {
    session::cloud_read_merged_bytes(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn icloud_sync_supported() -> bool {
    crate::core::cloud::icloud_supported()
}

pub struct VaultInfo {
    pub id: String,
    pub name: String,
    pub icon: String,
    pub color: String,
    pub path: String,
    pub item_count: u32,
    pub count_known: bool,
    pub created_ms: i64,
    pub is_default: bool,
    pub unlocked: bool,
    pub session_id: u64,
}

pub struct SshKeyView {
    pub public_openssh: String,
    pub private_openssh: String,
    pub fingerprint: String,
}

fn vault_info_out(path: &std::path::Path, record: crate::core::registry::VaultRecord) -> VaultInfo {
    let file = crate::core::registry::vault_file_path(path, &record);
    let session = session::session_for_path(&file).unwrap_or(0);
    let (item_count, count_known) = if session != 0 {
        (
            session::live_item_count(session).unwrap_or(record.item_count),
            true,
        )
    } else {
        (record.item_count, record.count_known)
    };
    VaultInfo {
        id: record.id,
        name: record.name,
        icon: record.icon,
        color: record.color,
        path: file.to_string_lossy().into_owned(),
        item_count,
        count_known,
        created_ms: record.created_ms,
        is_default: record.default,
        unlocked: session != 0,
        session_id: session,
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn migrate_vaults(path: String, locale_ko: bool) -> Result<Vec<VaultInfo>, String> {
    crate::core::registry::ensure_migrated(std::path::Path::new(&path), locale_ko)
        .map_err(Error::token)?;
    list_vaults(path)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_vaults(path: String) -> Result<Vec<VaultInfo>, String> {
    let root = std::path::Path::new(&path);
    crate::core::registry::list(root)
        .map(|rows| {
            rows.into_iter()
                .map(|record| vault_info_out(root, record))
                .collect()
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn active_vault(path: String) -> Result<VaultInfo, String> {
    let root = std::path::Path::new(&path);
    crate::core::registry::active(root)
        .map(|record| vault_info_out(root, record))
        .map_err(Error::token)
}

pub async fn create_extra_vault(
    path: String,
    name: String,
    password: String,
    icon: String,
    color: String,
    locale_ko: bool,
) -> Result<SessionInfo, String> {
    let root = std::path::Path::new(&path);
    crate::core::registry::ensure_migrated(root, locale_ko).map_err(Error::token)?;
    let (_id, extra) = crate::core::registry::allocate_extra_path(root).map_err(Error::token)?;
    let password = SecretString::from(password);
    let session_id = session::create_session(&extra, password, now_ms()).map_err(Error::token)?;
    crate::core::registry::register_created(&extra, &name, &icon, &color, locale_ko)
        .map_err(Error::token)?;
    info(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn rename_vault(
    path: String,
    id: String,
    name: String,
    icon: String,
    color: String,
) -> Result<VaultInfo, String> {
    let root = std::path::Path::new(&path);
    crate::core::registry::rename(root, &id, &name, Some(&icon), Some(&color))
        .map(|record| vault_info_out(root, record))
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn delete_vault(path: String, id: String, confirm: String) -> Result<(), String> {
    crate::core::registry::delete_vault(std::path::Path::new(&path), &id, &confirm)
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn switch_active_vault(path: String, id: String) -> Result<VaultInfo, String> {
    let root = std::path::Path::new(&path);
    let record = crate::core::registry::set_active(root, &id).map_err(Error::token)?;
    let file = crate::core::registry::vault_file_path(root, &record);
    if let Some(session_id) = session::session_for_path(&file) {
        session::set_active_session(session_id).map_err(Error::token)?;
    }
    Ok(vault_info_out(root, record))
}

#[flutter_rust_bridge::frb(sync)]
pub fn set_active_session(session_id: u64) -> Result<(), String> {
    session::set_active_session(session_id).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn transfer_item(
    from_session: u64,
    to_session: u64,
    item_id: String,
    copy: bool,
) -> Result<String, String> {
    session::transfer_item(from_session, to_session, &item_id, copy, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_items_smart(
    session_id: u64,
    query: String,
    favorites_only: bool,
    category: Option<String>,
    tag: Option<String>,
    smart: Option<String>,
    now_ms: i64,
) -> Result<Vec<ItemSummary>, String> {
    session::list_items(
        session_id,
        &ItemQuery {
            text: query,
            favorites_only,
            category,
            tag,
            smart,
            now_ms,
        },
    )
    .map(|rows| rows.into_iter().map(summary_out).collect())
    .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn generate_ssh_ed25519(comment: String) -> Result<SshKeyView, String> {
    crate::core::sshkey::generate(&comment)
        .map(|pair| SshKeyView {
            public_openssh: pair.public_openssh,
            private_openssh: pair.private_openssh,
            fingerprint: pair.fingerprint,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn generate_emergency_kit(
    session_id: u64,
    vault_name: String,
    created: String,
    locale_ko: bool,
    sync_provider: String,
    sync_location: String,
) -> Result<Vec<u8>, String> {
    let vault_id = session::vault_id(session_id).map_err(Error::token)?;
    crate::core::emergency::render_pdf(&crate::core::emergency::EmergencyKit {
        vault_name,
        vault_id,
        created,
        locale_ko,
        sync_provider,
        sync_location,
    })
    .map_err(Error::token)
}

pub struct AutofillFieldsView {
    pub keys: Vec<String>,
    pub values: Vec<String>,
}

#[flutter_rust_bridge::frb(sync)]
pub fn lookup_autofill_category(session_id: u64, category: String) -> Result<FillLookup, String> {
    session::lookup_autofill_category(session_id, &category)
        .map(|hit| FillLookup {
            status: hit.status.to_string(),
            ids: hit.ids,
            titles: hit.titles,
            usernames: hit.usernames,
            saved_cert: hit.saved_cert,
            seen_cert: hit.seen_cert,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn autofill_item_fields(
    session_id: u64,
    item_id: String,
) -> Result<AutofillFieldsView, String> {
    session::autofill_item_fields(session_id, &item_id)
        .map(|fields| AutofillFieldsView {
            keys: fields.keys,
            values: fields.values,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn commit_autofill_card(
    session_id: u64,
    title: String,
    holder: String,
    number: String,
    expiry: String,
    cvv: String,
) -> Result<SaveResult, String> {
    session::commit_autofill_card(session_id, &title, holder, number, expiry, cvv, now_ms())
        .map(|saved| SaveResult {
            id: saved.id,
            updated: saved.updated,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn commit_autofill_identity(
    session_id: u64,
    title: String,
    name: String,
    email: String,
    phone: String,
    address: String,
) -> Result<SaveResult, String> {
    session::commit_autofill_identity(session_id, &title, name, email, phone, address, now_ms())
        .map(|saved| SaveResult {
            id: saved.id,
            updated: saved.updated,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn vault_path_for_id(path: String, id: String) -> Result<String, String> {
    crate::core::registry::path_for_id(std::path::Path::new(&path), &id)
        .map(|file| file.to_string_lossy().into_owned())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn parse_otpauth_uri(uri: String) -> Result<OtpAuthView, String> {
    otpauth::parse_otpauth(&uri)
        .map(|parsed| OtpAuthView {
            secret: parsed.secret,
            issuer: parsed.issuer,
            account: parsed.account,
            digits: parsed.digits,
            period: parsed.period,
            algorithm: parsed.algorithm,
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn wifi_qr_payload_for(
    ssid: String,
    password: String,
    security: String,
    hidden: bool,
) -> Result<String, String> {
    wifi::wifi_qr_payload(&ssid, &password, &security, hidden).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn wifi_item_qr(session_id: u64, id: String) -> Result<QrView, String> {
    let payload = session::wifi_qr_payload(session_id, &id).map_err(Error::token)?;
    encode_qr_text(payload)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_trash(session_id: u64, now_ms: i64) -> Result<Vec<TrashItem>, String> {
    session::list_trash(session_id, now_ms)
        .map(|rows| {
            rows.into_iter()
                .map(|row| TrashItem {
                    id: row.id,
                    title: row.title,
                    category: row.category,
                    deleted_at: row.deleted_at,
                    days_remaining: row.days_remaining,
                })
                .collect()
        })
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn restore_item(session_id: u64, id: String) -> Result<(), String> {
    session::restore_item(session_id, &id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn purge_item(session_id: u64, id: String) -> Result<(), String> {
    session::purge_item(session_id, &id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn empty_trash(session_id: u64) -> Result<u32, String> {
    session::empty_trash(session_id, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn find_duplicates(session_id: u64) -> Result<Vec<DuplicateGroupView>, String> {
    let groups = session::find_duplicates(session_id).map_err(Error::token)?;
    let listed = session::list_items(
        session_id,
        &ItemQuery {
            now_ms: now_ms(),
            ..ItemQuery::default()
        },
    )
    .map_err(Error::token)?;
    Ok(groups
        .into_iter()
        .map(|group| DuplicateGroupView {
            key: group.key,
            host: group.host,
            username: group.username,
            items: group
                .ids
                .iter()
                .filter_map(|id| listed.iter().find(|row| row.id == *id).cloned())
                .map(summary_out)
                .collect(),
        })
        .collect())
}

#[flutter_rust_bridge::frb(sync)]
pub fn merge_duplicates(session_id: u64, ids: Vec<String>) -> Result<String, String> {
    session::merge_duplicates(session_id, &ids, now_ms()).map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn list_sync_conflicts(session_id: u64) -> Result<Vec<ConflictView>, String> {
    session::list_conflicts(session_id)
        .map(|pairs| pairs.into_iter().map(conflict_out).collect())
        .map_err(Error::token)
}

#[flutter_rust_bridge::frb(sync)]
pub fn resolve_sync_conflict(session_id: u64, id: String, choice: String) -> Result<(), String> {
    session::resolve_conflict(session_id, &id, &choice, now_ms()).map_err(Error::token)
}

fn conflict_out(pair: vault::ConflictPair) -> ConflictView {
    let mut keys: Vec<String> = pair
        .local
        .fields
        .iter()
        .chain(pair.remote.fields.iter())
        .map(|field| field.key.clone())
        .collect();
    keys.sort();
    keys.dedup();
    let fields = keys
        .into_iter()
        .filter(|key| key != "history" && key != "password_history")
        .map(|key| {
            let local = pair.local.fields.iter().find(|field| field.key == key);
            let remote = pair.remote.fields.iter().find(|field| field.key == key);
            ConflictFieldView {
                key: key.clone(),
                local_value: local.map(|field| field.value.clone()).unwrap_or_default(),
                remote_value: remote.map(|field| field.value.clone()).unwrap_or_default(),
                sensitive: local
                    .or(remote)
                    .map(|field| field.sensitive)
                    .unwrap_or(false),
            }
        })
        .collect();
    ConflictView {
        id: pair.id,
        title: pair.local.value("title").to_string(),
        category: pair.local.category,
        fields,
    }
}
