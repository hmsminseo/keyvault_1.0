//! Password-protected `.kvbackup` archives.
//!
//! The archive wraps the already-sealed vault file and its attachment blobs
//! with Argon2id and XChaCha20-Poly1305. Plaintext vault items are never
//! written. A wrong backup password leaves the destination untouched.

use std::collections::HashSet;
use std::fs;
use std::path::Path;

use secrecy::SecretString;
use serde::{Deserialize, Serialize};
use zeroize::{Zeroize, Zeroizing};

use super::attachments;
use super::crypto::{
    self, aead_open, aead_seal, derive_kek, fill_random, KdfParams, NONCE_LEN, SALT_LEN,
};
use super::error::Error;
use super::format::{self, MAX_FILE};
use super::store::write_private_atomic;

const MAGIC: &[u8; 4] = b"KVBK";
const VERSION: u16 = 1;
const MAX_HEADER: usize = 8 * 1024;
const MAX_ARCHIVE: usize = 160 * 1024 * 1024;
const AAD: &[u8] = b"keyvault-kvbackup-v1";

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Header {
    v: u16,
    kdf: HeaderKdf,
    nonce: String,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct HeaderKdf {
    alg: String,
    m_kib: u32,
    t: u32,
    p: u32,
    salt: String,
}

pub(crate) fn looks_like(bytes: &[u8]) -> bool {
    bytes.len() >= 4 && &bytes[..4] == MAGIC
}

pub(crate) fn export_archive(
    vault_path: &Path,
    dest: &Path,
    password: SecretString,
) -> Result<(), Error> {
    if password_too_short(&password) {
        return Err(Error::InvalidInput);
    }
    if same_path(vault_path, dest) {
        return Err(Error::InvalidInput);
    }
    let vault = fs::read(vault_path).map_err(|_| Error::Io)?;
    if vault.len() > MAX_FILE {
        return Err(Error::TooLarge);
    }
    format::validate_sealed(&vault)?;
    let payload = pack_payload(vault_path, &vault)?;
    let params = kdf_params()?;
    let kek = derive_kek(&password, &params)?;
    let mut nonce = [0u8; NONCE_LEN];
    fill_random(&mut nonce)?;
    let header = Header {
        v: VERSION,
        kdf: HeaderKdf {
            alg: "argon2id".to_string(),
            m_kib: params.m_kib,
            t: params.t,
            p: params.p,
            salt: b64(&params.salt),
        },
        nonce: b64(&nonce),
    };
    let header_bytes = serde_json::to_vec(&header).map_err(|_| Error::Io)?;
    if header_bytes.len() > MAX_HEADER {
        return Err(Error::TooLarge);
    }
    let mut prefix = Vec::with_capacity(10 + header_bytes.len());
    prefix.extend_from_slice(MAGIC);
    prefix.extend_from_slice(&VERSION.to_le_bytes());
    prefix.extend_from_slice(&(header_bytes.len() as u32).to_le_bytes());
    prefix.extend_from_slice(&header_bytes);
    let mut aad = AAD.to_vec();
    aad.extend_from_slice(&prefix);
    let ciphertext = aead_seal(&kek, &nonce, &payload, &aad)?;
    let mut out = prefix;
    out.extend_from_slice(&ciphertext);
    write_private_atomic(dest, &out)
}

pub(crate) fn restore_archive(
    src: &Path,
    dest_vault: &Path,
    backup_password: SecretString,
    master_password: SecretString,
) -> Result<(), Error> {
    if same_path(src, dest_vault) {
        return Err(Error::InvalidInput);
    }
    let meta = fs::metadata(src).map_err(|_| Error::Io)?;
    if meta.len() as usize > MAX_ARCHIVE {
        return Err(Error::TooLarge);
    }
    let bytes = fs::read(src).map_err(|_| Error::Io)?;
    if bytes.len() > MAX_ARCHIVE {
        return Err(Error::TooLarge);
    }
    let payload = open_archive(&bytes, &backup_password)?;
    let (mut vault, mut blobs) = unpack_payload(&payload)?;
    format::validate_sealed(&vault)?;
    let opened = format::unlock_with_password(&vault, &master_password)?;
    drop(opened);
    stage_blobs(dest_vault, &blobs)?;
    let previous = fs::read(dest_vault).ok();
    if let Err(err) = write_private_atomic(dest_vault, &vault) {
        discard_staged_blobs(dest_vault);
        vault.zeroize();
        zeroize_blobs(&mut blobs);
        return Err(err);
    }
    if let Err(err) = commit_staged_blobs(dest_vault) {
        if let Some(bytes) = previous {
            let _ = write_private_atomic(dest_vault, &bytes);
        } else {
            let _ = fs::remove_file(dest_vault);
        }
        discard_staged_blobs(dest_vault);
        vault.zeroize();
        zeroize_blobs(&mut blobs);
        return Err(err);
    }
    vault.zeroize();
    zeroize_blobs(&mut blobs);
    Ok(())
}

fn password_too_short(password: &SecretString) -> bool {
    use secrecy::ExposeSecret;
    password.expose_secret().chars().count() < crypto::MIN_MASTER_CHARS
}

fn kdf_params() -> Result<KdfParams, Error> {
    #[cfg(test)]
    {
        KdfParams::fast_for_tests()
    }
    #[cfg(not(test))]
    {
        KdfParams::mobile_default()
    }
}

fn pack_payload(vault_path: &Path, vault: &[u8]) -> Result<Zeroizing<Vec<u8>>, Error> {
    let mut payload = Zeroizing::new(Vec::new());
    payload.extend_from_slice(&(vault.len() as u32).to_le_bytes());
    payload.extend_from_slice(vault);
    let dir = attachments::vault_dir(vault_path);
    let ids: Vec<String> = attachments::list_blob_ids(&dir)?
        .into_iter()
        .filter(|id| safe_blob_id(id))
        .collect();
    payload.extend_from_slice(&(ids.len() as u32).to_le_bytes());
    for id in ids {
        let path = dir.join(format!("{id}.{}", attachments::FILE_EXT));
        let blob = fs::read(&path).map_err(|_| Error::Io)?;
        let id_bytes = id.as_bytes();
        if id_bytes.len() > 128 {
            return Err(Error::InvalidInput);
        }
        payload.extend_from_slice(&(id_bytes.len() as u16).to_le_bytes());
        payload.extend_from_slice(id_bytes);
        payload.extend_from_slice(&(blob.len() as u32).to_le_bytes());
        payload.extend_from_slice(&blob);
    }
    Ok(payload)
}

type UnpackedBackup = (Vec<u8>, Vec<(String, Vec<u8>)>);

fn unpack_payload(payload: &[u8]) -> Result<UnpackedBackup, Error> {
    let mut cursor = 0usize;
    let vault_len = read_u32(payload, &mut cursor)? as usize;
    if vault_len > MAX_FILE {
        return Err(Error::TooLarge);
    }
    let vault = read_exact(payload, &mut cursor, vault_len)?.to_vec();
    let count = read_u32(payload, &mut cursor)? as usize;
    if count > 10_000 {
        return Err(Error::TooLarge);
    }
    let mut blobs = Vec::with_capacity(count);
    for _ in 0..count {
        let id_len = read_u16(payload, &mut cursor)? as usize;
        if id_len == 0 || id_len > 128 {
            return Err(Error::Damaged);
        }
        let id = std::str::from_utf8(read_exact(payload, &mut cursor, id_len)?)
            .map_err(|_| Error::Damaged)?
            .to_string();
        if !safe_blob_id(&id) {
            return Err(Error::Damaged);
        }
        let blob_len = read_u32(payload, &mut cursor)? as usize;
        if blob_len as u64 > attachments::MAX_FILE_BYTES {
            return Err(Error::TooLarge);
        }
        let blob = read_exact(payload, &mut cursor, blob_len)?.to_vec();
        blobs.push((id, blob));
    }
    let mut seen = HashSet::new();
    for (id, _) in &blobs {
        if !seen.insert(id.clone()) {
            return Err(Error::Damaged);
        }
    }
    if cursor != payload.len() {
        return Err(Error::Damaged);
    }
    Ok((vault, blobs))
}

fn safe_blob_id(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 128
        && id != "."
        && id != ".."
        && !id.contains("..")
        && id.bytes().all(|byte| {
            byte.is_ascii_alphanumeric() || byte == b'-' || byte == b'_' || byte == b'.'
        })
}

fn blob_sidecar(vault_path: &Path, suffix: &str) -> std::path::PathBuf {
    let dir = attachments::vault_dir(vault_path);
    let name = dir
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("attachments");
    dir.parent()
        .unwrap_or_else(|| Path::new("."))
        .join(format!(".{name}-{suffix}"))
}

fn stage_blobs(vault_path: &Path, blobs: &[(String, Vec<u8>)]) -> Result<(), Error> {
    let stage = blob_sidecar(vault_path, "restore");
    let _ = fs::remove_dir_all(&stage);
    if blobs.is_empty() {
        return Ok(());
    }
    fs::create_dir_all(&stage).map_err(|_| Error::Io)?;
    for (id, blob) in blobs {
        if !safe_blob_id(id) {
            let _ = fs::remove_dir_all(&stage);
            return Err(Error::Damaged);
        }
        let path = stage.join(format!("{id}.{}", attachments::FILE_EXT));
        if let Err(err) = write_private_atomic(&path, blob) {
            let _ = fs::remove_dir_all(&stage);
            return Err(err);
        }
    }
    Ok(())
}

fn commit_staged_blobs(vault_path: &Path) -> Result<(), Error> {
    let dest_dir = attachments::vault_dir(vault_path);
    let stage = blob_sidecar(vault_path, "restore");
    let retired = blob_sidecar(vault_path, "retired");
    let _ = fs::remove_dir_all(&retired);
    if dest_dir.exists() {
        fs::rename(&dest_dir, &retired).map_err(|_| Error::Io)?;
    }
    if stage.exists() && fs::rename(&stage, &dest_dir).is_err() {
        if retired.exists() {
            let _ = fs::rename(&retired, &dest_dir);
        }
        return Err(Error::Io);
    }
    let _ = fs::remove_dir_all(&retired);
    Ok(())
}

fn discard_staged_blobs(vault_path: &Path) {
    let _ = fs::remove_dir_all(blob_sidecar(vault_path, "restore"));
}

fn zeroize_blobs(blobs: &mut [(String, Vec<u8>)]) {
    for (_, blob) in blobs {
        blob.zeroize();
    }
}

fn open_archive(bytes: &[u8], password: &SecretString) -> Result<Zeroizing<Vec<u8>>, Error> {
    if bytes.len() < 10 || &bytes[..4] != MAGIC {
        return Err(Error::InvalidInput);
    }
    let version = u16::from_le_bytes([bytes[4], bytes[5]]);
    if version != VERSION {
        return Err(Error::Damaged);
    }
    let header_len = u32::from_le_bytes(bytes[6..10].try_into().unwrap()) as usize;
    if header_len == 0 || header_len > MAX_HEADER || 10 + header_len > bytes.len() {
        return Err(Error::Damaged);
    }
    let header: Header =
        serde_json::from_slice(&bytes[10..10 + header_len]).map_err(|_| Error::Damaged)?;
    if header.v != VERSION || header.kdf.alg != "argon2id" {
        return Err(Error::Damaged);
    }
    let salt = unb64(&header.kdf.salt)?;
    if salt.len() != SALT_LEN {
        return Err(Error::Damaged);
    }
    let nonce_bytes = unb64(&header.nonce)?;
    if nonce_bytes.len() != NONCE_LEN {
        return Err(Error::Damaged);
    }
    let mut salt_arr = [0u8; SALT_LEN];
    salt_arr.copy_from_slice(&salt);
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&nonce_bytes);
    let params = KdfParams {
        m_kib: header.kdf.m_kib,
        t: header.kdf.t,
        p: header.kdf.p,
        salt: salt_arr,
    };
    params.validate()?;
    let kek = derive_kek(password, &params)?;
    let prefix = &bytes[..10 + header_len];
    let mut aad = AAD.to_vec();
    aad.extend_from_slice(prefix);
    aead_open(&kek, &nonce, &bytes[10 + header_len..], &aad).map_err(|_| Error::WrongPassword)
}

