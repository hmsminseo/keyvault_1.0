//! Unlocked vaults live in this process only. Locking drops them, which
//! wipes the vault key. A small sidecar counts wrong master passwords.
//! Someone who can edit app files can delete that sidecar. Argon2id is
//! the real brake. The sidecar is not encrypted and holds no secrets.

use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Mutex;

use secrecy::{ExposeSecret, SecretString};
use serde::{Deserialize, Serialize};
use zeroize::Zeroize;

use super::attachments::{self, AttachmentView};
use super::autofill::{self, FillDecision, SaveRequest};
use super::cloud::{self, SyncConfig, UreqClient};
use super::crypto::{KdfParams, VaultKey};
use super::error::Error;
use super::expiry;
use super::format::{self, OpenedVault};
use super::hibp;
use super::history::{self, HistoryEntry};
use super::import::{self, ImportPreview, ImportResult, ImportSource, ParsedImport};
use super::passkey::{self, PasskeySummary};
use super::registry;
use super::share::{self, ContactView, Fingerprint, OpenedShare, QrMatrix, ShareField};
use super::store::{write_private_atomic, FileVaultStore, VaultStore};
use super::strength;
use super::vault::{self, ItemDraft, ItemQuery, ItemRow, ItemView};

struct SessionInner {
    path: PathBuf,
    opened: OpenedVault,
    pending_import: Option<ParsedImport>,
    travel_mode: bool,
    hardware_secrets: Vec<(Vec<u8>, Vec<u8>)>,
}

impl Drop for SessionInner {
    fn drop(&mut self) {
        vault::wipe_secrets(&mut self.opened.body);
        self.pending_import = None;
    }
}

static SESSIONS: std::sync::LazyLock<Mutex<HashMap<u64, SessionInner>>> =
    std::sync::LazyLock::new(|| Mutex::new(HashMap::new()));
static NEXT_ID: AtomicU64 = AtomicU64::new(1);
static ACTIVE_SESSION: AtomicU64 = AtomicU64::new(0);

/// Wall time plus a monotonic sample. A clock set forward shrinks the wall
/// wait; the elapsed time on the same boot does not move with it. The
/// longer of the two waits is the one that counts.
#[derive(Clone, Copy)]
pub(crate) struct AttemptClock {
    pub(crate) wall_ms: i64,
    pub(crate) elapsed_ms: u64,
    pub(crate) boot_count: u32,
}

impl AttemptClock {
    pub(crate) fn wall(wall_ms: i64) -> Self {
        Self {
            wall_ms,
            elapsed_ms: wall_ms.max(0) as u64,
            boot_count: 1,
        }
    }
}

#[derive(Serialize, Deserialize, Default)]
struct LockoutState {
    failures: u32,
    locked_until_ms: i64,
    #[serde(default)]
    wait_ms: u64,
    #[serde(default)]
    elapsed_at_ms: u64,
    #[serde(default)]
    boot_count: u32,
}

fn sessions() -> std::sync::MutexGuard<'static, HashMap<u64, SessionInner>> {
    SESSIONS
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

pub(crate) fn create_session(
    path: &Path,
    password: SecretString,
    now_ms: i64,
) -> Result<u64, Error> {
    let kdf = KdfParams::mobile_default()?;
    create_with_kdf(path, password, kdf, now_ms)
}

pub(crate) fn unlock_session(
    path: &Path,
    password: SecretString,
    clock: AttemptClock,
) -> Result<u64, Error> {
    enforce_lockout(path, clock)?;
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::unlock_with_password(&bytes, &password) {
        Ok(mut opened) => {
            clear_lockout(path)?;
            migrate_legacy_if_needed(path, &bytes, &mut opened)?;
            let _ = registry::ensure_migrated(path, false);
            Ok(insert(path, opened))
        }
        Err(Error::WrongPassword) => {
            note_failure(path, clock)?;
            Err(Error::WrongPassword)
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn unlock_session_with_hardware(
    path: &Path,
    password: SecretString,
    credential_id: &[u8],
    hmac_secret: &[u8],
    clock: AttemptClock,
) -> Result<u64, Error> {
    enforce_lockout(path, clock)?;
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::unlock_with_hardware(&bytes, &password, credential_id, hmac_secret) {
        Ok(mut opened) => {
            clear_lockout(path)?;
            migrate_legacy_if_needed(path, &bytes, &mut opened)?;
            let _ = registry::ensure_migrated(path, false);
            Ok(insert(path, opened))
        }
        Err(Error::WrongPassword) => {
            note_failure(path, clock)?;
            Err(Error::WrongPassword)
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn unlock_session_with_recovery(
    path: &Path,
    recovery_key: SecretString,
    clock: AttemptClock,
) -> Result<u64, Error> {
    enforce_lockout(path, clock)?;
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::unlock_with_recovery(&bytes, recovery_key.expose_secret()) {
        Ok(opened) => {
            clear_lockout(path)?;
            let _ = registry::ensure_migrated(path, false);
            Ok(insert(path, opened))
        }
        Err(Error::WrongPassword) | Err(Error::InvalidInput) => {
            note_failure(path, clock)?;
            Err(Error::WrongPassword)
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn unlock_with_vault_key(path: &Path, key: VaultKey) -> Result<u64, Error> {
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    let mut opened = format::unlock_with_key(&bytes, &key)?;
    clear_lockout(path)?;
    migrate_legacy_if_needed(path, &bytes, &mut opened)?;
    let _ = registry::ensure_migrated(path, false);
    Ok(insert(path, opened))
}

pub(crate) fn lock_session(id: u64) {
    sessions().remove(&id);
    if ACTIVE_SESSION.load(Ordering::SeqCst) == id {
        let next = sessions().keys().copied().max().unwrap_or(0);
        ACTIVE_SESSION.store(next, Ordering::SeqCst);
    }
    crate::desktop_bridge::on_session_locked();
}

pub(crate) fn set_active_session(id: u64) -> Result<(), Error> {
    if !sessions().contains_key(&id) {
        return Err(Error::SessionExpired);
    }
    ACTIVE_SESSION.store(id, Ordering::SeqCst);
    if let Ok(path) = session_path(id) {
        if let Ok(vault_id) = registry::id_for_path(&path) {
            let _ = registry::set_active(&path, &vault_id);
        }
    }
    Ok(())
}

pub(crate) fn session_path(id: u64) -> Result<PathBuf, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.path.clone())
}

pub(crate) fn session_for_path(path: &Path) -> Option<u64> {
    sessions()
        .iter()
        .find(|(_, session)| session.path == path)
        .map(|(id, _)| *id)
}

pub(crate) fn live_item_count(id: u64) -> Result<u32, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session
        .opened
        .body
        .items
        .iter()
        .filter(|item| item.is_listed())
        .count() as u32)
}

/// Checks the master password against the vault file without opening another
/// session. A wrong password uses the same lockout counter as unlock.
pub(crate) fn confirm_master_password(
    id: u64,
    password: SecretString,
    clock: AttemptClock,
) -> Result<(), Error> {
    let path = {
        let map = sessions();
        map.get(&id).ok_or(Error::SessionExpired)?.path.clone()
    };
    enforce_lockout(&path, clock)?;
    let Some(bytes) = FileVaultStore::new(&path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::verify_password(&bytes, &password) {
        Ok(()) => {
            clear_lockout(&path)?;
            Ok(())
        }
        Err(Error::WrongPassword) => {
            note_failure(&path, clock)?;
            Err(Error::WrongPassword)
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn vault_id(id: u64) -> Result<String, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.header.vault_id.clone())
}

pub(crate) fn copy_vault_key(id: u64) -> Result<Vec<u8>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.key.as_bytes().to_vec())
}

fn vault_name_hints(body: &super::vault::VaultBody) -> Vec<String> {
    let mut hints = Vec::new();
    for item in body.items.iter().filter(|item| !item.deleted) {
        for field in &item.fields {
            if !matches!(
                field.key.as_str(),
                "title" | "username" | "email" | "holder"
            ) {
                continue;
            }
            if field.value.chars().count() >= 3 {
                hints.push(field.value.clone());
            }
        }
    }
    hints
}

pub(crate) fn change_master_password(
    id: u64,
    current_password: SecretString,
    new_password: SecretString,
    clock: AttemptClock,
) -> Result<(), Error> {
    confirm_master_password(
        id,
        SecretString::from(current_password.expose_secret().to_string()),
        clock,
    )?;
    rewrap_master_password(id, new_password)
}

/// Rewrap after a recovery-key unlock. The recovery key already opened the
/// session, so the old master password is not required.
pub(crate) fn reset_master_password(id: u64, new_password: SecretString) -> Result<(), Error> {
    rewrap_master_password(id, new_password)
}

fn rewrap_master_password(id: u64, new_password: SecretString) -> Result<(), Error> {
    let hints = {
        let map = sessions();
        let session = map.get(&id).ok_or(Error::SessionExpired)?;
        vault_name_hints(&session.opened.body)
    };
    let hint_refs: Vec<&str> = hints.iter().map(String::as_str).collect();
    strength::accept_master_password_with_hints(new_password.expose_secret(), &hint_refs)?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::change_password(&mut session.opened, &new_password)?;
    if format::has_hardware_slots(&session.opened.header) {
        let secrets = session.hardware_secrets.clone();
        format::rewrap_hardware_slots(&mut session.opened, &new_password, &secrets)?;
        session.hardware_secrets.clear();
    }
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(())
}

pub(crate) struct VaultSecurity {
    pub(crate) format_v2: bool,
    pub(crate) kdf_m_kib: u32,
    pub(crate) kdf_t: u32,
    pub(crate) kdf_p: u32,
    pub(crate) kdf_preset: String,
    pub(crate) has_recovery_key: bool,
    pub(crate) hardware_required: bool,
    pub(crate) hardware_keys: Vec<format::HardwareKeyInfo>,
}

pub(crate) fn vault_security(id: u64) -> Result<VaultSecurity, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let kdf = session.opened.kdf_params()?;
    let preset = crate::core::crypto::KdfPreset::from_params(kdf.m_kib, kdf.t, kdf.p)
        .map(|preset| preset.as_str().to_string())
        .unwrap_or_else(|| "custom".to_string());
    Ok(VaultSecurity {
        format_v2: !session.opened.migrated_from_legacy,
        kdf_m_kib: kdf.m_kib,
        kdf_t: kdf.t,
        kdf_p: kdf.p,
        kdf_preset: preset,
        has_recovery_key: session.opened.has_recovery_slot(),
        hardware_required: format::hardware_unlock_required(&session.opened.header),
        hardware_keys: format::hardware_slots(&session.opened.header)
            .map(|slot| format::HardwareKeyInfo {
                id: slot.id.clone(),
                nickname: slot.nickname.clone().unwrap_or_default(),
                transport: slot.transport.clone().unwrap_or_else(|| "nfc".to_string()),
                created_at: slot.created_at.unwrap_or(0),
                credential_id: Vec::new(),
                salt: Vec::new(),
            })
            .collect(),
    })
}

pub(crate) fn inspect_vault_security(path: &Path) -> Result<VaultSecurity, Error> {
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    let (kdf, format_v2, has_recovery_key) = format::inspect_kdf(&bytes)?;
    let preset = crate::core::crypto::KdfPreset::from_params(kdf.m_kib, kdf.t, kdf.p)
        .map(|preset| preset.as_str().to_string())
        .unwrap_or_else(|| "custom".to_string());
    Ok(VaultSecurity {
        format_v2,
        kdf_m_kib: kdf.m_kib,
        kdf_t: kdf.t,
        kdf_p: kdf.p,
        kdf_preset: preset,
        has_recovery_key,
        hardware_required: format::inspect_hardware(&bytes)
            .map(|(required, keys)| required && !keys.is_empty())
            .unwrap_or(false),
        hardware_keys: format::inspect_hardware(&bytes)
            .map(|(_, keys)| keys)
            .unwrap_or_default(),
    })
}

pub(crate) fn remember_hardware_secret(
    id: u64,
    credential_id: Vec<u8>,
    hmac_secret: Vec<u8>,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .hardware_secrets
        .retain(|(existing, _)| existing != &credential_id);
    session.hardware_secrets.push((credential_id, hmac_secret));
    Ok(())
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn enroll_hardware_key(
    id: u64,
    password: SecretString,
    nickname: String,
    transport: String,
    credential_id: Vec<u8>,
    salt: Vec<u8>,
    hmac_secret: Vec<u8>,
    clock: AttemptClock,
) -> Result<(), Error> {
    confirm_master_password(
        id,
        SecretString::from(password.expose_secret().to_string()),
        clock,
    )?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::enroll_hardware_slot(
        &mut session.opened,
        &password,
        &nickname,
        &transport,
        &credential_id,
        salt.as_slice()
            .try_into()
            .map_err(|_| Error::InvalidInput)?,
        &hmac_secret,
    )?;
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(())
}

pub(crate) fn remove_hardware_key(
    id: u64,
    password: SecretString,
    slot_id: String,
    clock: AttemptClock,
) -> Result<(), Error> {
    confirm_master_password(
        id,
        SecretString::from(password.expose_secret().to_string()),
        clock,
    )?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::remove_hardware_slot(&mut session.opened, &password, &slot_id)?;
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(())
}

pub(crate) fn set_hardware_required(
    id: u64,
    password: SecretString,
    required: bool,
    clock: AttemptClock,
) -> Result<(), Error> {
    confirm_master_password(
        id,
        SecretString::from(password.expose_secret().to_string()),
        clock,
    )?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::set_hardware_required(&mut session.opened, &password, required)?;
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(())
}

pub(crate) fn generate_recovery_key(
    id: u64,
    password: SecretString,
    clock: AttemptClock,
) -> Result<crate::core::session::RecoveryReveal, Error> {
    confirm_master_password(
        id,
        SecretString::from(password.expose_secret().to_string()),
        clock,
    )?;
    let recovery = crate::core::recovery::RecoveryKey::generate()?;
    let grouped = recovery.grouped().to_string();
    let qr = recovery.qr()?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::set_recovery_slot(&mut session.opened, &recovery)?;
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(RecoveryReveal {
        grouped,
        qr_size: qr.size,
        qr_dark: qr.dark,
    })
}

pub(crate) struct RecoveryReveal {
    pub(crate) grouped: String,
    pub(crate) qr_size: u16,
    pub(crate) qr_dark: Vec<bool>,
}

pub(crate) fn upgrade_vault_kdf(
    id: u64,
    password: SecretString,
    preset: &str,
    clock: AttemptClock,
) -> Result<(), Error> {
    confirm_master_password(
        id,
        SecretString::from(password.expose_secret().to_string()),
        clock,
    )?;
    let preset = crate::core::crypto::KdfPreset::parse(preset)?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let previous_header = session.opened.header.clone();
    let previous_reuse = session.opened.reuse_payload;
    format::upgrade_kdf(&mut session.opened, &password, preset)?;
    if let Err(error) = persist_header(session) {
        session.opened.header = previous_header;
        session.opened.reuse_payload = previous_reuse;
        return Err(error);
    }
    Ok(())
}

pub(crate) fn benchmark_kdf(preset: &str) -> Result<u64, Error> {
    let preset = crate::core::crypto::KdfPreset::parse(preset)?;
    let params = crate::core::crypto::KdfParams::from_preset(preset)?;
    let password = SecretString::from("benchmark-master-password".to_string());
    let started = std::time::Instant::now();
    let _ = crate::core::crypto::derive_kek(&password, &params)?;
    Ok(started.elapsed().as_millis() as u64)
}

pub(crate) fn list_items(id: u64, query: &ItemQuery) -> Result<Vec<ItemRow>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.list_filtered(query))
}

pub(crate) fn transfer_item(
    from_id: u64,
    to_id: u64,
    item_id: &str,
    copy: bool,
    now_ms: i64,
) -> Result<String, Error> {
    if from_id == to_id {
        return Err(Error::InvalidInput);
    }
    let view = get_item(from_id, item_id)?;
    let attachments = view.attachments.clone();
    let draft = ItemDraft {
        id: None,
        category: view.category.clone(),
        favorite: view.favorite,
        tags: view.tags.clone(),
        audit_excluded: view.audit_excluded,
        fields: view.fields.clone(),
        expires_at: view.expires_at.clone(),
        travel_safe: view.travel_safe,
        custom_icon: view.custom_icon.clone(),
        custom_fields: view.custom_fields.clone(),
    };
    let new_id = save_item(to_id, draft, now_ms)?;
    let from_path = session_path(from_id)?;
    let to_path = session_path(to_id)?;
    let _ = (from_path, to_path);
    for attachment in attachments {
        if let Ok(bytes) = read_attachment(from_id, item_id, &attachment.id) {
            let _ = add_attachment(to_id, &new_id, &attachment.filename, &bytes, now_ms);
        }
    }
    if !copy {
        delete_item(from_id, item_id, now_ms)?;
    }
    Ok(new_id)
}

pub(crate) fn item_tags(id: u64) -> Result<Vec<String>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.tags())
}

pub(crate) fn get_item(id: u64, item_id: &str) -> Result<ItemView, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.get(item_id)
}

