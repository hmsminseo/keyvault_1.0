//! Shared sync engine. There is no network code here.
//!
//! Every future transport (a local folder, Google Drive, iCloud, Wi-Fi)
//! implements [`SyncTarget`]: list, read, write, and verify sealed bytes,
//! plus a revision. v18 builds only the folder target. The others stay
//! named and unbuilt. Auto sync is one policy for all of them.
//!
//! Merging happens after the local vault key opens both copies. See
//! `merge_sealed_vaults`. A locked vault can write the already sealed file
//! out, and can remember that a merge is due. It cannot merge.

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
    let mut opened = OpenedVault {
        header: local_open.header,
        body: merged,
        key: local_open.key,
        payload_nonce: local_open.payload_nonce,
        payload_ct: Vec::new(),
        reuse_payload: false,
        migrated_from_legacy: false,
    };
    format::seal(&mut opened)
}

/// Pull, merge, and push sealed bytes. A transport fills a [`VaultSync`]
/// first. This function does not open a socket.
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

/// Wait after an edit before auto sync runs. Inside the 3–5 second band.
pub(crate) const EDIT_DEBOUNCE_MS: u64 = 4_000;

/// Encrypted copies kept beside the live vault file. Suggestion, not a cap
/// the format enforces.
pub(crate) const BACKUP_COPIES: u32 = 5;

const MAX_MANIFEST: usize = 4_096;
const MAX_DEVICES: usize = 32;
const MAX_ID_LEN: usize = 64;
const MANIFEST_MAGIC: &[u8] = b"KVSM";

/// When auto sync looks at a target.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum SyncMoment {
    Unlock,
    Resume,
    Edit,
    Lock,
}

/// Per-target switch. [`Follow`] uses the global Auto sync switch.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum TargetMode {
    Follow,
    On,
    Off,
}

/// What the engine may do. Merge needs the vault key.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum SyncStep {
    Merge,
    WriteOut,
    Remember,
    Skip,
}

pub(crate) fn auto_sync_step(
    global_on: bool,
    mode: TargetMode,
    moment: SyncMoment,
    unlocked: bool,
) -> SyncStep {
    let enabled = match mode {
        TargetMode::Off => false,
        TargetMode::On => true,
        TargetMode::Follow => global_on,
    };
    if !enabled {
        return SyncStep::Skip;
    }
    if moment == SyncMoment::Lock {
        return SyncStep::WriteOut;
    }
    if unlocked {
        SyncStep::Merge
    } else {
        SyncStep::Remember
    }
}

