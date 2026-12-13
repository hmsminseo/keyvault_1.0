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

use super::crypto::{KdfParams, VaultKey, MIN_MASTER_CHARS};
use super::error::Error;
use super::format::{self, OpenedVault};
use super::share::{self, ContactView, Fingerprint, OpenedShare, QrMatrix, ShareField};
use super::store::{write_private_atomic, FileVaultStore, VaultStore};
use super::vault::{self, ItemDraft, ItemQuery, ItemRow, ItemView};

struct SessionInner {
    path: PathBuf,
    opened: OpenedVault,
}

impl Drop for SessionInner {
    fn drop(&mut self) {
        vault::wipe_secrets(&mut self.opened.body);
    }
}

static SESSIONS: std::sync::LazyLock<Mutex<HashMap<u64, SessionInner>>> =
    std::sync::LazyLock::new(|| Mutex::new(HashMap::new()));
static NEXT_ID: AtomicU64 = AtomicU64::new(1);

#[derive(Serialize, Deserialize, Default)]
struct LockoutState {
    failures: u32,
    locked_until_ms: i64,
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
    now_ms: i64,
) -> Result<u64, Error> {
    enforce_lockout(path, now_ms)?;
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::unlock_with_password(&bytes, &password) {
        Ok(opened) => {
            clear_lockout(path)?;
            Ok(insert(path, opened))
        }
        Err(Error::WrongPassword) => {
            note_failure(path, now_ms)?;
            Err(Error::WrongPassword)
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn unlock_with_vault_key(path: &Path, key: VaultKey) -> Result<u64, Error> {
    let Some(bytes) = FileVaultStore::new(path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    let opened = format::unlock_with_key(&bytes, &key)?;
    clear_lockout(path)?;
    Ok(insert(path, opened))
}

pub(crate) fn lock_session(id: u64) {
    sessions().remove(&id);
}

/// Checks the master password against the vault file without opening another
/// session. A wrong password uses the same lockout counter as unlock.
pub(crate) fn confirm_master_password(
    id: u64,
    password: SecretString,
    now_ms: i64,
) -> Result<(), Error> {
    let path = {
        let map = sessions();
        map.get(&id).ok_or(Error::SessionExpired)?.path.clone()
    };
    enforce_lockout(&path, now_ms)?;
    let Some(bytes) = FileVaultStore::new(&path).read_sealed()? else {
        return Err(Error::NotFound);
    };
    match format::unlock_with_password(&bytes, &password) {
        Ok(mut opened) => {
            vault::wipe_secrets(&mut opened.body);
            clear_lockout(&path)?;
            Ok(())
        }
        Err(Error::WrongPassword) => {
            note_failure(&path, now_ms)?;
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

pub(crate) fn change_master_password(id: u64, new_password: SecretString) -> Result<(), Error> {
    if new_password.expose_secret().chars().count() < MIN_MASTER_CHARS {
        return Err(Error::WeakPassword);
    }
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    format::change_password(&mut session.opened, &new_password)?;
    persist(session)
}

pub(crate) fn list_items(id: u64, query: &ItemQuery) -> Result<Vec<ItemRow>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.list_filtered(query))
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

pub(crate) fn export_vault(id: u64, dest: &Path) -> Result<(), Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    if same_path(&session.path, dest) {
        return Err(Error::InvalidInput);
    }
    let bytes = format::seal(&session.opened)?;
    write_private_atomic(dest, &bytes)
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
    clear_lockout(dest)?;
    Ok(())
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
    session.opened.body.sharing.note_imported(blob);
    persist(session)?;
    Ok(item_id)
}

fn create_with_kdf(
    path: &Path,
    password: SecretString,
    kdf: KdfParams,
    now_ms: i64,
) -> Result<u64, Error> {
    if password.expose_secret().chars().count() < MIN_MASTER_CHARS {
        return Err(Error::WeakPassword);
    }
    let opened = format::create_vault(&password, kdf, now_ms)?;
    let bytes = format::seal(&opened)?;
    FileVaultStore::new(path).write_sealed(&bytes)?;
    clear_lockout(path)?;
    Ok(insert(path, opened))
}

fn insert(path: &Path, opened: OpenedVault) -> u64 {
    let id = NEXT_ID.fetch_add(1, Ordering::Relaxed);
    sessions().insert(
        id,
        SessionInner {
            path: path.to_path_buf(),
            opened,
        },
    );
    id
}

fn persist(session: &SessionInner) -> Result<(), Error> {
    let bytes = format::seal(&session.opened)?;
    FileVaultStore::new(&session.path).write_sealed(&bytes)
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

fn enforce_lockout(vault: &Path, now_ms: i64) -> Result<(), Error> {
    let state = read_lockout(vault)?;
    if now_ms < state.locked_until_ms {
        let wait_ms = (state.locked_until_ms - now_ms) as u64;
        return Err(Error::LockedOut(wait_ms.div_ceil(1000).max(1)));
    }
    Ok(())
}

fn note_failure(vault: &Path, now_ms: i64) -> Result<(), Error> {
    let mut state = read_lockout(vault)?;
    state.failures = state.failures.saturating_add(1);
    let delay = delay_secs(state.failures);
    if delay > 0 {
        let delay_ms = i64::try_from(delay.saturating_mul(1000)).unwrap_or(i64::MAX);
        state.locked_until_ms = now_ms.saturating_add(delay_ms);
    }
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

fn delay_secs(failures: u32) -> u64 {
    if failures < 5 {
        return 0;
    }
    let shift = (failures - 5).min(4);
    (5u64 << shift).min(60)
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
    fn lock_drops_the_session_and_wrong_passwords_back_off() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = fast_create(&path);
        assert!(vault_id(id).is_ok());
        lock_session(id);
        assert_eq!(vault_id(id).unwrap_err(), Error::SessionExpired);

        for n in 0..4 {
            let err = unlock_session(&path, pw("not-the-master-password"), 10_000 + i64::from(n))
                .unwrap_err();
            assert_eq!(err, Error::WrongPassword);
        }
        assert_eq!(
            unlock_session(&path, pw("not-the-master-password"), 20_000).unwrap_err(),
            Error::WrongPassword
        );
        assert!(matches!(
            unlock_session(&path, pw("correct horse battery staple"), 20_001).unwrap_err(),
            Error::LockedOut(_)
        ));
        let id = unlock_session(&path, pw("correct horse battery staple"), 90_000).unwrap();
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
        let restored = unlock_session(&dest, pw("correct horse battery staple"), 90_000).unwrap();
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
        let again =
            unlock_session(&restored_path, pw("correct horse battery staple"), 90_000).unwrap();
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
        assert!(confirm_master_password(id, pw("correct horse battery staple"), 2_000).is_ok());
        assert_eq!(
            confirm_master_password(id, pw("not-the-master-password"), 2_001).unwrap_err(),
            Error::WrongPassword
        );
        assert!(vault_id(id).is_ok());
        lock_session(id);
        assert_eq!(
            confirm_master_password(id, pw("correct horse battery staple"), 3_000).unwrap_err(),
            Error::SessionExpired
        );
    }
}