fn read_u32(bytes: &[u8], cursor: &mut usize) -> Result<u32, Error> {
    let slice = read_exact(bytes, cursor, 4)?;
    Ok(u32::from_le_bytes(slice.try_into().unwrap()))
}

fn read_u16(bytes: &[u8], cursor: &mut usize) -> Result<u16, Error> {
    let slice = read_exact(bytes, cursor, 2)?;
    Ok(u16::from_le_bytes(slice.try_into().unwrap()))
}

fn read_exact<'a>(bytes: &'a [u8], cursor: &mut usize, len: usize) -> Result<&'a [u8], Error> {
    let end = cursor.checked_add(len).ok_or(Error::Damaged)?;
    if end > bytes.len() {
        return Err(Error::Damaged);
    }
    let slice = &bytes[*cursor..end];
    *cursor = end;
    Ok(slice)
}

fn b64(bytes: &[u8]) -> String {
    use base64::engine::general_purpose::STANDARD;
    use base64::Engine;
    STANDARD.encode(bytes)
}

fn unb64(text: &str) -> Result<Vec<u8>, Error> {
    use base64::engine::general_purpose::STANDARD;
    use base64::Engine;
    STANDARD.decode(text).map_err(|_| Error::Damaged)
}

fn same_path(left: &Path, right: &Path) -> bool {
    match (fs::canonicalize(left), fs::canonicalize(right)) {
        (Ok(left), Ok(right)) => left == right,
        _ => left == right,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::crypto::KdfParams;
    use crate::core::format;
    use secrecy::SecretString;

    fn temp_dir() -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "kvbackup-{}",
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn round_trip_keeps_the_sealed_vault() {
        let dir = temp_dir();
        let vault_path = dir.join("vault.keyvault");
        let archive = dir.join("vault.kvbackup");
        let restored = dir.join("restored.keyvault");
        let master = SecretString::from("correct-horse-battery".to_string());
        let backup = SecretString::from("backup-password-1".to_string());
        let mut opened =
            format::create_vault(&master, KdfParams::fast_for_tests().unwrap(), 1).unwrap();
        let sealed = format::seal(&mut opened).unwrap();
        fs::write(&vault_path, &sealed).unwrap();
        export_archive(&vault_path, &archive, backup.clone()).unwrap();
        let bytes = fs::read(&archive).unwrap();
        assert!(looks_like(&bytes));
        assert!(!bytes.windows(9).any(|window| window == b"vault-bac"));
        restore_archive(&archive, &restored, backup, master.clone()).unwrap();
        let restored_bytes = fs::read(&restored).unwrap();
        format::unlock_with_password(&restored_bytes, &master).unwrap();
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn wrong_backup_password_leaves_dest_untouched() {
        let dir = temp_dir();
        let vault_path = dir.join("vault.keyvault");
        let archive = dir.join("vault.kvbackup");
        let restored = dir.join("restored.keyvault");
        let master = SecretString::from("correct-horse-battery".to_string());
        let backup = SecretString::from("backup-password-1".to_string());
        let mut opened =
            format::create_vault(&master, KdfParams::fast_for_tests().unwrap(), 1).unwrap();
        fs::write(&vault_path, format::seal(&mut opened).unwrap()).unwrap();
        export_archive(&vault_path, &archive, backup).unwrap();
        fs::write(&restored, b"keep-me").unwrap();
        let err = restore_archive(
            &archive,
            &restored,
            SecretString::from("wrong-password-12".to_string()),
            master,
        )
        .unwrap_err();
        assert_eq!(err, Error::WrongPassword);
        assert_eq!(fs::read(&restored).unwrap(), b"keep-me");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn truncated_or_tampered_archive_leaves_dest_untouched() {
        let dir = temp_dir();
        let vault_path = dir.join("vault.keyvault");
        let archive = dir.join("vault.kvbackup");
        let restored = dir.join("restored.keyvault");
        let master = SecretString::from("correct-horse-battery".to_string());
        let backup = SecretString::from("backup-password-1".to_string());
        let mut opened =
            format::create_vault(&master, KdfParams::fast_for_tests().unwrap(), 1).unwrap();
        fs::write(&vault_path, format::seal(&mut opened).unwrap()).unwrap();
        export_archive(&vault_path, &archive, backup.clone()).unwrap();
        fs::write(&restored, b"keep-me").unwrap();

        let mut truncated = fs::read(&archive).unwrap();
        truncated.truncate(truncated.len() / 2);
        fs::write(&archive, &truncated).unwrap();
        let err = restore_archive(&archive, &restored, backup.clone(), master.clone()).unwrap_err();
        assert!(matches!(
            err,
            Error::Damaged | Error::WrongPassword | Error::InvalidInput
        ));
        assert_eq!(fs::read(&restored).unwrap(), b"keep-me");

        export_archive(&vault_path, &archive, backup.clone()).unwrap();
        let mut tampered = fs::read(&archive).unwrap();
        let last = tampered.len() - 1;
        tampered[last] ^= 0x5a;
        fs::write(&archive, &tampered).unwrap();
        let err = restore_archive(&archive, &restored, backup, master).unwrap_err();
        assert_eq!(err, Error::WrongPassword);
        assert_eq!(fs::read(&restored).unwrap(), b"keep-me");
        let _ = fs::remove_dir_all(&dir);
    }

    fn seal_payload(payload: &[u8], password: &SecretString) -> Vec<u8> {
        let params = KdfParams::fast_for_tests().unwrap();
        let kek = crate::core::crypto::derive_kek(password, &params).unwrap();
        let mut nonce = [0u8; crate::core::crypto::NONCE_LEN];
        crate::core::crypto::fill_random(&mut nonce).unwrap();
        let header = Header {
            v: VERSION,
            kdf: HeaderKdf {
                alg: "argon2id".to_string(),
                m_kib: params.m_kib,
                t: params.t,
                p: params.p,
                salt: b64(&params.salt),
            },
            nonce: b64(&nonce),
        };
        let header_bytes = serde_json::to_vec(&header).unwrap();
        let mut prefix = Vec::new();
        prefix.extend_from_slice(MAGIC);
        prefix.extend_from_slice(&VERSION.to_le_bytes());
        prefix.extend_from_slice(&(header_bytes.len() as u32).to_le_bytes());
        prefix.extend_from_slice(&header_bytes);
        let mut aad = AAD.to_vec();
        aad.extend_from_slice(&prefix);
        let ciphertext = crate::core::crypto::aead_seal(&kek, &nonce, payload, &aad).unwrap();
        prefix.extend_from_slice(&ciphertext);
        prefix
    }

    fn pack_with_blob(vault: &[u8], id: &str, blob: &[u8]) -> Vec<u8> {
        let mut payload = Vec::new();
        payload.extend_from_slice(&(vault.len() as u32).to_le_bytes());
        payload.extend_from_slice(vault);
        payload.extend_from_slice(&1u32.to_le_bytes());
        payload.extend_from_slice(&(id.len() as u16).to_le_bytes());
        payload.extend_from_slice(id.as_bytes());
        payload.extend_from_slice(&(blob.len() as u32).to_le_bytes());
        payload.extend_from_slice(blob);
        payload
    }

    #[test]
    fn rejects_blob_ids_that_escape_the_vault_directory() {
        let dir = temp_dir();
        let vault_path = dir.join("vault.keyvault");
        let archive = dir.join("vault.kvbackup");
        let restored = dir.join("restored.keyvault");
        let outside = dir.join("escaped.kvatt");
        let master = SecretString::from("correct-horse-battery".to_string());
        let backup = SecretString::from("backup-password-1".to_string());
        let mut opened =
            format::create_vault(&master, KdfParams::fast_for_tests().unwrap(), 1).unwrap();
        let sealed = format::seal(&mut opened).unwrap();
        fs::write(&vault_path, &sealed).unwrap();
        fs::write(&restored, b"keep-me").unwrap();
        let payload = pack_with_blob(&sealed, "../escaped", b"blob-bytes");
        fs::write(&archive, seal_payload(&payload, &backup)).unwrap();
        let err = restore_archive(&archive, &restored, backup, master).unwrap_err();
        assert_eq!(err, Error::Damaged);
        assert_eq!(fs::read(&restored).unwrap(), b"keep-me");
        assert!(!outside.exists());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn restore_replaces_leftover_attachment_blobs() {
        let dir = temp_dir();
        let vault_path = dir.join("vault.keyvault");
        let archive = dir.join("vault.kvbackup");
        let restored = dir.join("restored.keyvault");
        let master = SecretString::from("correct-horse-battery".to_string());
        let backup = SecretString::from("backup-password-1".to_string());
        let mut opened =
            format::create_vault(&master, KdfParams::fast_for_tests().unwrap(), 1).unwrap();
        fs::write(&vault_path, format::seal(&mut opened).unwrap()).unwrap();
        export_archive(&vault_path, &archive, backup.clone()).unwrap();
        let leftover_dir = attachments::vault_dir(&restored);
        fs::create_dir_all(&leftover_dir).unwrap();
        let leftover = leftover_dir.join("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.kvatt");
        fs::write(&leftover, b"old-blob").unwrap();
        restore_archive(&archive, &restored, backup, master).unwrap();
        assert!(!leftover.exists());
        let _ = fs::remove_dir_all(&dir);
    }
}
