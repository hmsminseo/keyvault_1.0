//! Where sealed bytes live. Phase 1 writes a file on the device.
//! A future store can put the same bytes in the user's Google Drive.
//! The vault model does not know which one it is talking to.

use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};

use super::error::Error;

pub(crate) trait VaultStore {
    fn read_sealed(&self) -> Result<Option<Vec<u8>>, Error>;
    fn write_sealed(&mut self, bytes: &[u8]) -> Result<(), Error>;
}

pub(crate) struct FileVaultStore {
    path: PathBuf,
}

impl FileVaultStore {
    pub(crate) fn new(path: impl Into<PathBuf>) -> Self {
        Self { path: path.into() }
    }
}

impl VaultStore for FileVaultStore {
    fn read_sealed(&self) -> Result<Option<Vec<u8>>, Error> {
        if !self.path.exists() {
            return Ok(None);
        }
        fs::read(&self.path).map(Some).map_err(|_| Error::Io)
    }

    fn write_sealed(&mut self, bytes: &[u8]) -> Result<(), Error> {
        write_private_atomic(&self.path, bytes)
    }
}

#[cfg(test)]
pub(crate) struct MemoryVaultStore {
    pub(crate) bytes: Option<Vec<u8>>,
}

#[cfg(test)]
impl VaultStore for MemoryVaultStore {
    fn read_sealed(&self) -> Result<Option<Vec<u8>>, Error> {
        Ok(self.bytes.clone())
    }

    fn write_sealed(&mut self, bytes: &[u8]) -> Result<(), Error> {
        self.bytes = Some(bytes.to_vec());
        Ok(())
    }
}

pub(crate) fn write_private_atomic(path: &Path, bytes: &[u8]) -> Result<(), Error> {
    if let Some(parent) = path.parent() {
        if !parent.as_os_str().is_empty() {
            fs::create_dir_all(parent).map_err(|_| Error::Io)?;
        }
    }
    let tmp = temporary_path(path);
    {
        let mut options = OpenOptions::new();
        options.write(true).create(true).truncate(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            options.mode(0o600);
        }
        let mut file = options.open(&tmp).map_err(|_| Error::Io)?;
        file.write_all(bytes).map_err(|_| Error::Io)?;
        file.sync_all().map_err(|_| Error::Io)?;
    }
    fs::rename(&tmp, path).map_err(|_| Error::Io)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
    }
    // The file data is already synced. Syncing the directory makes the
    // rename itself durable across a crash.
    sync_parent_directory(path)?;
    Ok(())
}

fn sync_parent_directory(path: &Path) -> Result<(), Error> {
    let Some(parent) = path.parent() else {
        return Ok(());
    };
    if parent.as_os_str().is_empty() {
        return Ok(());
    }
    #[cfg(unix)]
    {
        let dir = File::open(parent).map_err(|_| Error::Io)?;
        dir.sync_all().map_err(|_| Error::Io)?;
    }
    Ok(())
}

fn temporary_path(path: &Path) -> PathBuf {
    let mut name = path
        .file_name()
        .unwrap_or_else(|| std::ffi::OsStr::new("vault"))
        .to_os_string();
    name.push(".tmp");
    path.with_file_name(name)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::testutil::Scratch;

    #[test]
    fn file_store_round_trip_is_private() {
        let scratch = Scratch::new();
        let mut store = FileVaultStore::new(scratch.vault());
        assert!(store.read_sealed().unwrap().is_none());
        store.write_sealed(b"sealed-bytes").unwrap();
        assert_eq!(store.read_sealed().unwrap().unwrap(), b"sealed-bytes");
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let mode = fs::metadata(scratch.vault()).unwrap().permissions().mode();
            assert_eq!(mode & 0o077, 0);
        }
    }

    #[test]
    fn atomic_replace_keeps_the_new_bytes_after_directory_sync() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        write_private_atomic(&path, b"first-sealed").unwrap();
        write_private_atomic(&path, b"second-sealed").unwrap();
        assert_eq!(fs::read(&path).unwrap(), b"second-sealed");
        assert!(!temporary_path(&path).exists());
    }
}
