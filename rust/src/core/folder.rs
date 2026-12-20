//! Local folder sync layout.
//!
//! The user picks a folder. Keyvault stores the sealed vault, the sealed
//! manifest, and five sealed backups in a `Keyvault` child of that folder.
//! If the picked folder is already named `Keyvault`, files stay there and
//! a second `Keyvault` is not created. Restore looks in the child first,
//! then in the picked folder itself, so either choice finds the vault.

use std::fs;
use std::path::{Path, PathBuf};

use super::error::Error;

pub(crate) const SYNC_DIR_NAME: &str = "Keyvault";
pub(crate) const VAULT_FILE: &str = "vault.keyvault";
pub(crate) const MANIFEST_FILE: &str = "sync.manifest";
pub(crate) const BACKUP_COPIES: u32 = 5;
pub(crate) const ATTACHMENTS_DIR: &str = "attachments";

pub(crate) fn is_keyvault_name(name: &str) -> bool {
    name.trim().eq_ignore_ascii_case(SYNC_DIR_NAME)
}

/// True when the picked folder still needs a `Keyvault` child.
pub(crate) fn needs_child_folder(picked_name: &str) -> bool {
    !is_keyvault_name(picked_name)
}

/// Display path shown on the connected card, using ` / ` between parts.
pub(crate) fn display_sync_path(picked_display: &str) -> String {
    let trimmed = picked_display.trim().trim_end_matches(['/', '\\']);
    if trimmed.is_empty() {
        return SYNC_DIR_NAME.to_string();
    }
    let last = trimmed.rsplit(['/', '\\']).next().unwrap_or(trimmed).trim();
    if is_keyvault_name(last) {
        trimmed.to_string()
    } else {
        format!("{trimmed} / {SYNC_DIR_NAME}")
    }
}

pub(crate) fn backup_name(index: u32) -> String {
    format!("{VAULT_FILE}.bak.{index}")
}

/// Create or reuse the sync directory under [picked].
pub(crate) fn ensure_sync_folder(picked: &Path) -> Result<PathBuf, Error> {
    if !picked.is_dir() {
        return Err(Error::NotFound);
    }
    let name = picked
        .file_name()
        .and_then(|value| value.to_str())
        .unwrap_or("");
    if is_keyvault_name(name) {
        return Ok(picked.to_path_buf());
    }
    let child = picked.join(SYNC_DIR_NAME);
    if child.is_dir() {
        return Ok(child);
    }
    if child.exists() {
        return Err(Error::InvalidInput);
    }
    fs::create_dir(&child).map_err(|_| Error::Io)?;
    Ok(child)
}

/// Find `vault.keyvault` for restore. Prefer `<picked>/Keyvault/`, then
/// `<picked>/` itself.
pub(crate) fn find_restore_vault(picked: &Path) -> Result<PathBuf, Error> {
    let nested = picked.join(SYNC_DIR_NAME).join(VAULT_FILE);
    if nested.is_file() {
        return Ok(nested);
    }
    let direct = picked.join(VAULT_FILE);
    if direct.is_file() {
        return Ok(direct);
    }
    Err(Error::NotFound)
}

/// Write the sealed vault into [sync_dir], rotating up to five backups.
pub(crate) fn write_vault_with_backups(sync_dir: &Path, bytes: &[u8]) -> Result<(), Error> {
    if !sync_dir.is_dir() {
        return Err(Error::NotFound);
    }
    let live = sync_dir.join(VAULT_FILE);
    if live.is_file() {
        for index in (1..BACKUP_COPIES).rev() {
            let from = sync_dir.join(backup_name(index));
            let to = sync_dir.join(backup_name(index + 1));
            if from.is_file() {
                let _ = fs::rename(&from, &to);
            }
        }
        let first = sync_dir.join(backup_name(1));
        fs::copy(&live, &first).map_err(|_| Error::Io)?;
    }
    fs::write(&live, bytes).map_err(|_| Error::Io)?;
    Ok(())
}