pub(crate) fn save_item(id: u64, draft: ItemDraft, now_ms: i64) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let item_id = session.opened.body.upsert(draft, now_ms)?;
    persist(session)?;
    Ok(item_id)
}

pub(crate) fn active_session() -> Option<u64> {
    let active = ACTIVE_SESSION.load(Ordering::SeqCst);
    let map = sessions();
    if active != 0 && map.contains_key(&active) {
        return Some(active);
    }
    map.keys().copied().max()
}

pub(crate) struct AutofillHit {
    pub(crate) status: &'static str,
    pub(crate) ids: Vec<String>,
    pub(crate) titles: Vec<String>,
    pub(crate) usernames: Vec<String>,
    pub(crate) saved_cert: String,
    pub(crate) seen_cert: String,
}

pub(crate) fn lookup_autofill(
    id: u64,
    package: &str,
    cert_sha256: &str,
    host: &str,
) -> Result<AutofillHit, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let linked = session.opened.body.linked_logins();
    let apps = linked
        .iter()
        .filter(|item| !item.package.is_empty())
        .map(|item| autofill::SavedApp {
            id: item.id.clone(),
            package: item.package.clone(),
            cert_sha256: item.cert_sha256.clone(),
        })
        .collect::<Vec<_>>();
    let webs = linked
        .iter()
        .filter_map(|item| {
            let host = autofill::host_of(&item.url);
            autofill::registrable_domain(&host).map(|registrable| autofill::SavedWeb {
                id: item.id.clone(),
                registrable,
            })
        })
        .collect::<Vec<_>>();
    let decision = autofill::decide_fill(package, cert_sha256, host, &apps, &webs);
    let (status, ids, saved_cert, seen_cert) = match decision {
        FillDecision::None => ("none", Vec::new(), String::new(), String::new()),
        FillDecision::Offers(ids) => ("offers", ids, String::new(), String::new()),
        FillDecision::SignerChanged { saved, seen, ids } => ("signer_changed", ids, saved, seen),
    };
    let mut titles = Vec::new();
    let mut usernames = Vec::new();
    for item_id in &ids {
        let item = session.opened.body.get(item_id)?;
        titles.push(item_field(&item, "title"));
        usernames.push(item_field(&item, "username"));
    }
    Ok(AutofillHit {
        status,
        ids,
        titles,
        usernames,
        saved_cert,
        seen_cert,
    })
}

pub(crate) struct AutofillSecret {
    pub(crate) username: String,
    pub(crate) password: String,
}

impl std::fmt::Debug for AutofillSecret {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("AutofillSecret")
            .field("username", &self.username)
            .finish_non_exhaustive()
    }
}

pub(crate) fn autofill_secret(id: u64, item_id: &str) -> Result<AutofillSecret, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let item = session.opened.body.get(item_id)?;
    if item.category != "login" {
        return Err(Error::InvalidInput);
    }
    Ok(AutofillSecret {
        username: item_field(&item, "username"),
        password: item_field(&item, "password"),
    })
}

pub(crate) fn lookup_autofill_category(id: u64, category: &str) -> Result<AutofillHit, Error> {
    if category != "card" && category != "identity" {
        return Err(Error::InvalidInput);
    }
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let mut ids = Vec::new();
    let mut titles = Vec::new();
    let mut usernames = Vec::new();
    for row in session.opened.body.list("") {
        if row.category != category {
            continue;
        }
        let item = session.opened.body.get(&row.id)?;
        ids.push(row.id);
        titles.push(item_field(&item, "title"));
        usernames.push(if category == "card" {
            mask_card(item_field(&item, "number"))
        } else {
            let email = item_field(&item, "email");
            if email.is_empty() {
                item_field(&item, "phone")
            } else {
                email
            }
        });
    }
    let status = if ids.is_empty() { "none" } else { "offers" };
    Ok(AutofillHit {
        status,
        ids,
        titles,
        usernames,
        saved_cert: String::new(),
        seen_cert: String::new(),
    })
}

