//! Encrypted attachment blobs stored beside the vault file.
//!
//! Each file is sealed with its own random 256-bit key. That key is wrapped
//! with the vault key and kept on the item. Editing a password therefore
//! rewrites the small vault file and leaves the `.kvatt` blobs untouched.
//! Caps: 10 MiB per file, 100 MiB for the whole vault.

use std::fs;
use std::path::{Path, PathBuf};

use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use uuid::Uuid;
use zeroize::Zeroize;

use super::crypto::{self, aead_open, aead_seal, VaultKey, KEY_LEN, NONCE_LEN};
use super::error::Error;
use super::store::write_private_atomic;

pub(crate) const MAX_FILE_BYTES: u64 = 10 * 1024 * 1024;
pub(crate) const MAX_VAULT_BYTES: u64 = 100 * 1024 * 1024;
pub(crate) const DIR_NAME: &str = "attachments";
pub(crate) const FILE_EXT: &str = "kvatt";
const MAGIC: &[u8; 4] = b"KVAT";
const VERSION: u8 = 1;

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct AttachmentRecord {
    pub(crate) id: String,
    pub(crate) filename: String,
    pub(crate) mime_type: String,
    pub(crate) size_bytes: u64,
    pub(crate) sha256: String,
    pub(crate) created_at: i64,
    /// Base64 nonce || wrapped key. Never sent to the UI.
    pub(crate) wrapped_key: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct AttachmentView {
    pub(crate) id: String,
    pub(crate) filename: String,
    pub(crate) mime_type: String,
    pub(crate) size_bytes: u64,
    pub(crate) sha256: String,
    pub(crate) created_at: i64,
}

impl AttachmentRecord {
    pub(crate) fn view(&self) -> AttachmentView {
        AttachmentView {
            id: self.id.clone(),
            filename: self.filename.clone(),
            mime_type: self.mime_type.clone(),
            size_bytes: self.size_bytes,
            sha256: self.sha256.clone(),
            created_at: self.created_at,
        }
    }

    pub(crate) fn wipe(&mut self) {
        self.wrapped_key.zeroize();
        self.wrapped_key.clear();
    }
}

pub(crate) fn vault_dir(vault_path: &Path) -> PathBuf {
    let parent = vault_path
        .parent()
        .filter(|parent| !parent.as_os_str().is_empty())
        .unwrap_or_else(|| Path::new("."));
    let name = vault_path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("");
    if name == "vault.keyvault" || name.is_empty() {
        parent.join(DIR_NAME)
    } else {
        let stem = vault_path
            .file_stem()
            .and_then(|stem| stem.to_str())
            .unwrap_or("vault");
        parent.join(format!("{stem}.{DIR_NAME}"))
    }
}

pub(crate) fn blob_path(vault_path: &Path, id: &str) -> PathBuf {
    vault_dir(vault_path).join(format!("{id}.{FILE_EXT}"))
}

pub(crate) fn ensure_dir(vault_path: &Path) -> Result<PathBuf, Error> {
    let dir = vault_dir(vault_path);
    fs::create_dir_all(&dir).map_err(|_| Error::Io)?;
    Ok(dir)
}

pub(crate) fn sha256_hex(bytes: &[u8]) -> String {
    let digest = Sha256::digest(bytes);
    digest.iter().map(|byte| format!("{byte:02x}")).collect()
}

pub(crate) fn mime_of(filename: &str) -> String {
    let lower = filename.to_ascii_lowercase();
    let ext = lower.rsplit('.').next().unwrap_or("");
    match ext {
        "jpg" | "jpeg" => "image/jpeg",
        "png" => "image/png",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "txt" | "md" => "text/plain",
        "pdf" => "application/pdf",
        "json" => "application/json",
        _ => "application/octet-stream",
    }
    .to_string()
}

pub(crate) fn sanitize_filename(raw: &str) -> Result<String, Error> {
    let name = raw
        .rsplit(['/', '\\'])
        .next()
        .unwrap_or(raw)
        .trim()
        .trim_matches('.');
    if name.is_empty() || name.len() > 180 {
        return Err(Error::InvalidInput);
    }
    if name.chars().any(|c| c.is_control()) {
        return Err(Error::InvalidInput);
    }
    Ok(name.to_string())
}

fn wrap_key(
    vault_key: &VaultKey,
    attachment_id: &str,
    key: &[u8; KEY_LEN],
) -> Result<String, Error> {
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let ct = aead_seal(vault_key.as_bytes(), &nonce, key, attachment_id.as_bytes())?;
    let mut packed = nonce.to_vec();
    packed.extend_from_slice(&ct);
    Ok(STANDARD.encode(packed))
}

fn unwrap_key(
    vault_key: &VaultKey,
    attachment_id: &str,
    wrapped: &str,
) -> Result<[u8; KEY_LEN], Error> {
    let packed = STANDARD.decode(wrapped).map_err(|_| Error::Damaged)?;
    if packed.len() < NONCE_LEN + 16 {
        return Err(Error::Damaged);
    }
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&packed[..NONCE_LEN]);
    let plain = aead_open(
        vault_key.as_bytes(),
        &nonce,
        &packed[NONCE_LEN..],
        attachment_id.as_bytes(),
    )?;
    if plain.len() != KEY_LEN {
        return Err(Error::Damaged);
    }
    let mut key = [0u8; KEY_LEN];
    key.copy_from_slice(&plain);
    Ok(key)
}

