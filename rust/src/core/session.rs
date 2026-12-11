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
use super::store::{write_private_atomic, FileVaultStore, VaultStore};
use super::vault::{self, ItemDetail, ItemSummary, LoginDraft};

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

pub(crate) fn list_logins(id: u64, query: &str) -> Result<Vec<ItemSummary>, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    Ok(session.opened.body.list(query))
}

pub(crate) fn get_login(id: u64, login_id: &str) -> Result<ItemDetail, Error> {
    let map = sessions();
    let session = map.get(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.get(login_id)
}

pub(crate) fn save_login(id: u64, draft: LoginDraft, now_ms: i64) -> Result<String, Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    let login_id = session.opened.body.upsert(draft, now_ms)?;
    persist(session)?;
    Ok(login_id)
}

pub(crate) fn delete_login(id: u64, login_id: &str, now_ms: i64) -> Result<(), Error> {
    let mut map = sessions();
    let session = map.get_mut(&id).ok_or(Error::SessionExpired)?;
    session.opened.body.delete(login_id, now_ms)?;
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

pub(crate) fn import_vault(src: &Path, dest: &Path) -> Result<(), Error> {
    let bytes = fs::read(src).map_err(|_| Error::Io)?;
    format::validate_sealed(&bytes)?;
    drop_sessions_at(dest);
    write_private_atomic(dest, &bytes)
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
}