fn mask_card(number: String) -> String {
    let digits: String = number.chars().filter(|ch| ch.is_ascii_digit()).collect();
    if digits.len() < 4 {
        return "••••".to_string();
    }
    format!("•••• {}", &digits[digits.len() - 4..])
}

pub(crate) struct AutofillFields {
    pub(crate) keys: Vec<String>,
    pub(crate) values: Vec<String>,
}

pub(crate) fn autofill_item_fields(id: u64, item_id: &str) -> Result<AutofillFields, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let item = session.opened.body.get(item_id)?;
    let mut keys = Vec::new();
    let mut values = Vec::new();
    for field in &item.fields {
        if field.key == "title" || field.key == "notes" || field.key == "history" {
            continue;
        }
        keys.push(field.key.clone());
        values.push(field.value.clone());
    }
    if item.category == "login" {
        let totp = item_field(&item, "totp");
        if !totp.is_empty() {
            if let Ok(code) =
                crate::core::totp::totp_code(&totp, crate::core::format::now_ms() / 1000)
            {
                keys.push("otp".to_string());
                values.push(code.code);
            }
        }
    }
    if item.category == "identity" {
        let first = item_field(&item, "first_name");
        let last = item_field(&item, "last_name");
        let name = format!("{first} {last}").trim().to_string();
        if !name.is_empty() {
            keys.push("name".to_string());
            values.push(name);
        }
    }
    if item.category == "card" {
        let expiry = item_field(&item, "expiry");
        if let Some((month, year)) = split_expiry(&expiry) {
            keys.push("exp_month".to_string());
            values.push(month);
            keys.push("exp_year".to_string());
            values.push(year);
        }
    }
    Ok(AutofillFields { keys, values })
}

fn split_expiry(expiry: &str) -> Option<(String, String)> {
    let cleaned = expiry.trim();
    let parts: Vec<&str> = cleaned.split(['/', '-', '.']).collect();
    if parts.len() >= 2 {
        return Some((parts[0].trim().to_string(), parts[1].trim().to_string()));
    }
    None
}

pub(crate) fn commit_autofill_card(
    id: u64,
    title: &str,
    holder: String,
    number: String,
    expiry: String,
    cvv: String,
    now_ms: i64,
) -> Result<AutofillSaved, Error> {
    if number.trim().is_empty() {
        return Err(Error::InvalidInput);
    }
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let digits: String = number.chars().filter(|ch| ch.is_ascii_digit()).collect();
    let existing = session.opened.body.list("").into_iter().find(|row| {
        if row.category != "card" {
            return false;
        }
        session
            .opened
            .body
            .get(&row.id)
            .ok()
            .map(|item| {
                item.value("number")
                    .chars()
                    .filter(|ch| ch.is_ascii_digit())
                    .collect::<String>()
                    == digits
            })
            .unwrap_or(false)
    });
    let mut fields = vault::blank_fields("card")?;
    set_item_field(&mut fields, "title", title.to_string());
    set_item_field(&mut fields, "holder", holder);
    set_item_field(&mut fields, "number", number);
    set_item_field(&mut fields, "expiry", expiry);
    set_item_field(&mut fields, "cvv", cvv);
    let updated = existing.is_some();
    let draft = vault::ItemDraft {
        id: existing.map(|row| row.id),
        category: "card".to_string(),
        favorite: false,
        tags: Vec::new(),
        audit_excluded: false,
        fields,
        expires_at: None,
        travel_safe: false,
        custom_icon: None,
        custom_fields: Vec::new(),
    };
    let item_id = session.opened.body.upsert(draft, now_ms)?;
    persist(session)?;
    Ok(AutofillSaved {
        id: item_id,
        updated,
    })
}

pub(crate) fn commit_autofill_identity(
    id: u64,
    title: &str,
    name: String,
    email: String,
    phone: String,
    address: String,
    now_ms: i64,
) -> Result<AutofillSaved, Error> {
    if name.trim().is_empty() && email.trim().is_empty() && phone.trim().is_empty() {
        return Err(Error::InvalidInput);
    }
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let existing = session.opened.body.list("").into_iter().find(|row| {
        if row.category != "identity" {
            return false;
        }
        session
            .opened
            .body
            .get(&row.id)
            .ok()
            .map(|item| {
                (!email.is_empty() && item.value("email").eq_ignore_ascii_case(&email))
                    || item.value("title").eq_ignore_ascii_case(title)
            })
            .unwrap_or(false)
    });
    let mut parts = name.split_whitespace();
    let first = parts.next().unwrap_or("").to_string();
    let last = parts.collect::<Vec<_>>().join(" ");
    let mut fields = vault::blank_fields("identity")?;
    set_item_field(&mut fields, "title", title.to_string());
    set_item_field(&mut fields, "first_name", first);
    set_item_field(&mut fields, "last_name", last);
    set_item_field(&mut fields, "email", email);
    set_item_field(&mut fields, "phone", phone);
    set_item_field(&mut fields, "address", address);
    let updated = existing.is_some();
    let draft = vault::ItemDraft {
        id: existing.map(|row| row.id),
        category: "identity".to_string(),
        favorite: false,
        tags: Vec::new(),
        audit_excluded: false,
        fields,
        expires_at: None,
        travel_safe: false,
        custom_icon: None,
        custom_fields: Vec::new(),
    };
    let item_id = session.opened.body.upsert(draft, now_ms)?;
    persist(session)?;
    Ok(AutofillSaved {
        id: item_id,
        updated,
    })
}

fn set_item_field(fields: &mut [vault::Field], key: &str, value: String) {
    if let Some(field) = fields.iter_mut().find(|field| field.key == key) {
        field.value = value;
    }
}

pub(crate) struct AutofillSaved {
    pub(crate) id: String,
    pub(crate) updated: bool,
}

pub(crate) fn plan_autofill_save(id: u64, request: &SaveRequest) -> Result<bool, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(matches!(
        autofill::plan_save(request, &session.opened.body.linked_logins()),
        autofill::SavePlan::Update(_)
    ))
}

pub(crate) fn commit_autofill_save(
    id: u64,
    request: SaveRequest,
    title: &str,
    password: String,
    now_ms: i64,
) -> Result<AutofillSaved, Error> {
    if password.is_empty() {
        return Err(Error::InvalidInput);
    }
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let (item_id, updated) = session
        .opened
        .body
        .write_autofill_login(&request, title, password, now_ms)?;
    persist(session)?;
    Ok(AutofillSaved {
        id: item_id,
        updated,
    })
}

pub(crate) fn trust_app_signature(
    id: u64,
    package: &str,
    new_cert: &str,
    password: SecretString,
    clock: AttemptClock,
    now_ms: i64,
) -> Result<(), Error> {
    confirm_master_password(id, password, clock)?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .trust_package_signer(package, new_cert, now_ms)?;
    persist(session)
}

fn item_field(item: &ItemView, key: &str) -> String {
    item.fields
        .iter()
        .find(|field| field.key == key)
        .map(|field| field.value.clone())
        .unwrap_or_default()
}

pub(crate) fn set_favorite(
    id: u64,
    item_id: &str,
    favorite: bool,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .set_favorite(item_id, favorite, now_ms)?;
    persist(session)
}

pub(crate) fn set_audit_excluded(
    id: u64,
    item_id: &str,
    excluded: bool,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .set_audit_excluded(item_id, excluded, now_ms)?;
    persist(session)
}

pub(crate) fn audit_counts(
    id: u64,
    now_ms: i64,
    max_age_days: u32,
) -> Result<vault::VaultAudit, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.audit(now_ms, max_age_days))
}

pub(crate) fn audit_items(
    id: u64,
    kind: &str,
    now_ms: i64,
    max_age_days: u32,
) -> Result<Vec<ItemRow>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    if kind == "expiring" {
        return Ok(session.opened.body.expiring_rows(now_ms, max_age_days));
    }
    let ids = session.opened.body.audit_ids(kind, now_ms, max_age_days);
    Ok(session
        .opened
        .body
        .list("")
        .into_iter()
        .filter(|row| ids.iter().any(|id| id == &row.id))
        .collect())
}

pub(crate) fn delete_item(id: u64, item_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.delete(item_id, now_ms)?;
    persist(session)
}

pub(crate) fn list_trash(id: u64, now_ms: i64) -> Result<Vec<vault::TrashRow>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.list_trash(now_ms))
}

pub(crate) fn restore_item(id: u64, item_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.restore(item_id, now_ms)?;
    persist(session)
}

pub(crate) fn purge_item(id: u64, item_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.purge(item_id, now_ms)?;
    persist(session)
}

pub(crate) fn empty_trash(id: u64, now_ms: i64) -> Result<u32, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let count = session.opened.body.empty_trash(now_ms)?;
    persist(session)?;
    Ok(count)
}

pub(crate) fn find_duplicates(id: u64) -> Result<Vec<super::duplicates::DuplicateGroup>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(super::duplicates::find_login_duplicates(
        &session.opened.body,
    ))
}

pub(crate) fn merge_duplicates(id: u64, ids: &[String], now_ms: i64) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let kept = super::duplicates::merge_login_duplicates(&mut session.opened.body, ids, now_ms)?;
    persist(session)?;
    Ok(kept)
}

pub(crate) fn list_conflicts(id: u64) -> Result<Vec<vault::ConflictPair>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.list_conflicts())
}

pub(crate) fn resolve_conflict(
    id: u64,
    copy_id: &str,
    choice: &str,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .resolve_conflict(copy_id, vault::ConflictChoice::parse(choice)?, now_ms)?;
    persist(session)
}

pub(crate) fn wifi_qr_payload(id: u64, item_id: &str) -> Result<String, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let item = session.opened.body.get(item_id)?;
    if item.category != "wifi" {
        return Err(Error::InvalidInput);
    }
    super::wifi::wifi_qr_payload(
        item.value("ssid"),
        item.value("password"),
        item.value("security"),
        super::wifi::hidden_flag(item.value("hidden")),
    )
}

pub(crate) fn export_vault(id: u64, dest: &Path) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    if same_path(&session.path, dest) {
        return Err(Error::InvalidInput);
    }
    let bytes = if session.travel_mode {
        let visible = session.opened.body.clone();
        merge_hidden_from_disk(session)?;
        let sealed = format::seal(&mut session.opened);
        session.opened.body = visible;
        sealed?
    } else {
        format::seal(&mut session.opened)?
    };
    write_private_atomic(dest, &bytes)?;
    let ids = live_ids_for_cleanup(session)?;
    for attachment_id in ids {
        attachments::copy_blob(&session.path, dest, &attachment_id)?;
    }
    Ok(())
}

