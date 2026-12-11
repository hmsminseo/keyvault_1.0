//! Sync boundary for Phase 2. There is no network code here.
//!
//! Phase 2 will add two transports that both implement [`VaultSync`]:
//!
//! * the user's own Google Drive, uploading and downloading the sealed file
//! * local sync on the same Wi-Fi, with mDNS discovery, a one-time short
//!   pairing code, and an authenticated encrypted channel
//!
//! Either transport may only move bytes that are already sealed. Merging
//! happens after the local vault key opens both copies. See `merge_sealed_vaults`.
//!
//! Nothing in Phase 1 calls this module from the app. The functions stay so
//! the storage boundary is real, and the tests exercise them.

#![allow(dead_code)]

use super::crypto::VaultKey;
use super::error::Error;
use super::format::{self, OpenedVault};
use super::store::VaultStore;
use super::vault::merge_bodies;

pub(crate) trait VaultSync {
    fn backend_id(&self) -> &'static str;
    fn pull_sealed(&mut self) -> Result<Option<Vec<u8>>, Error>;
    fn push_sealed(&mut self, sealed: &[u8]) -> Result<(), Error>;
}

/// In-memory stand-in used by tests. Not a network.
pub(crate) struct MemorySync {
    pub(crate) bytes: Option<Vec<u8>>,
}

impl VaultSync for MemorySync {
    fn backend_id(&self) -> &'static str {
        "memory"
    }

    fn pull_sealed(&mut self) -> Result<Option<Vec<u8>>, Error> {
        Ok(self.bytes.clone())
    }

    fn push_sealed(&mut self, sealed: &[u8]) -> Result<(), Error> {
        self.bytes = Some(sealed.to_vec());
        Ok(())
    }
}

pub(crate) fn merge_sealed_vaults(
    local: &[u8],
    remote: &[u8],
    key: &VaultKey,
) -> Result<Vec<u8>, Error> {
    let local_open = format::unlock_with_key(local, key)?;
    let remote_open = format::unlock_with_key(remote, key)?;
    let merged = merge_bodies(&local_open.body, &remote_open.body)?;
    let opened = OpenedVault {
        header: local_open.header,
        body: merged,
        key: local_open.key,
    };
    format::seal(&opened)
}

/// Pull, merge, and push sealed bytes. Phase 2 calls this after a transport
/// has filled a [`VaultSync`]. This function does not open a socket.
pub(crate) fn sync_once(
    local: &mut dyn VaultStore,
    remote: &mut dyn VaultSync,
    key: &VaultKey,
) -> Result<(), Error> {
    if remote.backend_id().is_empty() {
        return Err(Error::InvalidInput);
    }
    let Some(local_bytes) = local.read_sealed()? else {
        return Err(Error::NotFound);
    };
    match remote.pull_sealed()? {
        None => remote.push_sealed(&local_bytes),
        Some(remote_bytes) => {
            let merged = merge_sealed_vaults(&local_bytes, &remote_bytes, key)?;
            local.write_sealed(&merged)?;
            remote.push_sealed(&merged)
        }
    }
}

#[cfg(test)]
mod tests {
    use secrecy::SecretString;

    use super::*;
    use crate::core::crypto::KdfParams;
    use crate::core::format::{self, change_password};
    use crate::core::store::MemoryVaultStore;
    use crate::core::vault::LoginDraft;

    fn pw(text: &str) -> SecretString {
        SecretString::from(text.to_string())
    }

    fn opened_with(title: &str) -> format::OpenedVault {
        let kdf = KdfParams::fast_for_tests().unwrap();
        let mut opened =
            format::create_vault(&pw("correct horse battery staple"), kdf, 10).unwrap();
        opened
            .body
            .upsert(
                LoginDraft {
                    id: None,
                    title: title.to_string(),
                    username: "ada".to_string(),
                    password: "pw".to_string(),
                    url: String::new(),
                    notes: String::new(),
                    totp: None,
                },
                20,
            )
            .unwrap();
        opened
    }

    #[test]
    fn sync_merges_both_sides_and_a_password_change_does_not_fork_the_key() {
        let local_open = opened_with("Local");
        let local_id = local_open.body.items[0].id.clone();
        let mut remote_open =
            format::unlock_with_key(&format::seal(&local_open).unwrap(), &local_open.key).unwrap();
        remote_open
            .body
            .upsert(
                LoginDraft {
                    id: None,
                    title: "Remote".to_string(),
                    username: "ada".to_string(),
                    password: "other".to_string(),
                    url: String::new(),
                    notes: String::new(),
                    totp: None,
                },
                30,
            )
            .unwrap();
        change_password(&mut remote_open, &pw("another-master-password")).unwrap();
        assert_eq!(local_open.key.as_bytes(), remote_open.key.as_bytes());

        let mut store = MemoryVaultStore {
            bytes: Some(format::seal(&local_open).unwrap()),
        };
        let mut remote = MemorySync {
            bytes: Some(format::seal(&remote_open).unwrap()),
        };
        sync_once(&mut store, &mut remote, &local_open.key).unwrap();
        let merged = format::unlock_with_password(
            store.bytes.as_ref().unwrap(),
            &pw("correct horse battery staple"),
        )
        .unwrap();
        let titles: Vec<_> = merged
            .body
            .list("")
            .into_iter()
            .map(|row| row.title)
            .collect();
        assert!(titles.contains(&"Local".to_string()));
        assert!(titles.contains(&"Remote".to_string()));
        assert!(merged.body.items.iter().any(|item| item.id == local_id));
        let remote_again =
            format::unlock_with_key(remote.bytes.as_ref().unwrap(), &local_open.key).unwrap();
        assert_eq!(remote_again.body.list("").len(), 2);
    }
}