pub(crate) fn seal_blob(
    vault_path: &Path,
    vault_key: &VaultKey,
    filename: &str,
    bytes: &[u8],
    now_ms: i64,
    used_bytes: u64,
) -> Result<AttachmentRecord, Error> {
    if bytes.len() as u64 > MAX_FILE_BYTES {
        return Err(Error::TooLarge);
    }
    if used_bytes.saturating_add(bytes.len() as u64) > MAX_VAULT_BYTES {
        return Err(Error::TooLarge);
    }
    let filename = sanitize_filename(filename)?;
    let id = Uuid::new_v4().to_string();
    let mut file_key = [0u8; KEY_LEN];
    crypto::fill_random(&mut file_key)?;
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let ciphertext = aead_seal(&file_key, &nonce, bytes, id.as_bytes())?;
    let wrapped = wrap_key(vault_key, &id, &file_key)?;
    file_key.zeroize();
    let mut blob = Vec::with_capacity(5 + NONCE_LEN + ciphertext.len());
    blob.extend_from_slice(MAGIC);
    blob.push(VERSION);
    blob.extend_from_slice(&nonce);
    blob.extend_from_slice(&ciphertext);
    ensure_dir(vault_path)?;
    write_private_atomic(&blob_path(vault_path, &id), &blob)?;
    Ok(AttachmentRecord {
        id,
        mime_type: mime_of(&filename),
        filename,
        size_bytes: bytes.len() as u64,
        sha256: sha256_hex(bytes),
        created_at: now_ms,
        wrapped_key: wrapped,
    })
}

pub(crate) fn open_blob(
    vault_path: &Path,
    vault_key: &VaultKey,
    record: &AttachmentRecord,
) -> Result<Vec<u8>, Error> {
    let blob = fs::read(blob_path(vault_path, &record.id)).map_err(|_| Error::NotFound)?;
    if blob.len() < 5 + NONCE_LEN + 16 || &blob[..4] != MAGIC || blob[4] != VERSION {
        return Err(Error::Damaged);
    }
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&blob[5..5 + NONCE_LEN]);
    let mut file_key = unwrap_key(vault_key, &record.id, &record.wrapped_key)?;
    let plain = aead_open(
        &file_key,
        &nonce,
        &blob[5 + NONCE_LEN..],
        record.id.as_bytes(),
    );
    file_key.zeroize();
    let plain = plain?;
    if sha256_hex(&plain) != record.sha256 || plain.len() as u64 != record.size_bytes {
        return Err(Error::Tampered);
    }
    Ok(plain.to_vec())
}

pub(crate) fn delete_blob(vault_path: &Path, id: &str) -> Result<(), Error> {
    let path = blob_path(vault_path, id);
    if path.exists() {
        fs::remove_file(&path).map_err(|_| Error::Io)?;
    }
    Ok(())
}