pub(crate) fn import_vault(src: &Path, dest: &Path, password: SecretString) -> Result<(), Error> {
    let meta = fs::metadata(src).map_err(|_| Error::Io)?;
    if meta.len() > format::MAX_FILE as u64 {
        return Err(Error::TooLarge);
    }
    restore_backup(src, dest, password)
}

/// Checks the backup password in memory, then writes the sealed bytes.
/// A wrong password or a damaged file leaves [dest] untouched.
pub(crate) fn restore_backup(src: &Path, dest: &Path, password: SecretString) -> Result<(), Error> {
    if same_path(src, dest) {
        return Err(Error::InvalidInput);
    }
    let meta = fs::metadata(src).map_err(|_| Error::Io)?;
    if meta.len() > format::MAX_FILE as u64 {
        return Err(Error::TooLarge);
    }
    let bytes = fs::read(src).map_err(|_| Error::Io)?;
    format::validate_sealed(&bytes)?;
    let opened = format::unlock_with_password(&bytes, &password)?;
    drop(opened);
    drop_sessions_at(dest);
    write_private_atomic(dest, &bytes)?;
    copy_restore_attachments(src, dest)?;
    clear_lockout(dest)?;
    Ok(())
}

fn copy_restore_attachments(src: &Path, dest: &Path) -> Result<(), Error> {
    let src_dir = attachments::vault_dir(src);
    if !src_dir.is_dir() {
        return Ok(());
    }
    let ids = attachments::list_blob_ids(&src_dir)?;
    attachments::sync_dirs(&src_dir, &attachments::vault_dir(dest), &ids)
}

pub(crate) struct SharingCard {
    pub(crate) public_key: Vec<u8>,
    pub(crate) card: Vec<u8>,
    pub(crate) fingerprint: Fingerprint,
    pub(crate) qr: QrMatrix,
}

pub(crate) struct SealedItem {
    pub(crate) bytes: Vec<u8>,
    pub(crate) qr: Option<QrMatrix>,
}

pub(crate) fn sharing_card(id: u64) -> Result<SharingCard, Error> {
    {
        let mut map = sessions();
        let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
        let created = session.opened.body.sharing.public_key().is_err();
        if created {
            session.opened.body.sharing.ensure_key()?;
            persist(session)?;
        }
    }
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let public_key = session.opened.body.sharing.public_key()?;
    let card = share::encode_card(&public_key)?;
    let fingerprint = share::fingerprint(&public_key)?;
    let qr = share::qr_matrix(&card)?;
    Ok(SharingCard {
        public_key: public_key.to_vec(),
        card,
        fingerprint,
        qr,
    })
}

pub(crate) fn sharing_contacts(id: u64) -> Result<Vec<ContactView>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.sharing.contacts()
}

pub(crate) fn add_sharing_contact(
    id: u64,
    name: &str,
    card_or_key: &[u8],
) -> Result<String, Error> {
    let public_key = if card_or_key.len() == 32 {
        let mut key = [0u8; 32];
        key.copy_from_slice(card_or_key);
        key
    } else {
        share::decode_card(card_or_key)?
    };
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let contact_id = session.opened.body.sharing.add_contact(name, &public_key)?;
    persist(session)?;
    Ok(contact_id)
}

pub(crate) fn set_sharing_contact_verified(
    id: u64,
    contact_id: &str,
    verified: bool,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .sharing
        .set_verified(contact_id, verified)?;
    persist(session)?;
    Ok(())
}

pub(crate) fn seal_item_for_contact(
    id: u64,
    item_id: &str,
    contact_id: &str,
    omit_totp: bool,
) -> Result<SealedItem, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    if session.opened.body.sharing.public_key().is_err() {
        session.opened.body.sharing.ensure_key()?;
        persist(session)?;
    }
    let sender_secret = session.opened.body.sharing.secret_bytes()?;
    let contact = session
        .opened
        .body
        .sharing
        .contacts()?
        .into_iter()
        .find(|contact| contact.id == contact_id)
        .ok_or(Error::NotFound)?;
    let item = session.opened.body.get(item_id)?;
    let fields = item
        .fields
        .iter()
        .filter(|field| field.key != history::HISTORY_KEY)
        .map(|field| ShareField {
            key: field.key.clone(),
            value: field.value.clone(),
            sensitive: field.sensitive,
        })
        .collect::<Vec<_>>();
    let bytes = share::seal_for(
        &sender_secret,
        &contact.public_key,
        &item.category,
        &fields,
        omit_totp,
        format::now_ms(),
    )?;
    let qr = share::qr_matrix(&bytes).ok();
    Ok(SealedItem { bytes, qr })
}

pub(crate) fn preview_share(
    id: u64,
    blob: &[u8],
) -> Result<(OpenedShare, Option<ContactView>, bool), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let secret = session.opened.body.sharing.secret_bytes()?;
    let opened = share::open_share(&secret, blob, format::now_ms())?;
    let already = session.opened.body.sharing.already_imported(blob);
    let contact = session
        .opened
        .body
        .sharing
        .contacts()?
        .into_iter()
        .find(|contact| contact.public_key.as_slice() == opened.sender);
    Ok((opened, contact, already))
}

pub(crate) fn import_share(id: u64, blob: &[u8], now_ms: i64) -> Result<String, Error> {
    let (opened, _, already) = preview_share(id, blob)?;
    if already {
        return Err(Error::AlreadyImported);
    }
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let category = opened.category.clone();
    let draft = ItemDraft {
        id: None,
        category: category.clone(),
        favorite: false,
        tags: Vec::new(),
        audit_excluded: false,
        expires_at: None,
        travel_safe: false,
        custom_icon: None,
        custom_fields: Vec::new(),
        fields: opened
            .fields
            .into_iter()
            .map(|field| {
                let sensitive = vault::is_sensitive(&category, &field.key);
                vault::Field {
                    key: field.key,
                    value: field.value,
                    sensitive,
                }
            })
            .collect(),
    };
    let item_id = session.opened.body.upsert(draft, now_ms)?;
    session
        .opened
        .body
        .sharing
        .note_imported(blob, opened.expires_ms, format::now_ms());
    persist(session)?;
    Ok(item_id)
}

pub(crate) fn password_history(id: u64, item_id: &str) -> Result<Vec<HistoryEntry>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.password_history(item_id)
}

pub(crate) fn restore_password_history(
    id: u64,
    item_id: &str,
    index: usize,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .restore_password_history(item_id, index, now_ms)?;
    persist(session)
}

pub(crate) fn clear_password_history(id: u64, item_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .clear_password_history(item_id, now_ms)?;
    persist(session)
}

pub(crate) fn preview_import(id: u64, source: &str, bytes: &[u8]) -> Result<ImportPreview, Error> {
    preview_import_with_secret(id, source, bytes, None, None)
}

pub(crate) fn inspect_import(source: &str, bytes: &[u8]) -> Result<import::ImportInspect, Error> {
    import::inspect(ImportSource::parse(source)?, bytes)
}

pub(crate) fn preview_import_with_secret(
    id: u64,
    source: &str,
    bytes: &[u8],
    password: Option<&str>,
    keyfile: Option<&[u8]>,
) -> Result<ImportPreview, Error> {
    let parsed = import::parse_with_secret(ImportSource::parse(source)?, bytes, password, keyfile)?;
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let preview = import::preview(&session.opened.body, &parsed);
    session.pending_import = Some(parsed);
    Ok(preview)
}

pub(crate) fn commit_import(
    id: u64,
    update_duplicates: bool,
    now_ms: i64,
) -> Result<ImportResult, Error> {
    commit_import_with_policy(
        id,
        import::DuplicatePolicy::from_update_flag(update_duplicates),
        now_ms,
    )
}

pub(crate) fn commit_import_policy(
    id: u64,
    policy: &str,
    now_ms: i64,
) -> Result<ImportResult, Error> {
    commit_import_with_policy(id, import::DuplicatePolicy::parse(policy)?, now_ms)
}

fn commit_import_with_policy(
    id: u64,
    policy: import::DuplicatePolicy,
    now_ms: i64,
) -> Result<ImportResult, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    if session.pending_import.is_none() {
        return Err(Error::InvalidInput);
    }
    let snapshot = session.opened.body.clone();
    let parsed = session.pending_import.take().ok_or(Error::InvalidInput)?;
    let result = match import::commit_with_policy(&mut session.opened.body, &parsed, policy, now_ms)
    {
        Ok(result) => result,
        Err(err) => {
            session.opened.body = snapshot;
            session.pending_import = Some(parsed);
            return Err(err);
        }
    };
    if let Err(err) = persist(session) {
        session.opened.body = snapshot;
        session.pending_import = Some(parsed);
        return Err(err);
    }
    Ok(result)
}

pub(crate) fn detect_import(bytes: &[u8], filename: &str) -> String {
    import::detect_source(bytes, filename)
        .map(|source| source.as_str().to_string())
        .unwrap_or_else(|| "unknown".to_string())
}

pub(crate) fn export_kvbackup(id: u64, dest: &Path, password: SecretString) -> Result<(), Error> {
    let path = session_path(id)?;
    crate::core::backup::export_archive(&path, dest, password)
}

pub(crate) fn restore_kvbackup(
    src: &Path,
    dest: &Path,
    backup_password: SecretString,
    master_password: SecretString,
) -> Result<(), Error> {
    crate::core::backup::restore_archive(src, dest, backup_password, master_password)?;
    drop_sessions_at(dest);
    Ok(())
}

pub(crate) fn looks_like_kvbackup(bytes: &[u8]) -> bool {
    crate::core::backup::looks_like(bytes)
}

pub(crate) fn delete_export_file(path: &str) -> bool {
    import::try_delete_export(path)
}

pub(crate) fn breached_item_titles(id: u64) -> Result<Vec<String>, Error> {
    let mut secrets = Vec::new();
    {
        let map = sessions();
        let session = map.get(&id).ok_or(Error::SessionExpired)?;
        for item in session
            .opened
            .body
            .items
            .iter()
            .filter(|item| !item.deleted)
        {
            let title = item
                .fields
                .iter()
                .find(|field| field.key == "title")
                .map(|field| field.value.clone())
                .unwrap_or_default();
            for field in &item.fields {
                if field.key == "password" && !field.value.is_empty() {
                    secrets.push((title.clone(), field.value.clone()));
                }
            }
        }
    }
    let mut titles = Vec::new();
    for (title, mut password) in secrets {
        if hibp::breach_count(&password)? > 0 && !titles.contains(&title) {
            titles.push(title);
        }
        password.zeroize();
    }
    Ok(titles)
}

