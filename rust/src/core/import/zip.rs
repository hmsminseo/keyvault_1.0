//! Minimal ZIP reader. Stored and deflate entries only. No temp files.

use super::super::error::Error;
use super::kcrypto::inflate_limited;
use super::MAX_FILE_BYTES;

const LOCAL_SIG: u32 = 0x0403_4b50;
const CENTRAL_SIG: u32 = 0x0201_4b50;
const EOCD_SIG: u32 = 0x0605_4b50;

pub(crate) fn is_zip(bytes: &[u8]) -> bool {
    bytes.len() >= 4 && bytes.starts_with(b"PK\x03\x04")
}

pub(crate) fn read_entry(bytes: &[u8], name: &str) -> Result<Option<Vec<u8>>, Error> {
    if !is_zip(bytes) {
        return Ok(None);
    }
    let entries = list_entries(bytes)?;
    for entry in entries {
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
    if !is_zip(bytes) {
        return Ok(None);
    }
    let entries = list_entries(bytes)?;
    for suffix in suffixes {
        let needle = suffix.to_ascii_lowercase();
        for entry in &entries {
            let name = entry.name.replace('\\', "/");
            let lower = name.to_ascii_lowercase();
            if lower == needle || lower.ends_with(&format!("/{needle}")) || lower.ends_with(&needle)
            {
                return Ok(Some((name, extract(bytes, entry)?)));
            }
        }
    }
    Ok(None)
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
        if entry.name.replace('\\', "/").to_ascii_lowercase() == needle {
            return Ok(Some(extract(bytes, &entry)?));
        }
    }
    Ok(None)
}

pub(crate) fn has_entry(bytes: &[u8], name: &str) -> bool {
    read_entry(bytes, name).ok().flatten().is_some()
}

struct Entry {
    name: String,
    method: u16,
    compressed: u32,
    uncompressed: u32,
    local_offset: u32,
}

fn list_entries(bytes: &[u8]) -> Result<Vec<Entry>, Error> {
    let eocd = find_eocd(bytes).ok_or(Error::InvalidInput)?;
    let count = read_u16(bytes, eocd + 10)? as usize;
    let mut offset = read_u32(bytes, eocd + 16)? as usize;
    let mut entries = Vec::new();
    for _ in 0..count {
        if read_u32(bytes, offset)? != CENTRAL_SIG {
            return Err(Error::InvalidInput);
        }
        let method = read_u16(bytes, offset + 10)?;
        let compressed = read_u32(bytes, offset + 20)?;
        let uncompressed = read_u32(bytes, offset + 24)?;
        let name_len = read_u16(bytes, offset + 28)? as usize;
        let extra_len = read_u16(bytes, offset + 30)? as usize;
        let comment_len = read_u16(bytes, offset + 32)? as usize;
        let local_offset = read_u32(bytes, offset + 42)?;
        let name_start = offset + 46;
        let name_end = name_start
            .checked_add(name_len)
            .ok_or(Error::InvalidInput)?;
        if name_end > bytes.len() {
            return Err(Error::InvalidInput);
        }
        let name = String::from_utf8_lossy(&bytes[name_start..name_end]).into_owned();
        entries.push(Entry {
            name,
            method,
            compressed,
            uncompressed,
            local_offset,
        });
        offset = name_end
            .checked_add(extra_len)
            .and_then(|n| n.checked_add(comment_len))
            .ok_or(Error::InvalidInput)?;
    }
    Ok(entries)
}

fn extract(bytes: &[u8], entry: &Entry) -> Result<Vec<u8>, Error> {
    let offset = entry.local_offset as usize;
    if read_u32(bytes, offset)? != LOCAL_SIG {
        return Err(Error::InvalidInput);
    }
    let name_len = read_u16(bytes, offset + 26)? as usize;
    let extra_len = read_u16(bytes, offset + 28)? as usize;
    let data_start = offset
        .checked_add(30)
        .and_then(|n| n.checked_add(name_len))
        .and_then(|n| n.checked_add(extra_len))
        .ok_or(Error::InvalidInput)?;
    let data_end = data_start
        .checked_add(entry.compressed as usize)
        .ok_or(Error::InvalidInput)?;
    if data_end > bytes.len() {
        return Err(Error::InvalidInput);
    }
    if entry.uncompressed as usize > MAX_FILE_BYTES {
        return Err(Error::TooLarge);
    }
    let data = &bytes[data_start..data_end];
    match entry.method {
        0 => Ok(data.to_vec()),
        8 => inflate_limited(data, MAX_FILE_BYTES),
        _ => Err(Error::InvalidInput),
    }
}

fn find_eocd(bytes: &[u8]) -> Option<usize> {
    if bytes.len() < 22 {
        return None;
    }
    let start = bytes.len().saturating_sub(22 + 65535);
    for i in (start..=bytes.len() - 22).rev() {
        if bytes[i..].starts_with(&EOCD_SIG.to_le_bytes()) {
            return Some(i);
        }
    }
    None
}

fn read_u16(bytes: &[u8], offset: usize) -> Result<u16, Error> {
    let slice = bytes.get(offset..offset + 2).ok_or(Error::InvalidInput)?;
    Ok(u16::from_le_bytes([slice[0], slice[1]]))
}

fn read_u32(bytes: &[u8], offset: usize) -> Result<u32, Error> {
    let slice = bytes.get(offset..offset + 4).ok_or(Error::InvalidInput)?;
    Ok(u32::from_le_bytes([slice[0], slice[1], slice[2], slice[3]]))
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
