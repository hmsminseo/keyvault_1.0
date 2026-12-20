//! Minimal ZIP reader. Stored and deflate entries only. No temp files.
//! ZIP64 extra fields and ZIP64 end-of-central-directory records are supported.

use super::super::error::Error;
use super::kcrypto::inflate_limited;
use super::MAX_FILE_BYTES;

const LOCAL_SIG: u32 = 0x0403_4b50;
const CENTRAL_SIG: u32 = 0x0201_4b50;
const EOCD_SIG: u32 = 0x0605_4b50;
const ZIP64_EOCD_SIG: u32 = 0x0606_4b50;
const ZIP64_LOCATOR_SIG: u32 = 0x0706_4b50;
const ZIP64_EXTRA: u16 = 0x0001;
const MAX_ENTRIES: usize = 100_000;

fn zip_err(stage: &'static str) -> Error {
    Error::InvalidInputStage(stage)
}

pub(crate) fn is_zip(bytes: &[u8]) -> bool {
    bytes.len() >= 4 && bytes.starts_with(b"PK\x03\x04")
}

pub(crate) fn read_entry(bytes: &[u8], name: &str) -> Result<Option<Vec<u8>>, Error> {
    if !is_zip(bytes) {
        return Ok(None);
    }
    let entries = list_entries(bytes)?;
    for entry in entries {
        if skip_entry(&entry.name) {
            continue;
        }
        if entry.name == name || entry.name.ends_with(&format!("/{name}")) {
            return Ok(Some(extract(bytes, &entry)?));
        }
    }
    Ok(None)
}

/// Case-insensitive suffix match, including files stored in subdirectories.
pub(crate) fn read_entry_suffix(
    bytes: &[u8],
    suffixes: &[&str],
) -> Result<Option<(String, Vec<u8>)>, Error> {
    Ok(list_entry_suffixes(bytes, suffixes)?.into_iter().next())
}

/// Every matching file, in suffix preference order, skipping directories and
/// macOS metadata.
pub(crate) fn list_entry_suffixes(
    bytes: &[u8],
    suffixes: &[&str],
) -> Result<Vec<(String, Vec<u8>)>, Error> {
    if !is_zip(bytes) {
        return Ok(Vec::new());
    }
    let entries = list_entries(bytes)?;
    let mut found = Vec::new();
    let mut seen = Vec::new();
    for suffix in suffixes {
        let needle = suffix.to_ascii_lowercase();
        for entry in &entries {
            if skip_entry(&entry.name) {
                continue;
            }
            let name = entry.name.replace('\\', "/");
            if seen.iter().any(|existing| existing == &name) {
                continue;
            }
            if name_matches_suffix(&name, &needle) {
                seen.push(name.clone());
                found.push((name, extract(bytes, entry)?));
            }
        }
    }
    Ok(found)
}

pub(crate) fn read_sibling(
    bytes: &[u8],
    sibling_of: &str,
    file_name: &str,
) -> Result<Option<Vec<u8>>, Error> {
    if !is_zip(bytes) {
        return Ok(None);
    }
    let normalized = sibling_of.replace('\\', "/");
    let parent = normalized
        .rsplit_once('/')
        .map(|(dir, _)| dir)
        .unwrap_or("");
    let candidate = if parent.is_empty() {
        file_name.to_string()
    } else {
        format!("{parent}/{file_name}")
    };
    if let Some(bytes) = read_entry_ci(bytes, &candidate)? {
        return Ok(Some(bytes));
    }
    Ok(read_entry_suffix(bytes, &[file_name])?.map(|(_, data)| data))
}

fn read_entry_ci(bytes: &[u8], name: &str) -> Result<Option<Vec<u8>>, Error> {
    let entries = list_entries(bytes)?;
    let needle = name.replace('\\', "/").to_ascii_lowercase();
    for entry in entries {
        if skip_entry(&entry.name) {
            continue;
        }
        if entry.name.replace('\\', "/").to_ascii_lowercase() == needle {
            return Ok(Some(extract(bytes, &entry)?));
        }
    }
    Ok(None)
}

pub(crate) fn has_entry(bytes: &[u8], name: &str) -> bool {
    read_entry(bytes, name).ok().flatten().is_some()
}