pub(crate) fn create_with_kdf(
    path: &Path,
    password: SecretString,
    kdf: KdfParams,
    now_ms: i64,
) -> Result<u64, Error> {
    strength::accept_master_password(password.expose_secret())?;
    let mut opened = format::create_vault(&password, kdf, now_ms)?;
    let bytes = format::seal(&mut opened)?;
    FileVaultStore::new(path).write_sealed(&bytes)?;
    clear_lockout(path)?;
    let _ = registry::ensure_migrated(path, false);
    Ok(insert(path, opened))
}

fn insert(path: &Path, mut opened: OpenedVault) -> u64 {
    let purged = opened.body.purge_expired_trash(format::now_ms());
    if purged > 0 {
        opened.mark_payload_dirty();
        if let Ok(bytes) = format::seal(&mut opened) {
            let _ = FileVaultStore::new(path).write_sealed(&bytes);
        }
    }
    let id = NEXT_ID.fetch_add(1, Ordering::Relaxed);
    sessions().insert(
        id,
        SessionInner {
            path: path.to_path_buf(),
            opened,
            pending_import: None,
            travel_mode: false,
            hardware_secrets: Vec::new(),
        },
    );
    ACTIVE_SESSION.store(id, Ordering::SeqCst);
    if let Ok(count) = live_item_count(id) {
        if let Ok(vault_id) = registry::id_for_path(path) {
            let _ = registry::set_item_count(path, &vault_id, count);
        }
    }
    crate::desktop_bridge::on_session_opened();
    id
}

fn persist(session: &mut SessionInner) -> Result<(), Error> {
    session.opened.mark_payload_dirty();
    persist_header(session)?;
    attachments::remove_orphans(&session.path, &live_ids_for_cleanup(session)?)?;
    let count = session
        .opened
        .body
        .items
        .iter()
        .filter(|item| item.is_listed())
        .count() as u32;
    if let Ok(vault_id) = registry::id_for_path(&session.path) {
        let _ = registry::set_item_count(&session.path, &vault_id, count);
    }
    Ok(())
}

fn persist_header(session: &mut SessionInner) -> Result<(), Error> {
    if session.travel_mode {
        let visible = session.opened.body.clone();
        merge_hidden_from_disk(session)?;
        session.opened.mark_payload_dirty();
        let sealed = format::seal(&mut session.opened);
        session.opened.body = visible;
        let bytes = sealed?;
        FileVaultStore::new(&session.path).write_sealed(&bytes)?;
    } else {
        let bytes = format::seal_keep_payload(&mut session.opened)?;
        FileVaultStore::new(&session.path).write_sealed(&bytes)?;
    }
    Ok(())
}

fn migrate_legacy_if_needed(
    path: &Path,
    original: &[u8],
    opened: &mut OpenedVault,
) -> Result<(), Error> {
    if !opened.migrated_from_legacy {
        return Ok(());
    }
    write_premigration_backup(path, original)?;
    opened.mark_payload_dirty();
    let bytes = format::seal(opened)?;
    FileVaultStore::new(path).write_sealed(&bytes)?;
    Ok(())
}

fn write_premigration_backup(path: &Path, original: &[u8]) -> Result<(), Error> {
    let stamp = format::now_ms();
    let mut name = path
        .file_name()
        .unwrap_or_else(|| std::ffi::OsStr::new("vault.keyvault"))
        .to_os_string();
    name.push(format!(".pre-v2-{stamp}"));
    let backup = path.with_file_name(name);
    write_private_atomic(&backup, original)
}

fn merge_hidden_from_disk(session: &mut SessionInner) -> Result<(), Error> {
    let Some(bytes) = FileVaultStore::new(&session.path).read_sealed()? else {
        return Ok(());
    };
    let mut disk = format::unlock_with_key(&bytes, &session.opened.key)?;
    session.opened.body.merge_hidden_from(&disk.body);
    vault::wipe_secrets(&mut disk.body);
    Ok(())
}

fn live_ids_for_cleanup(session: &SessionInner) -> Result<Vec<String>, Error> {
    if !session.travel_mode {
        return Ok(session.opened.body.live_attachment_ids());
    }
    let Some(bytes) = FileVaultStore::new(&session.path).read_sealed()? else {
        return Ok(session.opened.body.live_attachment_ids());
    };
    let mut disk = format::unlock_with_key(&bytes, &session.opened.key)?;
    let ids = disk.body.live_attachment_ids();
    vault::wipe_secrets(&mut disk.body);
    Ok(ids)
}

pub(crate) fn travel_mode(id: u64) -> Result<bool, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.travel_mode)
}

pub(crate) fn set_travel_mode(id: u64, enabled: bool) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    if session.travel_mode == enabled {
        return Ok(());
    }
    if enabled {
        persist(session)?;
        session.travel_mode = true;
        session.opened.body.hide_unless_travel_safe();
        return Ok(());
    }
    let Some(bytes) = FileVaultStore::new(&session.path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    let opened = format::unlock_with_key(&bytes, &session.opened.key)?;
    vault::wipe_secrets(&mut session.opened.body);
    session.opened = opened;
    session.travel_mode = false;
    Ok(())
}

pub(crate) fn set_travel_safe(
    id: u64,
    item_id: &str,
    travel_safe: bool,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .set_travel_safe(item_id, travel_safe, now_ms)?;
    persist(session)?;
    if session.travel_mode {
        session.opened.body.hide_unless_travel_safe();
    }
    Ok(())
}

pub(crate) fn expiring_items(id: u64, now_ms: i64, lead_days: u32) -> Result<Vec<ItemRow>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.expiring_rows(now_ms, lead_days))
}

pub(crate) fn expiry_days(expires_at: &str, now_ms: i64) -> Result<i32, Error> {
    expiry::days_remaining(expires_at, now_ms)
}

pub(crate) fn attachment_usage(id: u64) -> Result<(u64, u64), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let used = if session.travel_mode {
        let Some(bytes) = FileVaultStore::new(&session.path).read_sealed()? else {
            return Ok((0, attachments::MAX_VAULT_BYTES));
        };
        let mut disk = format::unlock_with_key(&bytes, &session.opened.key)?;
        let used = disk.body.attachment_bytes_used();
        vault::wipe_secrets(&mut disk.body);
        used
    } else {
        session.opened.body.attachment_bytes_used()
    };
    Ok((used, attachments::MAX_VAULT_BYTES))
}

pub(crate) fn add_attachment(
    id: u64,
    item_id: &str,
    filename: &str,
    bytes: &[u8],
    now_ms: i64,
) -> Result<AttachmentView, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let used = attachment_usage_locked(session)?;
    let record = attachments::seal_blob(
        &session.path,
        &session.opened.key,
        filename,
        bytes,
        now_ms,
        used,
    )?;
    let view = record.view();
    if let Err(error) = session.opened.body.push_attachment(item_id, record, now_ms) {
        let _ = attachments::delete_blob(&session.path, &view.id);
        return Err(error);
    }
    persist(session)?;
    Ok(view)
}

fn attachment_usage_locked(session: &SessionInner) -> Result<u64, Error> {
    if !session.travel_mode {
        return Ok(session.opened.body.attachment_bytes_used());
    }
    let Some(bytes) = FileVaultStore::new(&session.path).read_sealed()? else {
        return Ok(session.opened.body.attachment_bytes_used());
    };
    let mut disk = format::unlock_with_key(&bytes, &session.opened.key)?;
    let used = disk.body.attachment_bytes_used();
    vault::wipe_secrets(&mut disk.body);
    Ok(used)
}

pub(crate) fn delete_attachment(
    id: u64,
    item_id: &str,
    attachment_id: &str,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session
        .opened
        .body
        .remove_attachment(item_id, attachment_id, now_ms)?;
    persist(session)?;
    attachments::delete_blob(&session.path, attachment_id)?;
    Ok(())
}

pub(crate) fn read_attachment(
    id: u64,
    item_id: &str,
    attachment_id: &str,
) -> Result<Vec<u8>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let record = session
        .opened
        .body
        .attachment_record(item_id, attachment_id)?;
    attachments::open_blob(&session.path, &session.opened.key, &record)
}

pub(crate) fn list_attachments(id: u64, item_id: &str) -> Result<Vec<AttachmentView>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.get(item_id)?.attachments)
}

pub(crate) fn live_attachment_ids(id: u64) -> Result<Vec<String>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    live_ids_for_cleanup(session)
}

pub(crate) fn build_sync_manifest(id: u64, now_ms: i64) -> Result<Vec<u8>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let bytes = FileVaultStore::new(&session.path)
        .read_sealed()?
        .ok_or(Error::NotFound)?;
    let hash = super::folder::vault_sha256(&bytes);
    let ids = live_ids_for_cleanup(session)?;
    super::folder::encode_live_manifest(now_ms, &hash, &ids)
}

pub(crate) fn copy_attachments(id: u64, dest_vault: &Path) -> Result<(), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let ids = live_ids_for_cleanup(session)?;
    for attachment_id in ids {
        attachments::copy_blob(&session.path, dest_vault, &attachment_id)?;
    }
    Ok(())
}

pub(crate) fn sync_attachment_dirs(
    local_vault: &Path,
    remote_dir: &Path,
    live: &[String],
) -> Result<(), Error> {
    attachments::sync_dirs(&attachments::vault_dir(local_vault), remote_dir, live)
}

fn drop_sessions_at(path: &Path) {
    sessions().retain(|_, session| !same_path(&session.path, path));
}

fn same_path(left: &Path, right: &Path) -> bool {
    match (fs::canonicalize(left), fs::canonicalize(right)) {
        (Ok(left), Ok(right)) => left == right,
        _ => left == right,
    }
}

fn session_config(session: &SessionInner) -> Result<SyncConfig, Error> {
    cloud::read_config(
        &session.path,
        &session.opened.key,
        &session.opened.body.vault_id,
    )
}

fn save_session_config(session: &SessionInner, config: &SyncConfig) -> Result<(), Error> {
    cloud::write_config(
        &session.path,
        &session.opened.key,
        &session.opened.body.vault_id,
        config,
    )
}