pub(crate) fn remove_orphans(vault_path: &Path, live: &[String]) -> Result<(), Error> {
    let dir = vault_dir(vault_path);
    if !dir.is_dir() {
        return Ok(());
    }
    for entry in fs::read_dir(&dir).map_err(|_| Error::Io)? {
        let entry = entry.map_err(|_| Error::Io)?;
        let name = entry.file_name();
        let Some(name) = name.to_str() else {
            continue;
        };
        let Some(id) = name.strip_suffix(&format!(".{FILE_EXT}")) else {
            continue;
        };
        if !live.iter().any(|own| own == id) {
            let _ = fs::remove_file(entry.path());
        }
    }
    Ok(())
}

pub(crate) fn copy_blob(from_vault: &Path, to_vault: &Path, id: &str) -> Result<(), Error> {
    let src = blob_path(from_vault, id);
    if !src.is_file() {
        return Ok(());
    }
    ensure_dir(to_vault)?;
    fs::copy(&src, blob_path(to_vault, id)).map_err(|_| Error::Io)?;
    Ok(())
}

pub(crate) fn list_blob_ids(dir: &Path) -> Result<Vec<String>, Error> {
    if !dir.is_dir() {
        return Ok(Vec::new());
    }
    let mut ids = Vec::new();
    for entry in fs::read_dir(dir).map_err(|_| Error::Io)? {
        let entry = entry.map_err(|_| Error::Io)?;
        let name = entry.file_name();
        let Some(name) = name.to_str() else {
            continue;
        };
        if let Some(id) = name.strip_suffix(&format!(".{FILE_EXT}")) {
            ids.push(id.to_string());
        }
    }
    ids.sort();
    Ok(ids)
}

/// Copy missing blobs from [src_dir] into [dst_dir] and delete extras in dest.
pub(crate) fn sync_dirs(src_dir: &Path, dst_dir: &Path, live: &[String]) -> Result<(), Error> {
    fs::create_dir_all(dst_dir).map_err(|_| Error::Io)?;
    for id in live {
        let src = src_dir.join(format!("{id}.{FILE_EXT}"));
        let dst = dst_dir.join(format!("{id}.{FILE_EXT}"));
        if src.is_file() && !dst.is_file() {
            fs::copy(&src, &dst).map_err(|_| Error::Io)?;
        }
    }
    for id in list_blob_ids(dst_dir)? {
        if !live.iter().any(|own| own == &id) {
            let _ = fs::remove_file(dst_dir.join(format!("{id}.{FILE_EXT}")));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::crypto::VaultKey;
    use crate::core::testutil::Scratch;

    #[test]
    fn round_trip_enforces_caps_and_detects_tamper() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        let key = VaultKey::random().unwrap();
        let record = seal_blob(&vault, &key, "note.txt", b"hello-attach", 10, 0).unwrap();
        assert_eq!(record.mime_type, "text/plain");
        assert_eq!(open_blob(&vault, &key, &record).unwrap(), b"hello-attach");
        let too_big = vec![0u8; (MAX_FILE_BYTES as usize) + 1];
        assert!(matches!(
            seal_blob(&vault, &key, "big.bin", &too_big, 11, 0),
            Err(Error::TooLarge)
        ));
        assert!(matches!(
            seal_blob(&vault, &key, "more.bin", b"abcd", 12, MAX_VAULT_BYTES),
            Err(Error::TooLarge)
        ));
        let path = blob_path(&vault, &record.id);
        let mut blob = fs::read(&path).unwrap();
        let last = blob.len() - 1;
        blob[last] ^= 0xff;
        fs::write(&path, blob).unwrap();
        assert!(open_blob(&vault, &key, &record).is_err());
    }

    #[test]
    fn orphans_are_removed_and_live_blobs_stay() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        let key = VaultKey::random().unwrap();
        let keep = seal_blob(&vault, &key, "keep.txt", b"keep", 1, 0).unwrap();
        let drop = seal_blob(&vault, &key, "drop.txt", b"drop", 1, 4).unwrap();
        remove_orphans(&vault, std::slice::from_ref(&keep.id)).unwrap();
        assert!(blob_path(&vault, &keep.id).is_file());
        assert!(!blob_path(&vault, &drop.id).exists());
    }
}