fn name_matches_suffix(name: &str, needle: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    lower == needle || lower.ends_with(&format!("/{needle}")) || lower.ends_with(needle)
}

fn skip_entry(name: &str) -> bool {
    let normalized = name.replace('\\', "/");
    if normalized.ends_with('/') {
        return true;
    }
    let lower = normalized.to_ascii_lowercase();
    if lower.starts_with("__macosx/") || lower.contains("/__macosx/") {
        return true;
    }
    let base = lower.rsplit('/').next().unwrap_or(lower.as_str());
    base.starts_with("._")
}

struct Entry {
    name: String,
    method: u16,
    compressed: u64,
    uncompressed: u64,
    local_offset: u64,
}

struct CentralDir {
    count: u64,
    offset: u64,
}

fn list_entries(bytes: &[u8]) -> Result<Vec<Entry>, Error> {
    let dir = find_central_dir(bytes)?;
    if dir.count > MAX_ENTRIES as u64 {
        return Err(Error::TooLarge);
    }
    let mut offset = usize_from_u64(dir.offset).map_err(|_| zip_err("enpass_zip_cd"))?;
    let mut entries = Vec::new();
    for _ in 0..dir.count {
        if read_u32(bytes, offset).map_err(|_| zip_err("enpass_zip_cd"))? != CENTRAL_SIG {
            return Err(zip_err("enpass_zip_cd"));
        }
        let method = read_u16(bytes, offset + 10).map_err(|_| zip_err("enpass_zip_cd"))?;
        let compressed32 = read_u32(bytes, offset + 20).map_err(|_| zip_err("enpass_zip_cd"))?;
        let uncompressed32 = read_u32(bytes, offset + 24).map_err(|_| zip_err("enpass_zip_cd"))?;
        let name_len = read_u16(bytes, offset + 28).map_err(|_| zip_err("enpass_zip_cd"))? as usize;
        let extra_len =
            read_u16(bytes, offset + 30).map_err(|_| zip_err("enpass_zip_cd"))? as usize;
        let comment_len =
            read_u16(bytes, offset + 32).map_err(|_| zip_err("enpass_zip_cd"))? as usize;
        let disk_start = read_u16(bytes, offset + 34).map_err(|_| zip_err("enpass_zip_cd"))?;
        let local_offset32 = read_u32(bytes, offset + 42).map_err(|_| zip_err("enpass_zip_cd"))?;
        let name_start = offset + 46;
        let name_end = name_start
            .checked_add(name_len)
            .ok_or_else(|| zip_err("enpass_zip_cd"))?;
        if name_end > bytes.len() {
            return Err(zip_err("enpass_zip_cd"));
        }
        let extra_end = name_end
            .checked_add(extra_len)
            .ok_or_else(|| zip_err("enpass_zip_cd"))?;
        if extra_end > bytes.len() {
            return Err(zip_err("enpass_zip_cd"));
        }
        let mut compressed = u64::from(compressed32);
        let mut uncompressed = u64::from(uncompressed32);
        let mut local_offset = u64::from(local_offset32);
        apply_zip64_extra(
            &bytes[name_end..extra_end],
            Zip64Marks {
                compressed: compressed32,
                uncompressed: uncompressed32,
                local_offset: local_offset32,
                disk_start,
            },
            &mut compressed,
            &mut uncompressed,
            &mut local_offset,
        )?;
        let name = String::from_utf8_lossy(&bytes[name_start..name_end]).into_owned();
        entries.push(Entry {
            name,
            method,
            compressed,
            uncompressed,
            local_offset,
        });
        offset = extra_end
            .checked_add(comment_len)
            .ok_or_else(|| zip_err("enpass_zip_cd"))?;
    }
    Ok(entries)
}

struct Zip64Marks {
    compressed: u32,
    uncompressed: u32,
    local_offset: u32,
    disk_start: u16,
}