fn sealed_now(session: &mut SessionInner) -> Result<Vec<u8>, Error> {
    format::seal_keep_payload(&mut session.opened)
}

pub(crate) fn cloud_status_json(id: u64) -> Result<String, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let config = session_config(session)?;
    let status = if config.provider.is_empty() {
        "not_configured"
    } else if config.conflict_count > 0 {
        "conflict"
    } else if config.last_synced_ms > 0 {
        "synced"
    } else {
        "connected"
    };
    let value = serde_json::json!({
        "provider": config.provider,
        "status": status,
        "auto_sync": config.auto_sync,
        "last_synced_ms": config.last_synced_ms,
        "conflict_count": config.conflict_count.max(super::vault::conflict_copy_count(&session.opened.body)),
        "icloud_supported": cloud::icloud_supported(),
        "endpoint": config.endpoint,
        "remote_path": config.remote_path,
        "region": config.region,
        "bucket": config.bucket,
        "prefix": config.prefix,
        "folder_path": config.folder_path,
        "allow_http": config.allow_http,
        "has_token": !config.secrets.access_token.is_empty() || !config.secrets.refresh_token.is_empty(),
        "redirect_uri": config.redirect_uri,
        "account_label": config.account_label,
    });
    serde_json::to_string(&value).map_err(|_| Error::Io)
}

pub(crate) fn cloud_save_config_json(id: u64, json: &str) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let mut incoming: serde_json::Value =
        serde_json::from_str(json).map_err(|_| Error::InvalidInput)?;
    let mut config = session_config(session)?;
    if let Some(provider) = incoming.get("provider").and_then(|v| v.as_str()) {
        config.provider = provider.to_string();
    }
    for (key, slot) in [
        ("endpoint", &mut config.endpoint),
        ("remote_path", &mut config.remote_path),
        ("region", &mut config.region),
        ("bucket", &mut config.bucket),
        ("prefix", &mut config.prefix),
        ("folder_path", &mut config.folder_path),
        ("redirect_uri", &mut config.redirect_uri),
        ("account_label", &mut config.account_label),
    ] {
        if let Some(value) = incoming.get(key).and_then(|v| v.as_str()) {
            *slot = value.to_string();
        }
    }
    if let Some(value) = incoming.get("allow_http").and_then(|v| v.as_bool()) {
        config.allow_http = value;
    }
    if let Some(value) = incoming.get("auto_sync").and_then(|v| v.as_bool()) {
        config.auto_sync = value;
    }
    if config.device_id.is_empty() {
        config.device_id = uuid::Uuid::new_v4().to_string();
    }
    let secrets = &mut config.secrets;
    for (key, slot) in [
        ("username", &mut secrets.username),
        ("password", &mut secrets.password),
        ("bearer", &mut secrets.bearer),
        ("access_key", &mut secrets.access_key),
        ("secret_key", &mut secrets.secret_key),
        ("client_id", &mut secrets.client_id),
        ("client_secret", &mut secrets.client_secret),
        ("access_token", &mut secrets.access_token),
        ("refresh_token", &mut secrets.refresh_token),
    ] {
        if let Some(value) = incoming.get(key).and_then(|v| v.as_str()) {
            if !value.is_empty() {
                *slot = value.to_string();
            }
        }
    }
    if let Some(object) = incoming.as_object_mut() {
        for key in [
            "password",
            "bearer",
            "secret_key",
            "client_secret",
            "access_token",
            "refresh_token",
        ] {
            if let Some(value) = object.get_mut(key) {
                *value = serde_json::Value::String(String::new());
            }
        }
    }
    save_session_config(session, &config)
}

pub(crate) fn cloud_oauth_start(id: u64, provider: &str) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let mut config = session_config(session)?;
    config.provider = provider.to_string();
    let (verifier, challenge) = cloud::pkce_pair()?;
    config.secrets.pkce_verifier = verifier;
    if config.secrets.client_id.is_empty() {
        return Err(Error::InvalidInput);
    }
    let url = cloud::oauth_authorize_url(
        provider,
        &config.secrets.client_id,
        &config.redirect_uri,
        &challenge,
    )?;
    save_session_config(session, &config)?;
    Ok(url)
}

pub(crate) fn cloud_oauth_finish(id: u64, code: &str) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let mut config = session_config(session)?;
    let http = UreqClient;
    let (access, refresh) = cloud::exchange_oauth_code(
        &http,
        &config.provider,
        &config.secrets.client_id,
        &config.redirect_uri,
        code,
        &config.secrets.pkce_verifier,
    )?;
    config.secrets.access_token = access;
    if !refresh.is_empty() {
        config.secrets.refresh_token = refresh;
    }
    config.secrets.pkce_verifier.clear();
    if let Ok(label) =
        cloud::oauth_account_label(&http, &config.provider, &config.secrets.access_token)
    {
        config.account_label = label;
    }
    save_session_config(session, &config)
}

pub(crate) fn cloud_refresh_token(id: u64) -> Result<String, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let config = session_config(session)?;
    Ok(config.secrets.refresh_token.clone())
}

fn ensure_oauth_access(session: &SessionInner) -> Result<SyncConfig, Error> {
    let mut config = session_config(session)?;
    if !matches!(config.provider.as_str(), "gdrive" | "dropbox" | "onedrive") {
        return Ok(config);
    }
    if config.secrets.refresh_token.is_empty() || config.secrets.client_id.is_empty() {
        return Ok(config);
    }
    if !config.secrets.access_token.is_empty() {
        return Ok(config);
    }
    let http = UreqClient;
    let (access, refresh) = cloud::refresh_oauth_token(
        &http,
        &config.provider,
        &config.secrets.client_id,
        &config.secrets.refresh_token,
    )?;
    config.secrets.access_token = access;
    if !refresh.is_empty() {
        config.secrets.refresh_token = refresh;
    }
    save_session_config(session, &config)?;
    Ok(config)
}

fn refresh_oauth_access(session: &SessionInner) -> Result<SyncConfig, Error> {
    let mut config = session_config(session)?;
    if config.secrets.refresh_token.is_empty() || config.secrets.client_id.is_empty() {
        return Err(Error::InvalidInput);
    }
    let http = UreqClient;
    let (access, refresh) = cloud::refresh_oauth_token(
        &http,
        &config.provider,
        &config.secrets.client_id,
        &config.secrets.refresh_token,
    )?;
    config.secrets.access_token = access;
    if !refresh.is_empty() {
        config.secrets.refresh_token = refresh;
    }
    save_session_config(session, &config)?;
    Ok(config)
}

pub(crate) fn cloud_test_connection(id: u64) -> Result<(), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let config = ensure_oauth_access(session)?;
    let http = UreqClient;
    let mut backend = cloud::backend_for(&config, &http)?;
    match backend.test_connection() {
        Ok(()) => Ok(()),
        Err(_) if matches!(config.provider.as_str(), "gdrive" | "dropbox" | "onedrive") => {
            let refreshed = refresh_oauth_access(session)?;
            let mut backend = cloud::backend_for(&refreshed, &http)?;
            backend.test_connection()
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn cloud_disconnect(id: u64) -> Result<(), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let path = cloud::config_path(&session.path);
    if path.is_file() {
        fs::remove_file(path).map_err(|_| Error::Io)?;
    }
    Ok(())
}

fn apply_sync_result(
    session: &mut SessionInner,
    merged: Vec<u8>,
    conflicts: u32,
    etag: String,
    now_ms: i64,
) -> Result<String, Error> {
    cloud::apply_merged_session(&mut session.opened, &merged)?;
    persist(session)?;
    let mut config = session_config(session)?;
    config.last_synced_ms = now_ms;
    config.last_etag = etag;
    config.conflict_count = conflicts;
    save_session_config(session, &config)?;
    let value = serde_json::json!({
        "conflict_count": conflicts,
        "last_synced_ms": now_ms,
        "status": if conflicts > 0 { "conflict" } else { "synced" },
    });
    serde_json::to_string(&value).map_err(|_| Error::Io)
}

pub(crate) fn cloud_sync_now(id: u64, now_ms: i64) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let config = ensure_oauth_access(session)?;
    if config.provider.is_empty() {
        return Err(Error::InvalidInput);
    }
    let local = sealed_now(session)?;
    let http = UreqClient;
    let mut backend = cloud::backend_for(&config, &http)?;
    let synced = cloud::sync_with_backend(
        backend.as_mut(),
        &local,
        &session.opened.key,
        &session.path,
        &config.last_etag,
    );
    let (merged, report) = match synced {
        Ok(value) => value,
        Err(_) if matches!(config.provider.as_str(), "gdrive" | "dropbox" | "onedrive") => {
            let refreshed = refresh_oauth_access(session)?;
            let mut backend = cloud::backend_for(&refreshed, &http)?;
            cloud::sync_with_backend(
                backend.as_mut(),
                &local,
                &session.opened.key,
                &session.path,
                &refreshed.last_etag,
            )?
        }
        Err(error) => return Err(error),
    };
    apply_sync_result(session, merged, report.conflict_count, report.etag, now_ms)
}

pub(crate) fn cloud_merge_remote_bytes(
    id: u64,
    remote: Vec<u8>,
    now_ms: i64,
) -> Result<Vec<u8>, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let local = sealed_now(session)?;
    let remote_opt = if remote.is_empty() {
        None
    } else {
        Some(remote.as_slice())
    };
    let (merged, conflicts) =
        cloud::merge_remote_into_local(&local, remote_opt, &session.opened.key, &session.path)?;
    apply_sync_result(session, merged.clone(), conflicts, String::new(), now_ms)?;
    Ok(merged)
}

pub(crate) fn cloud_read_merged_bytes(id: u64) -> Result<Vec<u8>, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    sealed_now(session)
}

fn lockout_path(vault: &Path) -> PathBuf {
    let mut name = vault
        .file_name()
        .unwrap_or_else(|| std::ffi::OsStr::new("vault"))
        .to_os_string();
    name.push(".lockout");
    vault.with_file_name(name)
}

fn read_lockout(vault: &Path) -> Result<LockoutState, Error> {
    let path = lockout_path(vault);
    if !path.exists() {
        return Ok(LockoutState::default());
    }
    let bytes = fs::read(&path).map_err(|_| Error::Io)?;
    Ok(serde_json::from_slice(&bytes).unwrap_or_default())
}