/// Delay before the next attempt. The vault stays usable while this waits.
pub(crate) fn retry_delay_ms(failures: u32) -> u64 {
    let shift = failures.min(6);
    1_000_u64.saturating_mul(1_u64 << shift).min(60_000)
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct RemoteObject {
    pub(crate) name: String,
    pub(crate) revision: u64,
    pub(crate) len: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) enum WriteOutcome {
    Stored { revision: u64 },
    Stale { current: u64 },
}

/// One place a sealed vault can live. Folder, Drive, iCloud, and Wi-Fi
/// will each implement this. None of them are opened here.
pub(crate) trait SyncTarget {
    fn list(&mut self) -> Result<Vec<RemoteObject>, Error>;
    fn read(&mut self, name: &str) -> Result<Vec<u8>, Error>;
    fn write(
        &mut self,
        name: &str,
        bytes: &[u8],
        expected: Option<u64>,
    ) -> Result<WriteOutcome, Error>;
    fn verify(&self, bytes: &[u8]) -> Result<(), Error>;
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct DeviceClock {
    pub(crate) id: String,
    pub(crate) counter: u64,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct SyncManifest {
    pub(crate) vault_id: String,
    pub(crate) generation: u64,
    pub(crate) clocks: Vec<DeviceClock>,
    pub(crate) content_hash: [u8; 32],
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum ClockOrder {
    Equal,
    /// `remote` has been seen by `local`. The folder copy is older.
    Ancestor,
    /// `remote` is strictly ahead of `local`.
    Descendant,
    Concurrent,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum RemoteCopy {
    SameOrNewer,
    Concurrent,
    Rollback,
    DifferentVault,
}

pub(crate) fn compare_clocks(local: &[DeviceClock], remote: &[DeviceClock]) -> ClockOrder {
    let local_map = clock_map(local);
    let remote_map = clock_map(remote);
    let mut local_ahead = false;
    let mut remote_ahead = false;
    let mut ids: Vec<&str> = local_map.keys().copied().collect();
    for id in remote_map.keys().copied() {
        if !ids.contains(&id) {
            ids.push(id);
        }
    }
    for id in ids {
        let left = local_map.get(id).copied().unwrap_or(0);
        let right = remote_map.get(id).copied().unwrap_or(0);
        if left > right {
            local_ahead = true;
        } else if right > left {
            remote_ahead = true;
        }
    }
    match (local_ahead, remote_ahead) {
        (false, false) => ClockOrder::Equal,
        (true, false) => ClockOrder::Ancestor,
        (false, true) => ClockOrder::Descendant,
        (true, true) => ClockOrder::Concurrent,
    }
}

pub(crate) fn classify_copy(
    local_vault: &str,
    local: &[DeviceClock],
    remote: &SyncManifest,
) -> RemoteCopy {
    if remote.vault_id != local_vault {
        return RemoteCopy::DifferentVault;
    }
    match compare_clocks(local, &remote.clocks) {
        ClockOrder::Equal | ClockOrder::Descendant => RemoteCopy::SameOrNewer,
        ClockOrder::Concurrent => RemoteCopy::Concurrent,
        ClockOrder::Ancestor => RemoteCopy::Rollback,
    }
}

pub(crate) fn encode_manifest(manifest: &SyncManifest) -> Result<Vec<u8>, Error> {
    if !id_ok(&manifest.vault_id) || manifest.clocks.len() > MAX_DEVICES {
        return Err(Error::InvalidInput);
    }
    let mut clocks = manifest.clocks.clone();
    clocks.sort_by(|a, b| a.id.cmp(&b.id));
    for pair in clocks.windows(2) {
        if pair[0].id == pair[1].id || !id_ok(&pair[0].id) {
            return Err(Error::InvalidInput);
        }
    }
    if let Some(last) = clocks.last() {
        if !id_ok(&last.id) {
            return Err(Error::InvalidInput);
        }
    }
    let mut out = Vec::with_capacity(64);
    out.extend_from_slice(MANIFEST_MAGIC);
    out.extend_from_slice(&1u16.to_le_bytes());
    push_id(&mut out, &manifest.vault_id)?;
    out.extend_from_slice(&manifest.generation.to_le_bytes());
    out.extend_from_slice(&(clocks.len() as u16).to_le_bytes());
    for clock in &clocks {
        push_id(&mut out, &clock.id)?;
        out.extend_from_slice(&clock.counter.to_le_bytes());
    }
    out.extend_from_slice(&manifest.content_hash);
    if out.len() > MAX_MANIFEST {
        return Err(Error::TooLarge);
    }
    Ok(out)
}

pub(crate) fn parse_manifest(bytes: &[u8]) -> Result<SyncManifest, Error> {
    if bytes.len() > MAX_MANIFEST {
        return Err(Error::TooLarge);
    }
    if bytes.len() < 4 + 2 + 1 + 8 + 2 + 32 {
        return Err(Error::Damaged);
    }
    if &bytes[..4] != MANIFEST_MAGIC {
        return Err(Error::Damaged);
    }
    let mut cur = Cursor { bytes, at: 4 };
    let version = cur.u16()?;
    if version != 1 {
        return Err(Error::UnsupportedVersion);
    }
    let vault_id = cur.id()?;
    let generation = cur.u64()?;
    let count = cur.u16()? as usize;
    if count > MAX_DEVICES {
        return Err(Error::TooLarge);
    }
    let mut clocks = Vec::with_capacity(count);
    for _ in 0..count {
        let id = cur.id()?;
        if clocks.iter().any(|clock: &DeviceClock| clock.id == id) {
            return Err(Error::InvalidInput);
        }
        clocks.push(DeviceClock {
            id,
            counter: cur.u64()?,
        });
    }
    let hash = cur.take(32)?;
    if cur.at != bytes.len() {
        return Err(Error::Damaged);
    }
    let mut content_hash = [0u8; 32];
    content_hash.copy_from_slice(hash);
    Ok(SyncManifest {
        vault_id,
        generation,
        clocks,
        content_hash,
    })
}

fn clock_map(clocks: &[DeviceClock]) -> std::collections::BTreeMap<&str, u64> {
    clocks
        .iter()
        .map(|clock| (clock.id.as_str(), clock.counter))
        .collect()
}

fn id_ok(id: &str) -> bool {
    let len = id.len();
    (1..=MAX_ID_LEN).contains(&len) && id.is_ascii() && !id.chars().any(|c| c.is_ascii_control())
}

fn push_id(out: &mut Vec<u8>, id: &str) -> Result<(), Error> {
    if !id_ok(id) {
        return Err(Error::InvalidInput);
    }
    out.push(id.len() as u8);
    out.extend_from_slice(id.as_bytes());
    Ok(())
}

struct Cursor<'a> {
    bytes: &'a [u8],
    at: usize,
}

impl<'a> Cursor<'a> {
    fn take(&mut self, n: usize) -> Result<&'a [u8], Error> {
        let end = self.at.checked_add(n).ok_or(Error::Damaged)?;
        if end > self.bytes.len() {
            return Err(Error::Damaged);
        }
        let slice = &self.bytes[self.at..end];
        self.at = end;
        Ok(slice)
    }

    fn u16(&mut self) -> Result<u16, Error> {
        let bytes = self.take(2)?;
        Ok(u16::from_le_bytes([bytes[0], bytes[1]]))
    }

    fn u64(&mut self) -> Result<u64, Error> {
        let bytes = self.take(8)?;
        let mut wide = [0u8; 8];
        wide.copy_from_slice(bytes);
        Ok(u64::from_le_bytes(wide))
    }

    fn id(&mut self) -> Result<String, Error> {
        let len = self.take(1)?[0] as usize;
        if !(1..=MAX_ID_LEN).contains(&len) {
            return Err(Error::Damaged);
        }
        let bytes = self.take(len)?;
        let text = std::str::from_utf8(bytes).map_err(|_| Error::Damaged)?;
        if !id_ok(text) {
            return Err(Error::Damaged);
        }
        Ok(text.to_string())
    }
}

/// In-memory folder. Revisions are a stand-in for an etag.
pub(crate) struct MemoryFolder {
    objects: std::collections::BTreeMap<String, (u64, Vec<u8>)>,
    next: u64,
}

impl MemoryFolder {
    pub(crate) fn new() -> Self {
        Self {
            objects: std::collections::BTreeMap::new(),
            next: 0,
        }
    }
}

impl SyncTarget for MemoryFolder {
    fn list(&mut self) -> Result<Vec<RemoteObject>, Error> {
        Ok(self
            .objects
            .iter()
            .map(|(name, (revision, bytes))| RemoteObject {
                name: name.clone(),
                revision: *revision,
                len: bytes.len() as u64,
            })
            .collect())
    }

    fn read(&mut self, name: &str) -> Result<Vec<u8>, Error> {
        self.objects
            .get(name)
            .map(|(_, bytes)| bytes.clone())
            .ok_or(Error::NotFound)
    }

    fn write(
        &mut self,
        name: &str,
        bytes: &[u8],
        expected: Option<u64>,
    ) -> Result<WriteOutcome, Error> {
        if name.is_empty() || name.len() > 64 {
            return Err(Error::InvalidInput);
        }
        let current = self.objects.get(name).map(|(revision, _)| *revision);
        if let Some(expected) = expected {
            let actual = current.unwrap_or(0);
            if actual != expected {
                return Ok(WriteOutcome::Stale { current: actual });
            }
        }
        self.next = self.next.saturating_add(1);
        let revision = self.next;
        self.objects
            .insert(name.to_string(), (revision, bytes.to_vec()));
        Ok(WriteOutcome::Stored { revision })
    }

    fn verify(&self, bytes: &[u8]) -> Result<(), Error> {
        if bytes.len() > crate::core::format::MAX_FILE {
            return Err(Error::TooLarge);
        }
        crate::core::format::validate_sealed(bytes)
    }
}

#[cfg(test)]
mod tests {
    use secrecy::SecretString;

    use super::*;
    use crate::core::crypto::KdfParams;
    use crate::core::format::{self, change_password};
    use crate::core::store::MemoryVaultStore;
    use crate::core::vault::login_draft;

    fn pw(text: &str) -> SecretString {
        SecretString::from(text.to_string())
    }

    fn opened_with(title: &str) -> format::OpenedVault {
        let kdf = KdfParams::fast_for_tests().unwrap();
        let mut opened =
            format::create_vault(&pw("correct horse battery staple"), kdf, 10).unwrap();
        opened
            .body
            .upsert(login_draft(title, "ada", "pw", "", "", None), 20)
            .unwrap();
        opened
    }

    #[test]
    fn sync_merges_both_sides_and_a_password_change_does_not_fork_the_key() {
        let mut local_open = opened_with("Local");
        let local_id = local_open.body.items[0].id.clone();
        let mut remote_open =
            format::unlock_with_key(&format::seal(&mut local_open).unwrap(), &local_open.key)
                .unwrap();
        remote_open
            .body
            .upsert(login_draft("Remote", "ada", "other", "", "", None), 30)
            .unwrap();
        change_password(&mut remote_open, &pw("another-master-password")).unwrap();
        assert_eq!(local_open.key.as_bytes(), remote_open.key.as_bytes());

        let mut store = MemoryVaultStore {
            bytes: Some(format::seal(&mut local_open).unwrap()),
        };
        let mut remote = MemorySync {
            bytes: Some(format::seal(&mut remote_open).unwrap()),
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

    #[test]
    fn auto_sync_merges_only_while_unlocked_and_writes_out_on_lock() {
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Unlock, true),
            SyncStep::Merge
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Resume, true),
            SyncStep::Merge
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Edit, true),
            SyncStep::Merge
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Lock, true),
            SyncStep::WriteOut
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Lock, false),
            SyncStep::WriteOut
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Follow, SyncMoment::Resume, false),
            SyncStep::Remember
        );
        assert_eq!(
            auto_sync_step(false, TargetMode::Follow, SyncMoment::Unlock, true),
            SyncStep::Skip
        );
        assert_eq!(
            auto_sync_step(true, TargetMode::Off, SyncMoment::Unlock, true),
            SyncStep::Skip
        );
        assert_eq!(
            auto_sync_step(false, TargetMode::On, SyncMoment::Edit, true),
            SyncStep::Merge
        );
        assert_eq!(EDIT_DEBOUNCE_MS, 4_000);
        assert_eq!(retry_delay_ms(0), 1_000);
        assert_eq!(retry_delay_ms(2), 4_000);
        assert_eq!(retry_delay_ms(20), 60_000);
    }

    fn sample_manifest() -> SyncManifest {
        SyncManifest {
            vault_id: "vault-1".to_string(),
            generation: 4,
            clocks: vec![
                DeviceClock {
                    id: "phone".to_string(),
                    counter: 3,
                },
                DeviceClock {
                    id: "tablet".to_string(),
                    counter: 1,
                },
            ],
            content_hash: [7u8; 32],
        }
    }

    #[test]
    fn manifest_round_trip_and_garbage_are_safe() {
        let encoded = encode_manifest(&sample_manifest()).unwrap();
        assert_eq!(parse_manifest(&encoded).unwrap(), sample_manifest());
        assert!(parse_manifest(&[]).is_err());
        assert!(parse_manifest(b"NOPE").is_err());
        assert!(parse_manifest(&vec![0u8; 5_000]).is_err());
        let mut bad = encoded.clone();
        bad.push(1);
        assert!(parse_manifest(&bad).is_err());
    }

    #[test]
    fn an_older_folder_copy_is_a_rollback_and_another_vault_is_not_merged() {
        let local = sample_manifest().clocks;
        let remote = sample_manifest();
        assert_eq!(
            classify_copy("vault-1", &local, &remote),
            RemoteCopy::SameOrNewer
        );
        let mut behind = remote.clone();
        behind.clocks[0].counter = 1;
        behind.clocks[1].counter = 0;
        assert_eq!(
            classify_copy("vault-1", &local, &behind),
            RemoteCopy::Rollback
        );
        let mut other = remote.clone();
        other.vault_id = "other-vault".to_string();
        assert_eq!(
            classify_copy("vault-1", &local, &other),
            RemoteCopy::DifferentVault
        );
        let mut split = remote.clone();
        split.clocks[0].counter = 9;
        split.clocks[1].counter = 0;
        assert_eq!(
            classify_copy("vault-1", &local, &split),
            RemoteCopy::Concurrent
        );
    }

    #[test]
    fn a_stale_revision_does_not_overwrite_the_folder() {
        let mut bank = opened_with("Bank");
        let vault = format::seal(&mut bank).unwrap();
        let mut folder = MemoryFolder::new();
        let WriteOutcome::Stored { revision } =
            folder.write("vault.keyvault", &vault, Some(0)).unwrap()
        else {
            panic!("first write");
        };
        folder.verify(&vault).unwrap();
        assert!(matches!(
            folder
                .write("vault.keyvault", &vault, Some(revision + 9))
                .unwrap(),
            WriteOutcome::Stale { current } if current == revision
        ));
        assert_eq!(folder.read("vault.keyvault").unwrap(), vault);
    }
}