fn apply_zip64_extra(
    extra: &[u8],
    marks: Zip64Marks,
    compressed: &mut u64,
    uncompressed: &mut u64,
    local_offset: &mut u64,
) -> Result<(), Error> {
    let needs_zip64 = marks.compressed == u32::MAX
        || marks.uncompressed == u32::MAX
        || marks.local_offset == u32::MAX
        || marks.disk_start == u16::MAX;
    if !needs_zip64 {
        return Ok(());
    }
    let mut cursor = 0usize;
    while cursor + 4 <= extra.len() {
        let tag = u16::from_le_bytes([extra[cursor], extra[cursor + 1]]);
        let size = u16::from_le_bytes([extra[cursor + 2], extra[cursor + 3]]) as usize;
        let start = cursor + 4;
        let end = start
            .checked_add(size)
            .ok_or_else(|| zip_err("enpass_zip_cd"))?;
        if end > extra.len() {
            return Err(zip_err("enpass_zip_cd"));
        }
        if tag == ZIP64_EXTRA {
            let mut field = start;
            if marks.uncompressed == u32::MAX {
                *uncompressed = read_u64(extra, field).map_err(|_| zip_err("enpass_zip_cd"))?;
                field += 8;
            }
            if marks.compressed == u32::MAX {
                *compressed = read_u64(extra, field).map_err(|_| zip_err("enpass_zip_cd"))?;
                field += 8;
            }
            if marks.local_offset == u32::MAX {
                *local_offset = read_u64(extra, field).map_err(|_| zip_err("enpass_zip_cd"))?;
            }
            return Ok(());
        }
        cursor = end;
    }
    Err(zip_err("enpass_zip_cd"))
}

fn extract(bytes: &[u8], entry: &Entry) -> Result<Vec<u8>, Error> {
    let offset = usize_from_u64(entry.local_offset).map_err(|_| zip_err("enpass_zip_local"))?;
    if read_u32(bytes, offset).map_err(|_| zip_err("enpass_zip_local"))? != LOCAL_SIG {
        return Err(zip_err("enpass_zip_local"));
    }
    let name_len = read_u16(bytes, offset + 26).map_err(|_| zip_err("enpass_zip_local"))? as usize;
    let extra_len = read_u16(bytes, offset + 28).map_err(|_| zip_err("enpass_zip_local"))? as usize;
    let data_start = offset
        .checked_add(30)
        .and_then(|n| n.checked_add(name_len))
        .and_then(|n| n.checked_add(extra_len))
        .ok_or_else(|| zip_err("enpass_zip_local"))?;
    let compressed = usize_from_u64(entry.compressed).map_err(|_| zip_err("enpass_zip_local"))?;
    let data_end = data_start
        .checked_add(compressed)
        .ok_or_else(|| zip_err("enpass_zip_local"))?;
    if data_end > bytes.len() {
        return Err(zip_err("enpass_zip_local"));
    }
    if entry.uncompressed > MAX_FILE_BYTES as u64 {
        return Err(Error::TooLarge);
    }
    let data = &bytes[data_start..data_end];
    let extracted = match entry.method {
        0 => data.to_vec(),
        8 => inflate_limited(data, MAX_FILE_BYTES).map_err(|err| match err {
            Error::TooLarge => Error::TooLarge,
            _ => zip_err("enpass_zip_inflate"),
        })?,
        _ => return Err(zip_err("enpass_zip_method")),
    };
    if entry.uncompressed > 0 && extracted.len() as u64 != entry.uncompressed {
        return Err(zip_err("enpass_zip_size_mismatch"));
    }
    Ok(extracted)
}

fn find_central_dir(bytes: &[u8]) -> Result<CentralDir, Error> {
    let eocd = find_eocd(bytes).ok_or_else(|| zip_err("enpass_zip_eocd"))?;
    let count = read_u16(bytes, eocd + 10).map_err(|_| zip_err("enpass_zip_eocd"))?;
    let size = read_u32(bytes, eocd + 12).map_err(|_| zip_err("enpass_zip_eocd"))?;
    let offset = read_u32(bytes, eocd + 16).map_err(|_| zip_err("enpass_zip_eocd"))?;
    if count != u16::MAX && size != u32::MAX && offset != u32::MAX {
        return Ok(CentralDir {
            count: u64::from(count),
            offset: u64::from(offset),
        });
    }
    let locator = eocd
        .checked_sub(20)
        .ok_or_else(|| zip_err("enpass_zip_eocd"))?;
    if read_u32(bytes, locator).map_err(|_| zip_err("enpass_zip_eocd"))? != ZIP64_LOCATOR_SIG {
        return Err(zip_err("enpass_zip_eocd"));
    }
    let zip64_at = read_u64(bytes, locator + 8).map_err(|_| zip_err("enpass_zip_eocd"))?;
    let zip64 = usize_from_u64(zip64_at).map_err(|_| zip_err("enpass_zip_eocd"))?;
    if read_u32(bytes, zip64).map_err(|_| zip_err("enpass_zip_eocd"))? != ZIP64_EOCD_SIG {
        return Err(zip_err("enpass_zip_eocd"));
    }
    let count = read_u64(bytes, zip64 + 32).map_err(|_| zip_err("enpass_zip_eocd"))?;
    let offset = read_u64(bytes, zip64 + 48).map_err(|_| zip_err("enpass_zip_eocd"))?;
    Ok(CentralDir { count, offset })
}