fn lockout_remaining(state: &LockoutState, clock: AttemptClock) -> u64 {
    let wall_left = if clock.wall_ms < state.locked_until_ms {
        (state.locked_until_ms - clock.wall_ms) as u64
    } else {
        0
    };
    let elapsed_left = if state.boot_count == 0 || state.wait_ms == 0 {
        0
    } else if clock.boot_count == state.boot_count {
        let passed = clock.elapsed_ms.saturating_sub(state.elapsed_at_ms);
        state.wait_ms.saturating_sub(passed)
    } else {
        // A reboot resets elapsed time. The full wait still applies.
        state.wait_ms
    };
    wall_left.max(elapsed_left)
}

fn enforce_lockout(vault: &Path, clock: AttemptClock) -> Result<(), Error> {
    let state = read_lockout(vault)?;
    let wait_ms = lockout_remaining(&state, clock);
    if wait_ms > 0 {
        return Err(Error::LockedOut(wait_ms.div_ceil(1000).max(1)));
    }
    Ok(())
}

fn note_failure(vault: &Path, clock: AttemptClock) -> Result<(), Error> {
    let mut state = read_lockout(vault)?;
    state.failures = state.failures.saturating_add(1);
    let delay = delay_secs(state.failures);
    let delay_ms = delay.saturating_mul(1000);
    state.wait_ms = delay_ms;
    state.elapsed_at_ms = clock.elapsed_ms;
    state.boot_count = clock.boot_count;
    let delay_i = i64::try_from(delay_ms).unwrap_or(i64::MAX);
    state.locked_until_ms = clock.wall_ms.saturating_add(delay_i);
    write_private_atomic(
        &lockout_path(vault),
        &serde_json::to_vec(&state).unwrap_or_default(),
    )
}

fn clear_lockout(vault: &Path) -> Result<(), Error> {
    let path = lockout_path(vault);
    if path.exists() {
        fs::remove_file(path).map_err(|_| Error::Io)?;
    }
    Ok(())
}

pub(crate) fn create_passkey(
    id: u64,
    request_json: &str,
    origin: &str,
    calling_package_sig_hash: Option<&str>,
    client_data_hash: Option<&[u8]>,
    now_ms: i64,
) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let response = passkey::create_passkey(
        &mut session.opened.body,
        request_json,
        origin,
        calling_package_sig_hash,
        client_data_hash,
        now_ms,
    )?;
    persist(session)?;
    Ok(response)
}

pub(crate) fn get_passkey_assertion(
    id: u64,
    request_json: &str,
    credential_id: &str,
    origin: &str,
    calling_package_sig_hash: Option<&str>,
    client_data_hash: Option<&[u8]>,
    now_ms: i64,
) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let response = passkey::get_passkey_assertion(
        &mut session.opened.body,
        request_json,
        credential_id,
        origin,
        calling_package_sig_hash,
        client_data_hash,
        now_ms,
    )?;
    persist(session)?;
    Ok(response)
}

pub(crate) fn list_all_passkeys(id: u64) -> Result<Vec<PasskeySummary>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(passkey::list_all(&session.opened.body))
}

pub(crate) fn list_passkeys_for_rp(id: u64, rp_id: &str) -> Result<Vec<PasskeySummary>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(passkey::list_for_rp(&session.opened.body, rp_id))
}

pub(crate) fn list_passkeys_for_item(id: u64, item_id: &str) -> Result<Vec<PasskeySummary>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    let item = session
        .opened
        .body
        .items
        .iter()
        .find(|item| item.id == item_id && !item.deleted)
        .ok_or(Error::NotFound)?;
    Ok(passkey::list_for_login(&session.opened.body, item))
}

pub(crate) fn delete_passkey(id: u64, credential_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    passkey::delete_passkey(&mut session.opened.body, credential_id, now_ms)?;
    persist(session)
}

pub(crate) fn link_passkey_to_item(
    id: u64,
    credential_id: &str,
    item_id: Option<&str>,
    now_ms: i64,
) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    passkey::link_passkey_to_item(&mut session.opened.body, credential_id, item_id, now_ms)?;
    persist(session)
}

fn delay_secs(failures: u32) -> u64 {
    // The first three misses are free. The fourth starts 5, 10, 20, 40, 60.
    match failures {
        0..=3 => 0,
        4 => 5,
        5 => 10,
        6 => 20,
        7 => 40,
        _ => 60,
    }
}

#[cfg(test)]
mod tests {
    use secrecy::SecretString;

    use super::*;
    use crate::core::testutil::Scratch;

    fn pw(text: &str) -> SecretString {
        SecretString::from(text.to_string())
    }

    fn fast_create(path: &Path) -> u64 {
        create_with_kdf(
            path,
            pw("correct horse battery staple"),
            KdfParams::fast_for_tests().unwrap(),
            1_000,
        )
        .unwrap()
    }