pub(crate) fn write_manifest(sync_dir: &Path, bytes: &[u8]) -> Result<(), Error> {
    fs::write(sync_dir.join(MANIFEST_FILE), bytes).map_err(|_| Error::Io)
}

pub(crate) fn attachments_dir(sync_dir: &Path) -> PathBuf {
    sync_dir.join(ATTACHMENTS_DIR)
}

pub(crate) fn ensure_attachments_dir(sync_dir: &Path) -> Result<PathBuf, Error> {
    let dir = attachments_dir(sync_dir);
    fs::create_dir_all(&dir).map_err(|_| Error::Io)?;
    Ok(dir)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp_dir(label: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("keyvault-folder-{label}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn creates_a_keyvault_child_and_reuses_it() {
        let root = temp_dir("create");
        let picked = root.join("Documents");
        fs::create_dir(&picked).unwrap();
        let first = ensure_sync_folder(&picked).unwrap();
        assert_eq!(first, picked.join("Keyvault"));
        assert!(first.is_dir());
        let second = ensure_sync_folder(&picked).unwrap();
        assert_eq!(second, first);
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn does_not_nest_keyvault_inside_keyvault() {
        let root = temp_dir("nest");
        let picked = root.join("Keyvault");
        fs::create_dir(&picked).unwrap();
        let sync = ensure_sync_folder(&picked).unwrap();
        assert_eq!(sync, picked);
        assert!(!picked.join("Keyvault").exists());
        assert!(!needs_child_folder("Keyvault"));
        assert!(!needs_child_folder("keyvault"));
        assert!(needs_child_folder("Documents"));
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn display_path_adds_keyvault_once() {
        assert_eq!(display_sync_path("Documents"), "Documents / Keyvault");
        assert_eq!(
            display_sync_path("Documents / Keyvault"),
            "Documents / Keyvault"
        );
        assert_eq!(display_sync_path("Keyvault"), "Keyvault");
        assert_eq!(display_sync_path("문서"), "문서 / Keyvault");
    }

    #[test]
    fn restore_finds_the_child_or_the_picked_folder() {
        let root = temp_dir("restore");
        let parent = root.join("Documents");
        fs::create_dir(&parent).unwrap();
        let child = ensure_sync_folder(&parent).unwrap();
        fs::write(child.join(VAULT_FILE), b"nested").unwrap();
        assert_eq!(find_restore_vault(&parent).unwrap(), child.join(VAULT_FILE));
        assert_eq!(find_restore_vault(&child).unwrap(), child.join(VAULT_FILE));

        let legacy = root.join("Legacy");
        fs::create_dir(&legacy).unwrap();
        fs::write(legacy.join(VAULT_FILE), b"root").unwrap();
        assert_eq!(
            find_restore_vault(&legacy).unwrap(),
            legacy.join(VAULT_FILE)
        );
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn writes_the_vault_manifest_and_five_backups_in_the_sync_folder() {
        let root = temp_dir("write");
        let picked = root.join("Phone");
        fs::create_dir(&picked).unwrap();
        let sync = ensure_sync_folder(&picked).unwrap();
        write_manifest(&sync, b"manifest").unwrap();
        for step in 0..7 {
            write_vault_with_backups(&sync, format!("vault-{step}").as_bytes()).unwrap();
        }
        assert_eq!(fs::read(sync.join(VAULT_FILE)).unwrap(), b"vault-6");
        assert_eq!(fs::read(sync.join(MANIFEST_FILE)).unwrap(), b"manifest");
        assert!(sync.join(backup_name(1)).is_file());
        assert!(sync.join(backup_name(5)).is_file());
        assert!(!sync.join(backup_name(6)).exists());
        assert!(!picked.join(VAULT_FILE).exists());
        let _ = fs::remove_dir_all(&root);
    }
}