fn find_eocd(bytes: &[u8]) -> Option<usize> {
    if bytes.len() < 22 {
        return None;
    }
    let start = bytes.len().saturating_sub(22 + 65535);
    for i in (start..=bytes.len() - 22).rev() {
        if !bytes[i..].starts_with(&EOCD_SIG.to_le_bytes()) {
            continue;
        }
        let comment_len = u16::from_le_bytes([bytes[i + 20], bytes[i + 21]]) as usize;
        if i + 22 + comment_len == bytes.len() {
            return Some(i);
        }
    }
    None
}

fn usize_from_u64(value: u64) -> Result<usize, ()> {
    usize::try_from(value).map_err(|_| ())
}

fn read_u16(bytes: &[u8], offset: usize) -> Result<u16, Error> {
    let slice = bytes.get(offset..offset + 2).ok_or(Error::InvalidInput)?;
    Ok(u16::from_le_bytes([slice[0], slice[1]]))
}

fn read_u32(bytes: &[u8], offset: usize) -> Result<u32, Error> {
    let slice = bytes.get(offset..offset + 4).ok_or(Error::InvalidInput)?;
    Ok(u32::from_le_bytes([slice[0], slice[1], slice[2], slice[3]]))
}

fn read_u64(bytes: &[u8], offset: usize) -> Result<u64, Error> {
    let slice = bytes.get(offset..offset + 8).ok_or(Error::InvalidInput)?;
    let mut arr = [0u8; 8];
    arr.copy_from_slice(slice);
    Ok(u64::from_le_bytes(arr))
}

#[cfg(test)]
pub(crate) fn write_stored(files: &[(&str, &[u8])]) -> Vec<u8> {
    let mut out = Vec::new();
    let mut centrals = Vec::new();
    for (name, data) in files {
        let offset = out.len() as u32;
        let name_bytes = name.as_bytes();
        out.extend_from_slice(&LOCAL_SIG.to_le_bytes());
        out.extend_from_slice(&20u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u32.to_le_bytes());
        out.extend_from_slice(&(data.len() as u32).to_le_bytes());
        out.extend_from_slice(&(data.len() as u32).to_le_bytes());
        out.extend_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(name_bytes);
        out.extend_from_slice(data);

        let mut central = Vec::new();
        central.extend_from_slice(&CENTRAL_SIG.to_le_bytes());
        central.extend_from_slice(&20u16.to_le_bytes());
        central.extend_from_slice(&20u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u32.to_le_bytes());
        central.extend_from_slice(&(data.len() as u32).to_le_bytes());
        central.extend_from_slice(&(data.len() as u32).to_le_bytes());
        central.extend_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u32.to_le_bytes());
        central.extend_from_slice(&offset.to_le_bytes());
        central.extend_from_slice(name_bytes);
        centrals.push(central);
    }
    let central_offset = out.len() as u32;
    let mut central_size = 0u32;
    for central in &centrals {
        central_size += central.len() as u32;
        out.extend_from_slice(central);
    }
    out.extend_from_slice(&EOCD_SIG.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&(files.len() as u16).to_le_bytes());
    out.extend_from_slice(&(files.len() as u16).to_le_bytes());
    out.extend_from_slice(&central_size.to_le_bytes());
    out.extend_from_slice(&central_offset.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out
}