    #[test]
    fn cloud_config_survives_lock_and_unlock() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        cloud_save_config_json(
            id,
            r#"{"provider":"folder","folder_path":"content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FKeyVault","account_label":"Internal storage/Documents/KeyVault","auto_sync":true}"#,
        )
        .unwrap();
        lock_session(id);
        let opened = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_000),
        )
        .unwrap();
        let status: serde_json::Value =
            serde_json::from_str(&cloud_status_json(opened).unwrap()).unwrap();
        assert_eq!(status["provider"], "folder");
        assert_eq!(status["status"], "connected");
        assert_eq!(
            status["folder_path"],
            "content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FKeyVault"
        );
        assert_eq!(
            status["account_label"],
            "Internal storage/Documents/KeyVault"
        );
        lock_session(opened);
    }

    #[test]
    fn lock_drops_the_session_and_wrong_passwords_back_off() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        assert!(vault_id(id).is_ok());
        lock_session(id);
        assert_eq!(vault_id(id).unwrap_err(), Error::SessionExpired);

        for wall in [10_000, 10_100, 10_200] {
            assert_eq!(
                unlock_session(
                    &path,
                    pw("not-the-master-password"),
                    AttemptClock::wall(wall),
                )
                .unwrap_err(),
                Error::WrongPassword
            );
        }
        assert_eq!(
            unlock_session(
                &path,
                pw("not-the-master-password"),
                AttemptClock::wall(10_300),
            )
            .unwrap_err(),
            Error::WrongPassword
        );
        assert!(matches!(
            unlock_session(
                &path,
                pw("not-the-master-password"),
                AttemptClock::wall(10_400),
            )
            .unwrap_err(),
            Error::LockedOut(_)
        ));
        // Moving the wall clock forward does not skip the elapsed wait.
        let skewed = AttemptClock {
            wall_ms: 1_000_000,
            elapsed_ms: 10_000,
            boot_count: 1,
        };
        assert!(matches!(
            unlock_session(&path, pw("correct horse battery staple"), skewed).unwrap_err(),
            Error::LockedOut(_)
        ));
        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(20_000),
        )
        .unwrap();
        assert!(vault_id(id).is_ok());
        lock_session(id);
    }

    #[test]
    fn restore_checks_the_password_before_replacing_the_vault() {
        let scratch = Scratch::new();
        let src = scratch.vault();
        let id = fast_create(&src);
        lock_session(id);
        let dest = src.with_file_name("restored.keyvault");
        let err = restore_backup(&src, &dest, pw("not-the-master-password")).unwrap_err();
        assert_eq!(err, Error::WrongPassword);
        assert!(!dest.exists());

        restore_backup(&src, &dest, pw("correct horse battery staple")).unwrap();
        assert!(dest.exists());
        let restored = unlock_session(
            &dest,
            pw("correct horse battery staple"),
            AttemptClock::wall(90_000),
        )
        .unwrap();
        assert!(vault_id(restored).is_ok());
        lock_session(restored);
    }

    #[test]
    fn short_master_password_is_rejected() {
        let scratch = Scratch::new();
        let err = create_with_kdf(
            &scratch.vault(),
            pw("short-pass"),
            KdfParams::fast_for_tests().unwrap(),
            1,
        )
        .unwrap_err();
        assert_eq!(err, Error::WeakPassword);
    }

    #[test]
    fn backup_keeps_the_sharing_key_and_contacts() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let card = sharing_card(id).unwrap();
        let other = share::generate_sharing_key().unwrap();
        let packed = share::encode_card(other.public_bytes()).unwrap();
        let contact = add_sharing_contact(id, "Ada", &packed).unwrap();
        set_sharing_contact_verified(id, &contact, true).unwrap();
        lock_session(id);

        let backup = path.with_file_name("backup.keyvault");
        std::fs::copy(&path, &backup).unwrap();
        let restored_path = path.with_file_name("restored.keyvault");
        restore_backup(&backup, &restored_path, pw("correct horse battery staple")).unwrap();
        let again = unlock_session(
            &restored_path,
            pw("correct horse battery staple"),
            AttemptClock::wall(90_000),
        )
        .unwrap();
        let card_again = sharing_card(again).unwrap();
        assert_eq!(card_again.public_key, card.public_key);
        let contacts = sharing_contacts(again).unwrap();
        assert_eq!(contacts.len(), 1);
        assert!(contacts[0].verified);
        assert_eq!(contacts[0].name, "Ada");
        assert_eq!(
            contacts[0].fingerprint.words.len(),
            share::FINGERPRINT_WORDS
        );
        lock_session(again);
    }

    #[test]
    fn confirm_checks_the_master_password_without_replacing_the_session() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        assert!(confirm_master_password(
            id,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_000)
        )
        .is_ok());
        assert_eq!(
            confirm_master_password(id, pw("not-the-master-password"), AttemptClock::wall(4_000),)
                .unwrap_err(),
            Error::WrongPassword
        );
        assert!(vault_id(id).is_ok());
        lock_session(id);
        assert_eq!(
            confirm_master_password(
                id,
                pw("correct horse battery staple"),
                AttemptClock::wall(5_000)
            )
            .unwrap_err(),
            Error::SessionExpired
        );
    }

    #[test]
    fn legacy_unlock_writes_a_premigration_backup_and_v2_file() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let vault_id = vault_id(id).unwrap();
        lock_session(id);
        let current = fs::read(&path).unwrap();
        let opened =
            format::unlock_with_password(&current, &pw("correct horse battery staple")).unwrap();
        let body = serde_json::to_vec(&opened.body).unwrap();
        let legacy = format::seal_legacy(&opened, 2, &body).unwrap();
        fs::write(&path, &legacy).unwrap();
        assert!(format::is_legacy_file(&legacy).unwrap());

        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_000),
        )
        .unwrap();
        assert_eq!(super::vault_id(id).unwrap(), vault_id);
        let rewritten = fs::read(&path).unwrap();
        assert!(!format::is_legacy_file(&rewritten).unwrap());
        let backups: Vec<_> = fs::read_dir(path.parent().unwrap())
            .unwrap()
            .filter_map(|entry| entry.ok())
            .map(|entry| entry.file_name().to_string_lossy().into_owned())
            .filter(|name| name.contains(".pre-v2-"))
            .collect();
        assert_eq!(backups.len(), 1);
        let backup = path.parent().unwrap().join(&backups[0]);
        assert_eq!(fs::read(&backup).unwrap(), legacy);
        lock_session(id);
    }

    #[test]
    fn recovery_key_unlocks_and_rotation_invalidates_the_old_key() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let reveal = generate_recovery_key(
            id,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_500),
        )
        .unwrap();
        assert!(reveal.grouped.contains('-'));
        assert!(reveal.qr_size > 0);
        lock_session(id);

        let id =
            unlock_session_with_recovery(&path, pw(&reveal.grouped), AttemptClock::wall(3_000))
                .unwrap();
        let rotated = generate_recovery_key(
            id,
            pw("correct horse battery staple"),
            AttemptClock::wall(3_500),
        )
        .unwrap();
        lock_session(id);
        assert_eq!(
            unlock_session_with_recovery(&path, pw(&reveal.grouped), AttemptClock::wall(4_000))
                .unwrap_err(),
            Error::WrongPassword
        );
        let id =
            unlock_session_with_recovery(&path, pw(&rotated.grouped), AttemptClock::wall(5_000))
                .unwrap();
        assert!(vault_id(id).is_ok());
        lock_session(id);
    }

    #[test]
    fn change_master_password_rejects_a_wrong_current_password_on_v2() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let before = fs::read(&path).unwrap();
        assert_eq!(
            change_master_password(
                id,
                pw("not-the-master-password"),
                pw("a-brand-new-master-password"),
                AttemptClock::wall(2_000),
            )
            .unwrap_err(),
            Error::WrongPassword
        );
        assert_eq!(fs::read(&path).unwrap(), before);
        assert!(vault_id(id).is_ok());
        change_master_password(
            id,
            pw("correct horse battery staple"),
            pw("a-brand-new-master-password"),
            AttemptClock::wall(8_000),
        )
        .unwrap();
        lock_session(id);
        assert_eq!(
            unlock_session(
                &path,
                pw("correct horse battery staple"),
                AttemptClock::wall(9_000)
            )
            .unwrap_err(),
            Error::WrongPassword
        );
        let id = unlock_session(
            &path,
            pw("a-brand-new-master-password"),
            AttemptClock::wall(20_000),
        )
        .unwrap();
        lock_session(id);
    }

    #[test]
    fn change_master_password_rejects_a_wrong_current_password_after_v1_migration() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let vault_id = super::vault_id(id).unwrap();
        lock_session(id);
        let current = fs::read(&path).unwrap();
        let opened =
            format::unlock_with_password(&current, &pw("correct horse battery staple")).unwrap();
        let body = serde_json::to_vec(&opened.body).unwrap();
        let legacy = format::seal_legacy(&opened, 2, &body).unwrap();
        fs::write(&path, &legacy).unwrap();
        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_000),
        )
        .unwrap();
        assert_eq!(super::vault_id(id).unwrap(), vault_id);
        let before = fs::read(&path).unwrap();
        assert_eq!(
            change_master_password(
                id,
                pw("not-the-master-password"),
                pw("a-brand-new-master-password"),
                AttemptClock::wall(3_000),
            )
            .unwrap_err(),
            Error::WrongPassword
        );
        assert_eq!(fs::read(&path).unwrap(), before);
        lock_session(id);
    }

    #[test]
    fn generate_recovery_key_rejects_a_wrong_password() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let before = fs::read(&path).unwrap();
        assert_eq!(
            generate_recovery_key(id, pw("not-the-master-password"), AttemptClock::wall(2_000))
                .err(),
            Some(Error::WrongPassword)
        );
        assert_eq!(fs::read(&path).unwrap(), before);
        lock_session(id);
    }

    fn enroll_mock(
        id: u64,
        mock: &crate::core::ctap::MockAuthenticator,
        nickname: &str,
        transport: &str,
    ) -> (Vec<u8>, Vec<u8>) {
        let mut hash = [0u8; 32];
        crate::core::crypto::fill_random(&mut hash).unwrap();
        let made = crate::core::ctap::parse_make_credential(&mock.transceive(
            &crate::core::ctap::make_credential_command(&hash, b"user", None).unwrap(),
        ))
        .unwrap();
        let mut salt = [0u8; 32];
        crate::core::crypto::fill_random(&mut salt).unwrap();
        let hmac = mock.hmac_for_salt(&salt).to_vec();
        enroll_hardware_key(
            id,
            pw("correct horse battery staple"),
            nickname.to_string(),
            transport.to_string(),
            made.credential_id.clone(),
            salt.to_vec(),
            hmac.clone(),
            AttemptClock::wall(3_000),
        )
        .unwrap();
        (made.credential_id, hmac)
    }

    #[test]
    fn hardware_key_enroll_unlock_remove_and_recovery_fallback() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let recovery = generate_recovery_key(
            id,
            pw("correct horse battery staple"),
            AttemptClock::wall(2_000),
        )
        .unwrap();
        let primary = crate::core::ctap::MockAuthenticator::new();
        let backup = crate::core::ctap::MockAuthenticator::new();
        let (primary_id, _) = enroll_mock(id, &primary, "Primary", "nfc");
        let (backup_id, _) = enroll_mock(id, &backup, "Backup", "usb");
        lock_session(id);

        assert_eq!(
            unlock_session(
                &path,
                pw("correct horse battery staple"),
                AttemptClock::wall(4_000)
            )
            .unwrap_err(),
            Error::HardwareRequired
        );
        assert_eq!(
            unlock_session(
                &path,
                pw("not-the-master-password"),
                AttemptClock::wall(5_000)
            )
            .unwrap_err(),
            Error::WrongPassword
        );

        let bytes = fs::read(&path).unwrap();
        let (_, keys) = crate::core::format::inspect_hardware(&bytes).unwrap();
        let primary_slot = keys
            .iter()
            .find(|key| key.credential_id == primary_id)
            .unwrap();
        let backup_slot = keys
            .iter()
            .find(|key| key.credential_id == backup_id)
            .unwrap();
        let primary_salt: [u8; 32] = primary_slot.salt.clone().try_into().unwrap();
        let backup_salt: [u8; 32] = backup_slot.salt.clone().try_into().unwrap();

        assert_eq!(
            unlock_session_with_hardware(
                &path,
                pw("correct horse battery staple"),
                &primary_id,
                &[0u8; 32],
                AttemptClock::wall(12_000),
            )
            .unwrap_err(),
            Error::WrongPassword
        );
        let id = unlock_session_with_hardware(
            &path,
            pw("correct horse battery staple"),
            &primary_id,
            &primary.hmac_for_salt(&primary_salt),
            AttemptClock::wall(20_000),
        )
        .unwrap();
        lock_session(id);
        let id = unlock_session_with_hardware(
            &path,
            pw("correct horse battery staple"),
            &backup_id,
            &backup.hmac_for_salt(&backup_salt),
            AttemptClock::wall(21_000),
        )
        .unwrap();
        let slot_id = vault_security(id)
            .unwrap()
            .hardware_keys
            .iter()
            .find(|key| key.nickname == "Backup")
            .unwrap()
            .id
            .clone();
        remove_hardware_key(
            id,
            pw("correct horse battery staple"),
            slot_id,
            AttemptClock::wall(22_000),
        )
        .unwrap();
        lock_session(id);

        let id =
            unlock_session_with_recovery(&path, pw(&recovery.grouped), AttemptClock::wall(23_000))
                .unwrap();
        assert!(vault_id(id).is_ok());
        lock_session(id);
    }

    #[test]
    fn passkeys_survive_lock_and_unlock() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let request = serde_json::json!({
            "rp": {"id": "example.com", "name": "Example"},
            "user": {
                "id": "dXNlci1oYW5kbGUtMQ",
                "name": "ada@example.com",
                "displayName": "Ada"
            },
            "challenge": "Y2hhbGxlbmdlLWJ5dGVzLTEyMzQ1Ng",
            "pubKeyCredParams": [{"type": "public-key", "alg": -7}]
        })
        .to_string();
        create_passkey(id, &request, "https://example.com", None, None, 2_000).unwrap();
        assert_eq!(list_all_passkeys(id).unwrap().len(), 1);
        lock_session(id);
        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(3_000),
        )
        .unwrap();
        let rows = list_all_passkeys(id).unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].rp_id, "example.com");
        assert_eq!(rows[0].algorithm, "ES256");
        lock_session(id);
    }

    #[test]
    fn link_passkey_survives_lock_and_unlock() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        let login = save_item(
            id,
            crate::core::vault::login_draft(
                "Example",
                "ada@example.com",
                "secret",
                "https://example.com",
                "",
                None,
            ),
            1_500,
        )
        .unwrap();
        let request = serde_json::json!({
            "rp": {"id": "example.com", "name": "Example"},
            "user": {
                "id": "dXNlci1oYW5kbGUtMQ",
                "name": "ada@example.com",
                "displayName": "Ada"
            },
            "challenge": "Y2hhbGxlbmdlLWJ5dGVzLTEyMzQ1Ng",
            "pubKeyCredParams": [{"type": "public-key", "alg": -7}]
        })
        .to_string();
        create_passkey(id, &request, "https://example.com", None, None, 2_000).unwrap();
        let cred = list_all_passkeys(id).unwrap()[0].credential_id.clone();
        assert_eq!(
            list_all_passkeys(id).unwrap()[0].linked_item_id.as_deref(),
            Some(login.as_str())
        );
        link_passkey_to_item(id, &cred, None, 2_500).unwrap();
        lock_session(id);
        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(3_000),
        )
        .unwrap();
        assert!(list_all_passkeys(id).unwrap()[0].linked_item_id.is_none());
        link_passkey_to_item(id, &cred, Some(&login), 3_500).unwrap();
        lock_session(id);
        let id = unlock_session(
            &path,
            pw("correct horse battery staple"),
            AttemptClock::wall(4_000),
        )
        .unwrap();
        assert_eq!(
            list_all_passkeys(id).unwrap()[0].linked_item_id.as_deref(),
            Some(login.as_str())
        );
        lock_session(id);
    }
}