#[cfg(test)]
pub(crate) fn write_zip64_stored(files: &[(&str, &[u8])]) -> Vec<u8> {
    let mut out = Vec::new();
    let mut centrals = Vec::new();
    for (name, data) in files {
        let offset = out.len() as u64;
        let name_bytes = name.as_bytes();
        let mut extra = Vec::new();
        extra.extend_from_slice(&ZIP64_EXTRA.to_le_bytes());
        extra.extend_from_slice(&24u16.to_le_bytes());
        extra.extend_from_slice(&(data.len() as u64).to_le_bytes());
        extra.extend_from_slice(&(data.len() as u64).to_le_bytes());
        extra.extend_from_slice(&offset.to_le_bytes());

        out.extend_from_slice(&LOCAL_SIG.to_le_bytes());
        out.extend_from_slice(&45u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u16.to_le_bytes());
        out.extend_from_slice(&0u32.to_le_bytes());
        out.extend_from_slice(&u32::MAX.to_le_bytes());
        out.extend_from_slice(&u32::MAX.to_le_bytes());
        out.extend_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        out.extend_from_slice(&(extra.len() as u16).to_le_bytes());
        out.extend_from_slice(name_bytes);
        out.extend_from_slice(&extra);
        out.extend_from_slice(data);

        let mut central = Vec::new();
        central.extend_from_slice(&CENTRAL_SIG.to_le_bytes());
        central.extend_from_slice(&45u16.to_le_bytes());
        central.extend_from_slice(&45u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u32.to_le_bytes());
        central.extend_from_slice(&u32::MAX.to_le_bytes());
        central.extend_from_slice(&u32::MAX.to_le_bytes());
        central.extend_from_slice(&(name_bytes.len() as u16).to_le_bytes());
        central.extend_from_slice(&(extra.len() as u16).to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u16.to_le_bytes());
        central.extend_from_slice(&0u32.to_le_bytes());
        central.extend_from_slice(&u32::MAX.to_le_bytes());
        central.extend_from_slice(name_bytes);
        central.extend_from_slice(&extra);
        centrals.push(central);
    }
    let central_offset = out.len() as u64;
    let mut central_size = 0u64;
    for central in &centrals {
        central_size += central.len() as u64;
        out.extend_from_slice(central);
    }
    let zip64_at = out.len() as u64;
    out.extend_from_slice(&ZIP64_EOCD_SIG.to_le_bytes());
    out.extend_from_slice(&44u64.to_le_bytes());
    out.extend_from_slice(&45u16.to_le_bytes());
    out.extend_from_slice(&45u16.to_le_bytes());
    out.extend_from_slice(&0u32.to_le_bytes());
    out.extend_from_slice(&0u32.to_le_bytes());
    out.extend_from_slice(&(files.len() as u64).to_le_bytes());
    out.extend_from_slice(&(files.len() as u64).to_le_bytes());
    out.extend_from_slice(&central_size.to_le_bytes());
    out.extend_from_slice(&central_offset.to_le_bytes());
    out.extend_from_slice(&ZIP64_LOCATOR_SIG.to_le_bytes());
    out.extend_from_slice(&0u32.to_le_bytes());
    out.extend_from_slice(&zip64_at.to_le_bytes());
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&EOCD_SIG.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&u16::MAX.to_le_bytes());
    out.extend_from_slice(&u16::MAX.to_le_bytes());
    out.extend_from_slice(&u32::MAX.to_le_bytes());
    out.extend_from_slice(&u32::MAX.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn zip64_extra_and_eocd_roundtrip() {
        let archive = write_zip64_stored(&[("vaults/primary/vault.enpassdb", b"db-bytes")]);
        let found = read_entry_suffix(&archive, &["vault.enpassdb"])
            .unwrap()
            .unwrap();
        assert_eq!(found.1, b"db-bytes");
    }

    #[test]
    fn skips_directories_and_macos_metadata() {
        let archive = write_stored(&[
            ("vaults/primary/", b""),
            ("__MACOSX/vaults/primary/._vault.enpassdb", b"appledouble"),
            ("vaults/primary/._vault.enpassdb", b"appledouble"),
            ("vaults/primary/vault.enpassdb", b"real-db"),
        ]);
        let found = list_entry_suffixes(&archive, &["vault.enpassdb", ".enpassdb"]).unwrap();
        assert_eq!(found.len(), 1);
        assert_eq!(found[0].1, b"real-db");
    }
}
