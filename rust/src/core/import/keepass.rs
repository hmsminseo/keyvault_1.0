//! KeePass / KeePassXC / KeePassDX KDBX 3.1 and KDBX 4 reader.

use argon2::{Algorithm, Argon2, Params, Version};
use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use zeroize::Zeroize;

use super::super::csv;
use super::super::error::Error;
use super::kcrypto::{
    aes256_cbc_decrypt, aes256_ecb_encrypt_block, chacha20_apply, constant_eq, gunzip_limited,
    hex_decode, hmac_sha256, pkcs7_unpad, salsa20_apply, sha256, sha512,
};
use super::{empty_parsed, push_login, ImportSource, ParsedImport};

#[cfg(test)]
use super::kcrypto::{aes256_cbc_encrypt, pkcs7_pad};

const SIG1: [u8; 4] = [0x03, 0xD9, 0xA2, 0x9A];
const SIG2: [u8; 4] = [0x67, 0xFB, 0x4B, 0xB5];
const AES_UUID: [u8; 16] = [
    0x31, 0xC1, 0xF2, 0xE6, 0xBF, 0x71, 0x43, 0x50, 0xBE, 0x58, 0x05, 0x21, 0x6A, 0xFC, 0x5A, 0xFF,
];
const CHACHA_UUID: [u8; 16] = [
    0xD6, 0x03, 0x8A, 0x2B, 0x8B, 0x6F, 0x4C, 0xB5, 0xA5, 0x24, 0x33, 0x9A, 0x31, 0xDB, 0xB5, 0x9A,
];
const AES_KDF: [u8; 16] = [
    0xC9, 0xD9, 0xF3, 0x9A, 0x62, 0x8A, 0x44, 0x60, 0xBF, 0x74, 0x0D, 0x08, 0xC1, 0x8A, 0x4F, 0xEA,
];
const ARGON2D: [u8; 16] = [
    0xEF, 0x63, 0x6D, 0xDF, 0x8C, 0x29, 0x44, 0x4B, 0x91, 0xF7, 0xA9, 0xA4, 0x03, 0xE3, 0x0A, 0x0C,
];
const ARGON2ID: [u8; 16] = [
    0x9E, 0x29, 0x8B, 0x19, 0x56, 0xDB, 0x47, 0x73, 0xB2, 0x3D, 0xFC, 0x3E, 0xC6, 0xF0, 0xA1, 0xE6,
];
const MAX_XML: usize = 32 * 1024 * 1024;
const MAX_ARGON_MEM: u64 = 256 * 1024 * 1024;

pub(crate) fn is_kdbx(bytes: &[u8]) -> bool {
    bytes.len() >= 8 && bytes.starts_with(&SIG1)
}

pub(crate) fn parse(
    bytes: &[u8],
    password: &str,
    keyfile: Option<&[u8]>,
) -> Result<ParsedImport, Error> {
    if !is_kdbx(bytes) || bytes.get(4..8) != Some(&SIG2) {
        return Err(Error::InvalidInput);
    }
    let version = u16::from_le_bytes([bytes[6 + 2], bytes[7 + 2]]);
    let major = u16::from_le_bytes([bytes[10], bytes[11]]);
    let _ = version;
    if major == 3 {
        parse_v3(bytes, password, keyfile)
    } else if major == 4 {
        parse_v4(bytes, password, keyfile)
    } else {
        Err(Error::UnsupportedVersion)
    }
}

struct Header {
    cipher: [u8; 16],
    compression: u32,
    master_seed: [u8; 32],
    iv: Vec<u8>,
    transform_seed: Vec<u8>,
    transform_rounds: u64,
    stream_key: Vec<u8>,
    stream_start: Vec<u8>,
    stream_id: u32,
    kdf_uuid: [u8; 16],
    kdf_salt: Vec<u8>,
    kdf_rounds: u64,
    argon_iters: u64,
    argon_mem: u64,
    argon_par: u32,
    argon_ver: u32,
    header_end: usize,
}

fn parse_v3(bytes: &[u8], password: &str, keyfile: Option<&[u8]>) -> Result<ParsedImport, Error> {
    let header = read_header(bytes, false)?;
    let mut composite = composite_key(password, keyfile)?;
    let mut transformed = aes_kdf(&composite, &header.transform_seed, header.transform_rounds)?;
    composite.zeroize();
    let mut cipher_key = sha256_concat(&header.master_seed, &transformed);
    transformed.zeroize();
    let payload = &bytes[header.header_end..];
    let mut iv = [0u8; 16];
    if header.iv.len() != 16 {
        cipher_key.zeroize();
        return Err(Error::InvalidInput);
    }
    iv.copy_from_slice(&header.iv);
    let mut decrypted =
        aes256_cbc_decrypt(&cipher_key, &iv, payload).map_err(|_| Error::WrongPassword)?;
    cipher_key.zeroize();
    let unpadded = pkcs7_unpad(&decrypted).map_err(|_| Error::WrongPassword)?;
    decrypted.zeroize();
    decrypted = unpadded;
    if decrypted.len() < 32 || !constant_eq(&decrypted[..32], &header.stream_start) {
        decrypted.zeroize();
        return Err(Error::WrongPassword);
    }
    let blocks = read_hashed_blocks(&decrypted[32..])?;
    decrypted.zeroize();
    let mut xml = if header.compression == 1 {
        gunzip_limited(&blocks, MAX_XML)?
    } else {
        blocks
    };
    let parsed = parse_xml(&xml, header.stream_id, &header.stream_key);
    xml.zeroize();
    parsed
}

fn parse_v4(bytes: &[u8], password: &str, keyfile: Option<&[u8]>) -> Result<ParsedImport, Error> {
    let header = read_header(bytes, true)?;
    if header.header_end + 64 > bytes.len() {
        return Err(Error::InvalidInput);
    }
    let header_bytes = &bytes[..header.header_end];
    let stored_hash = &bytes[header.header_end..header.header_end + 32];
    if !constant_eq(&sha256(header_bytes), stored_hash) {
        return Err(Error::InvalidInput);
    }
    let mut composite = composite_key(password, keyfile)?;
    let mut transformed = transform_v4(&composite, &header)?;
    composite.zeroize();
    let hmac_base = sha512_concat3(&header.master_seed, &transformed, &[0x01]);
    let mut header_hmac_key_src = [0xffu8; 8];
    let header_hmac_key = sha512_concat(&header_hmac_key_src, &hmac_base);
    header_hmac_key_src.zeroize();
    let stored_hmac = &bytes[header.header_end + 32..header.header_end + 64];
    if !constant_eq(&hmac_sha256(&header_hmac_key, header_bytes), stored_hmac) {
        transformed.zeroize();
        return Err(Error::WrongPassword);
    }
    let blocks = read_hmac_blocks(&bytes[header.header_end + 64..], &hmac_base)?;
    let cipher_key = sha256_concat(&header.master_seed, &transformed);
    transformed.zeroize();
    let mut decrypted = decrypt_blocks_payload(&blocks, &cipher_key, &header)?;
    let mut plain = if header.compression == 1 {
        gunzip_limited(&decrypted, MAX_XML)?
    } else {
        decrypted.clone()
    };
    decrypted.zeroize();
    let (inner, xml_at) = read_inner_header(&plain)?;
    let xml = plain[xml_at..].to_vec();
    plain.zeroize();
    parse_xml(&xml, inner.stream_id, &inner.stream_key)
}

fn decrypt_blocks_payload(
    blocks: &[u8],
    cipher_key: &[u8; 32],
    header: &Header,
) -> Result<Vec<u8>, Error> {
    if header.cipher == AES_UUID {
        if header.iv.len() != 16 {
            return Err(Error::InvalidInput);
        }
        let mut iv = [0u8; 16];
        iv.copy_from_slice(&header.iv);
        let padded =
            aes256_cbc_decrypt(cipher_key, &iv, blocks).map_err(|_| Error::WrongPassword)?;
        pkcs7_unpad(&padded).map_err(|_| Error::WrongPassword)
    } else if header.cipher == CHACHA_UUID {
        if header.iv.len() != 12 {
            return Err(Error::InvalidInput);
        }
        let mut nonce = [0u8; 12];
        nonce.copy_from_slice(&header.iv);
        let mut data = blocks.to_vec();
        chacha20_apply(cipher_key, &nonce, &mut data);
        Ok(data)
    } else {
        Err(Error::InvalidInput)
    }
}

fn read_header(bytes: &[u8], v4: bool) -> Result<Header, Error> {
    let mut header = Header {
        cipher: [0u8; 16],
        compression: 0,
        master_seed: [0u8; 32],
        iv: Vec::new(),
        transform_seed: Vec::new(),
        transform_rounds: 0,
        stream_key: Vec::new(),
        stream_start: Vec::new(),
        stream_id: 2,
        kdf_uuid: AES_KDF,
        kdf_salt: Vec::new(),
        kdf_rounds: 0,
        argon_iters: 1,
        argon_mem: 8 * 1024,
        argon_par: 1,
        argon_ver: 0x13,
        header_end: 0,
    };
    let mut offset = 12;
    loop {
        let id = *bytes.get(offset).ok_or(Error::InvalidInput)?;
        offset += 1;
        let size = if v4 {
            let raw = bytes.get(offset..offset + 4).ok_or(Error::InvalidInput)?;
            offset += 4;
            u32::from_le_bytes(raw.try_into().unwrap()) as usize
        } else {
            let raw = bytes.get(offset..offset + 2).ok_or(Error::InvalidInput)?;
            offset += 2;
            u16::from_le_bytes(raw.try_into().unwrap()) as usize
        };
        let value = bytes
            .get(offset..offset + size)
            .ok_or(Error::InvalidInput)?;
        offset += size;
        match id {
            0 => {
                header.header_end = offset;
                break;
            }
            2 if value.len() == 16 => header.cipher.copy_from_slice(value),
            3 if value.len() == 4 => {
                header.compression = u32::from_le_bytes(value.try_into().unwrap())
            }
            4 if value.len() == 32 => header.master_seed.copy_from_slice(value),
            5 => header.transform_seed = value.to_vec(),
            6 if value.len() == 8 => {
                header.transform_rounds = u64::from_le_bytes(value.try_into().unwrap())
            }
            7 => header.iv = value.to_vec(),
            8 => header.stream_key = value.to_vec(),
            9 => header.stream_start = value.to_vec(),
            10 if value.len() == 4 => {
                header.stream_id = u32::from_le_bytes(value.try_into().unwrap())
            }
            11 => read_kdf_params(value, &mut header)?,
            _ => {}
        }
        if offset > bytes.len() {
            return Err(Error::InvalidInput);
        }
    }
    Ok(header)
}

fn read_kdf_params(bytes: &[u8], header: &mut Header) -> Result<(), Error> {
    if bytes.len() < 3 {
        return Err(Error::InvalidInput);
    }
    let mut offset = 2;
    while offset < bytes.len() {
        let kind = bytes[offset];
        offset += 1;
        if kind == 0 {
            break;
        }
        let key_len = read_i32(bytes, offset)? as usize;
        offset += 4;
        let key = std::str::from_utf8(
            bytes
                .get(offset..offset + key_len)
                .ok_or(Error::InvalidInput)?,
        )
        .map_err(|_| Error::InvalidInput)?;
        offset += key_len;
        let val_len = read_i32(bytes, offset)? as usize;
        offset += 4;
        let value = bytes
            .get(offset..offset + val_len)
            .ok_or(Error::InvalidInput)?;
        offset += val_len;
        match key {
            "$UUID" if value.len() == 16 => header.kdf_uuid.copy_from_slice(value),
            "S" => header.kdf_salt = value.to_vec(),
            "R" if value.len() == 8 => {
                header.kdf_rounds = u64::from_le_bytes(value.try_into().unwrap())
            }
            "I" if value.len() == 8 => {
                header.argon_iters = u64::from_le_bytes(value.try_into().unwrap())
            }
            "M" if value.len() == 8 => {
                header.argon_mem = u64::from_le_bytes(value.try_into().unwrap())
            }
            "P" if value.len() == 4 => {
                header.argon_par = u32::from_le_bytes(value.try_into().unwrap())
            }
            "V" if value.len() == 4 => {
                header.argon_ver = u32::from_le_bytes(value.try_into().unwrap())
            }
            _ => {}
        }
    }
    if header.kdf_uuid == AES_KDF {
        header.transform_seed = header.kdf_salt.clone();
        header.transform_rounds = header.kdf_rounds;
    }
    Ok(())
}

fn read_i32(bytes: &[u8], offset: usize) -> Result<i32, Error> {
    let raw = bytes.get(offset..offset + 4).ok_or(Error::InvalidInput)?;
    Ok(i32::from_le_bytes(raw.try_into().unwrap()))
}

fn composite_key(password: &str, keyfile: Option<&[u8]>) -> Result<Vec<u8>, Error> {
    let mut parts = Vec::new();
    if !password.is_empty() {
        parts.extend_from_slice(&sha256(password.as_bytes()));
    }
    if let Some(keyfile) = keyfile {
        parts.extend_from_slice(&keyfile_key(keyfile)?);
    }
    if parts.is_empty() {
        return Err(Error::WrongPassword);
    }
    Ok(sha256(&parts).to_vec())
}

fn keyfile_key(bytes: &[u8]) -> Result<[u8; 32], Error> {
    if bytes.len() == 32 {
        let mut out = [0u8; 32];
        out.copy_from_slice(bytes);
        return Ok(out);
    }
    if let Ok(text) = std::str::from_utf8(bytes) {
        let trimmed: String = text.chars().filter(|c| !c.is_whitespace()).collect();
        if trimmed.len() == 64 {
            if let Some(decoded) = hex_decode(&trimmed) {
                if decoded.len() == 32 {
                    let mut out = [0u8; 32];
                    out.copy_from_slice(&decoded);
                    return Ok(out);
                }
            }
        }
        if let Some(data) = xml_keyfile_data(text) {
            return Ok(data);
        }
    }
    Ok(sha256(bytes))
}

fn xml_keyfile_data(text: &str) -> Option<[u8; 32]> {
    let lower = text.to_ascii_lowercase();
    let start = lower.find("<data")?;
    let tag_end = lower[start..].find('>')? + start;
    let end = lower[tag_end..].find("</data>")? + tag_end;
    let body: String = text[tag_end + 1..end]
        .chars()
        .filter(|c| !c.is_whitespace())
        .collect();
    if body.len() == 64 {
        let decoded = hex_decode(&body)?;
        if decoded.len() == 32 {
            let mut out = [0u8; 32];
            out.copy_from_slice(&decoded);
            return Some(out);
        }
    }
    let decoded = STANDARD.decode(body).ok()?;
    if decoded.len() == 32 {
        let mut out = [0u8; 32];
        out.copy_from_slice(&decoded);
        Some(out)
    } else if !decoded.is_empty() {
        Some(sha256(&decoded))
    } else {
        None
    }
}

fn aes_kdf(composite: &[u8], seed: &[u8], rounds: u64) -> Result<Vec<u8>, Error> {
    if seed.len() != 32 || composite.len() != 32 || rounds == 0 || rounds > 100_000_000 {
        return Err(Error::InvalidInput);
    }
    let mut key = [0u8; 32];
    key.copy_from_slice(seed);
    let mut block = [0u8; 32];
    block.copy_from_slice(composite);
    for _ in 0..rounds {
        let mut left = [0u8; 16];
        let mut right = [0u8; 16];
        left.copy_from_slice(&block[..16]);
        right.copy_from_slice(&block[16..]);
        aes256_ecb_encrypt_block(&key, &mut left);
        aes256_ecb_encrypt_block(&key, &mut right);
        block[..16].copy_from_slice(&left);
        block[16..].copy_from_slice(&right);
    }
    let out = sha256(&block).to_vec();
    block.zeroize();
    key.zeroize();
    Ok(out)
}

fn transform_v4(composite: &[u8], header: &Header) -> Result<Vec<u8>, Error> {
    if header.kdf_uuid == AES_KDF {
        return aes_kdf(composite, &header.transform_seed, header.transform_rounds);
    }
    let algorithm = if header.kdf_uuid == ARGON2D {
        Algorithm::Argon2d
    } else if header.kdf_uuid == ARGON2ID {
        Algorithm::Argon2id
    } else {
        return Err(Error::InvalidInput);
    };
    if header.argon_mem < 8 * 1024 || header.argon_mem > MAX_ARGON_MEM {
        return Err(Error::InvalidInput);
    }
    if header.argon_iters == 0
        || header.argon_iters > 64
        || header.argon_par == 0
        || header.argon_par > 16
    {
        return Err(Error::InvalidInput);
    }
    let version = if header.argon_ver == 0x10 {
        Version::V0x10
    } else {
        Version::V0x13
    };
    let m_kib = (header.argon_mem / 1024) as u32;
    let params = Params::new(m_kib, header.argon_iters as u32, header.argon_par, Some(32))
        .map_err(|_| Error::InvalidInput)?;
    let argon = Argon2::new(algorithm, version, params);
    let mut out = [0u8; 32];
    argon
        .hash_password_into(composite, &header.kdf_salt, &mut out)
        .map_err(|_| Error::InvalidInput)?;
    Ok(out.to_vec())
}

fn sha256_concat(left: &[u8], right: &[u8]) -> [u8; 32] {
    let mut data = Vec::with_capacity(left.len() + right.len());
    data.extend_from_slice(left);
    data.extend_from_slice(right);
    let out = sha256(&data);
    data.zeroize();
    out
}

fn sha512_concat(left: &[u8], right: &[u8]) -> [u8; 64] {
    let mut data = Vec::with_capacity(left.len() + right.len());
    data.extend_from_slice(left);
    data.extend_from_slice(right);
    sha512(&data)
}

fn sha512_concat3(a: &[u8], b: &[u8], c: &[u8]) -> [u8; 64] {
    let mut data = Vec::new();
    data.extend_from_slice(a);
    data.extend_from_slice(b);
    data.extend_from_slice(c);
    sha512(&data)
}

fn read_hashed_blocks(bytes: &[u8]) -> Result<Vec<u8>, Error> {
    let mut offset = 0;
    let mut out = Vec::new();
    loop {
        if offset + 40 > bytes.len() {
            return Err(Error::WrongPassword);
        }
        let _index = u32::from_le_bytes(bytes[offset..offset + 4].try_into().unwrap());
        let hash = &bytes[offset + 4..offset + 36];
        let size = i32::from_le_bytes(bytes[offset + 36..offset + 40].try_into().unwrap());
        offset += 40;
        if size == 0 {
            break;
        }
        if size < 0 {
            return Err(Error::InvalidInput);
        }
        let size = size as usize;
        let data = bytes
            .get(offset..offset + size)
            .ok_or(Error::InvalidInput)?;
        if !constant_eq(&sha256(data), hash) {
            return Err(Error::WrongPassword);
        }
        out.extend_from_slice(data);
        offset += size;
        if out.len() > MAX_XML {
            return Err(Error::TooLarge);
        }
    }
    Ok(out)
}

fn read_hmac_blocks(bytes: &[u8], hmac_base: &[u8; 64]) -> Result<Vec<u8>, Error> {
    let mut offset = 0;
    let mut index = 0u64;
    let mut out = Vec::new();
    loop {
        if offset + 36 > bytes.len() {
            return Err(Error::WrongPassword);
        }
        let stored = &bytes[offset..offset + 32];
        let size = i32::from_le_bytes(bytes[offset + 32..offset + 36].try_into().unwrap());
        offset += 36;
        if size < 0 {
            return Err(Error::InvalidInput);
        }
        let size = size as usize;
        let data = bytes
            .get(offset..offset + size)
            .ok_or(Error::WrongPassword)?;
        let mut key_src = Vec::new();
        key_src.extend_from_slice(&index.to_le_bytes());
        key_src.extend_from_slice(hmac_base);
        let block_key = sha512(&key_src);
        let mut mac_input = Vec::new();
        mac_input.extend_from_slice(&index.to_le_bytes());
        mac_input.extend_from_slice(&(size as i32).to_le_bytes());
        mac_input.extend_from_slice(data);
        if !constant_eq(&hmac_sha256(&block_key, &mac_input), stored) {
            return Err(Error::WrongPassword);
        }
        if size == 0 {
            break;
        }
        out.extend_from_slice(data);
        offset += size;
        index += 1;
        if out.len() > MAX_XML {
            return Err(Error::TooLarge);
        }
    }
    Ok(out)
}

struct InnerHeader {
    stream_id: u32,
    stream_key: Vec<u8>,
}

fn read_inner_header(bytes: &[u8]) -> Result<(InnerHeader, usize), Error> {
    let mut offset = 0;
    let mut inner = InnerHeader {
        stream_id: 3,
        stream_key: Vec::new(),
    };
    loop {
        let id = *bytes.get(offset).ok_or(Error::InvalidInput)?;
        offset += 1;
        let size = read_i32(bytes, offset)? as usize;
        offset += 4;
        let value = bytes
            .get(offset..offset + size)
            .ok_or(Error::InvalidInput)?;
        offset += size;
        match id {
            0 => return Ok((inner, offset)),
            1 if value.len() == 4 => {
                inner.stream_id = u32::from_le_bytes(value.try_into().unwrap())
            }
            2 => inner.stream_key = value.to_vec(),
            _ => {}
        }
    }
}

fn parse_xml(xml: &[u8], stream_id: u32, stream_key: &[u8]) -> Result<ParsedImport, Error> {
    let text = std::str::from_utf8(xml).map_err(|_| Error::InvalidInput)?;
    let mut stream = InnerStream::new(stream_id, stream_key)?;
    let entries = collect_entries(text, &mut stream)?;
    let mut parsed = empty_parsed(ImportSource::KeePass);
    for entry in entries {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        if entry.title.is_empty()
            && entry.username.is_empty()
            && entry.password.is_empty()
            && entry.url.is_empty()
        {
            parsed.skipped += 1;
            continue;
        }
        push_login(
            &mut parsed,
            entry.title,
            entry.username,
            entry.password,
            entry.url,
            entry.notes,
            entry.totp,
        );
    }
    Ok(parsed)
}

struct EntryFields {
    title: String,
    username: String,
    password: String,
    url: String,
    notes: String,
    totp: String,
}

struct InnerStream {
    id: u32,
    key: [u8; 32],
    nonce_salsa: [u8; 8],
    nonce_chacha: [u8; 12],
    offset: usize,
    buf: Vec<u8>,
}

impl InnerStream {
    fn new(id: u32, key: &[u8]) -> Result<Self, Error> {
        let mut stream = Self {
            id,
            key: [0u8; 32],
            nonce_salsa: [0xE8, 0x30, 0x09, 0x4B, 0x97, 0x20, 0x5D, 0x2A],
            nonce_chacha: [0u8; 12],
            offset: 0,
            buf: Vec::new(),
        };
        if id == 2 {
            stream.key = sha256(key);
        } else if id == 3 {
            let hash = sha512(key);
            stream.key.copy_from_slice(&hash[..32]);
            stream.nonce_chacha.copy_from_slice(&hash[32..44]);
        }
        Ok(stream)
    }

    fn apply(&mut self, data: &mut [u8]) {
        if self.id != 2 && self.id != 3 {
            return;
        }
        self.ensure(self.offset + data.len());
        for (i, byte) in data.iter_mut().enumerate() {
            *byte ^= self.buf[self.offset + i];
        }
        self.offset += data.len();
    }

    fn ensure(&mut self, needed: usize) {
        if self.buf.len() >= needed {
            return;
        }
        let mut next = needed.next_multiple_of(64).max(64);
        if next < 4096 {
            next = 4096;
        }
        self.buf.resize(next, 0);
        if self.id == 2 {
            salsa20_apply(&self.key, &self.nonce_salsa, &mut self.buf);
        } else {
            chacha20_apply(&self.key, &self.nonce_chacha, &mut self.buf);
        }
    }
}

fn collect_entries(xml: &str, stream: &mut InnerStream) -> Result<Vec<EntryFields>, Error> {
    let mut entries = Vec::new();
    let mut stack: Vec<String> = Vec::new();
    let mut recycle_depth: Option<usize> = None;
    let mut current: Option<EntryFields> = None;
    let mut current_key = String::new();
    let mut in_value = false;
    let mut value_protected = false;
    let mut chars = xml.chars().peekable();
    let mut text = String::new();
    while let Some(ch) = chars.next() {
        if ch == '<' {
            let captured = text.clone();
            let mut tag = String::new();
            for next in chars.by_ref() {
                if next == '>' {
                    break;
                }
                tag.push(next);
            }
            text = captured;
            if tag.starts_with('?') || tag.starts_with('!') {
                continue;
            }
            let closing = tag.starts_with('/');
            let raw = tag.trim_start_matches('/').trim();
            let name = raw
                .split(|c: char| c.is_whitespace() || c == '/')
                .next()
                .unwrap_or("")
                .to_string();
            if closing {
                if name == "Value" && in_value {
                    if let Some(entry) = current.as_mut() {
                        let mut value = decode_xml(&text);
                        if value_protected {
                            let mut decoded = STANDARD.decode(value.trim()).unwrap_or_default();
                            stream.apply(&mut decoded);
                            value = String::from_utf8_lossy(&decoded).into_owned();
                            decoded.zeroize();
                        }
                        assign_field(entry, &current_key, value);
                    }
                    in_value = false;
                    text.clear();
                } else if name == "Entry" {
                    if recycle_depth.is_none() {
                        if let Some(entry) = current.take() {
                            entries.push(entry);
                        }
                    } else {
                        current = None;
                    }
                } else if name == "Group" {
                    if recycle_depth == Some(stack.len()) {
                        recycle_depth = None;
                    }
                    stack.pop();
                } else if name == "Name" && stack.last().map(String::as_str) == Some("Group") {
                    if text.trim() == "Recycle Bin" {
                        recycle_depth = Some(stack.len());
                    }
                    text.clear();
                } else if name == "Key" {
                    current_key = decode_xml(text.trim());
                    text.clear();
                }
                if name != "Value" && name != "Key" && name != "Name" {
                    text.clear();
                }
            } else if !raw.ends_with('/') {
                if name == "Group" {
                    stack.push(name.clone());
                } else if name == "Entry" {
                    current = Some(EntryFields {
                        title: String::new(),
                        username: String::new(),
                        password: String::new(),
                        url: String::new(),
                        notes: String::new(),
                        totp: String::new(),
                    });
                } else if name == "Value" {
                    in_value = true;
                    value_protected =
                        raw.contains("Protected=\"True\"") || raw.contains("Protected='True'");
                    text.clear();
                } else if name == "Key" || name == "Name" {
                    text.clear();
                }
            }
        } else if in_value
            || matches!(stack.last().map(String::as_str), Some("Group"))
            || current.is_some()
        {
            text.push(ch);
        }
    }
    Ok(entries)
}

fn assign_field(entry: &mut EntryFields, key: &str, value: String) {
    match key {
        "Title" => entry.title = value,
        "UserName" => entry.username = value,
        "Password" => entry.password = value,
        "URL" => entry.url = value,
        "Notes" => entry.notes = value,
        "otp" | "TimeOtp-Secret-Base32" | "TOTP Seed" | "TOTP" => {
            if entry.totp.is_empty() {
                entry.totp = value;
            }
        }
        _ => {}
    }
}

fn decode_xml(text: &str) -> String {
    text.replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&apos;", "'")
        .replace("&amp;", "&")
}

#[cfg(test)]
pub(crate) fn write_kdbx(
    xml: &str,
    password: &str,
    keyfile: Option<&[u8]>,
    v4: bool,
    argon: bool,
    chacha: bool,
) -> Vec<u8> {
    let master_seed = [3u8; 32];
    let transform_seed = [4u8; 32];
    let stream_key = if v4 { vec![5u8; 64] } else { vec![5u8; 32] };
    let stream_id = if v4 { 3u32 } else { 2u32 };
    let mut stream = InnerStream::new(stream_id, &stream_key).unwrap();
    let protected_xml = protect_xml(xml, &mut stream);
    let mut payload = protected_xml.into_bytes();
    if v4 {
        let mut inner = Vec::new();
        inner.push(1);
        inner.extend_from_slice(&4i32.to_le_bytes());
        inner.extend_from_slice(&stream_id.to_le_bytes());
        inner.push(2);
        inner.extend_from_slice(&(stream_key.len() as i32).to_le_bytes());
        inner.extend_from_slice(&stream_key);
        inner.push(0);
        inner.extend_from_slice(&0i32.to_le_bytes());
        inner.extend_from_slice(&payload);
        payload = inner;
    }
    let compressed = {
        use flate2::write::GzEncoder;
        use flate2::Compression;
        use std::io::Write;
        let mut encoder = GzEncoder::new(Vec::new(), Compression::default());
        encoder.write_all(&payload).unwrap();
        encoder.finish().unwrap()
    };

    let composite = composite_key(password, keyfile).unwrap();
    let rounds = 8u64;
    let transformed = if v4 && argon {
        let header = Header {
            cipher: AES_UUID,
            compression: 1,
            master_seed,
            iv: vec![6u8; 16],
            transform_seed: transform_seed.to_vec(),
            transform_rounds: rounds,
            stream_key: stream_key.clone(),
            stream_start: vec![7u8; 32],
            stream_id,
            kdf_uuid: ARGON2ID,
            kdf_salt: vec![8u8; 32],
            kdf_rounds: rounds,
            argon_iters: 1,
            argon_mem: 8 * 1024,
            argon_par: 1,
            argon_ver: 0x13,
            header_end: 0,
        };
        transform_v4(&composite, &header).unwrap()
    } else {
        aes_kdf(&composite, &transform_seed, rounds).unwrap()
    };
    let cipher_key = sha256_concat(&master_seed, &transformed);

    if !v4 {
        let start = [7u8; 32];
        let mut body = start.to_vec();
        body.extend_from_slice(&write_hashed_blocks(&compressed));
        let padded = pkcs7_pad(&body);
        let iv = [6u8; 16];
        let cipher = aes256_cbc_encrypt(&cipher_key, &iv, &padded);
        let mut file = Vec::new();
        file.extend_from_slice(&SIG1);
        file.extend_from_slice(&SIG2);
        file.extend_from_slice(&1u16.to_le_bytes());
        file.extend_from_slice(&3u16.to_le_bytes());
        write_header_field_v3(&mut file, 2, &AES_UUID);
        write_header_field_v3(&mut file, 3, &1u32.to_le_bytes());
        write_header_field_v3(&mut file, 4, &master_seed);
        write_header_field_v3(&mut file, 5, &transform_seed);
        write_header_field_v3(&mut file, 6, &rounds.to_le_bytes());
        write_header_field_v3(&mut file, 7, &iv);
        write_header_field_v3(&mut file, 8, &stream_key);
        write_header_field_v3(&mut file, 9, &start);
        write_header_field_v3(&mut file, 10, &2u32.to_le_bytes());
        write_header_field_v3(&mut file, 0, b"\r\n\r\n");
        file.extend_from_slice(&cipher);
        return file;
    }

    let iv = if chacha { vec![6u8; 12] } else { vec![6u8; 16] };
    let cipher_id = if chacha { CHACHA_UUID } else { AES_UUID };
    let encrypted = if chacha {
        let mut data = compressed.clone();
        let mut nonce = [0u8; 12];
        nonce.copy_from_slice(&iv);
        chacha20_apply(&cipher_key, &nonce, &mut data);
        data
    } else {
        let padded = pkcs7_pad(&compressed);
        let mut iv_arr = [0u8; 16];
        iv_arr.copy_from_slice(&iv);
        aes256_cbc_encrypt(&cipher_key, &iv_arr, &padded)
    };
    let mut file = Vec::new();
    file.extend_from_slice(&SIG1);
    file.extend_from_slice(&SIG2);
    file.extend_from_slice(&1u16.to_le_bytes());
    file.extend_from_slice(&4u16.to_le_bytes());
    write_header_field_v4(&mut file, 2, &cipher_id);
    write_header_field_v4(&mut file, 3, &1u32.to_le_bytes());
    write_header_field_v4(&mut file, 4, &master_seed);
    write_header_field_v4(&mut file, 7, &iv);
    let kdf = if argon {
        write_variant_map_argon()
    } else {
        write_variant_map_aes(&transform_seed, rounds)
    };
    write_header_field_v4(&mut file, 11, &kdf);
    write_header_field_v4(&mut file, 0, b"\r\n\r\n");
    let header_end = file.len();
    file.extend_from_slice(&sha256(&file[..header_end]));
    let hmac_base = sha512_concat3(&master_seed, &transformed, &[0x01]);
    let header_hmac_key = sha512_concat(&[0xffu8; 8], &hmac_base);
    file.extend_from_slice(&hmac_sha256(&header_hmac_key, &file[..header_end]));
    file.extend_from_slice(&write_hmac_blocks(&encrypted, &hmac_base));
    file
}

#[cfg(test)]
fn protect_xml(xml: &str, stream: &mut InnerStream) -> String {
    // Protect Password values marked with PROTECT(...)
    let mut out = String::new();
    let mut rest = xml;
    while let Some(start) = rest.find("PROTECT(") {
        out.push_str(&rest[..start]);
        rest = &rest[start + 8..];
        let end = rest.find(')').unwrap();
        let mut bytes = rest.as_bytes()[..end].to_vec();
        stream.apply(&mut bytes);
        out.push_str(&STANDARD.encode(bytes));
        rest = &rest[end + 1..];
    }
    out.push_str(rest);
    out
}

#[cfg(test)]
fn write_header_field_v3(out: &mut Vec<u8>, id: u8, value: &[u8]) {
    out.push(id);
    out.extend_from_slice(&(value.len() as u16).to_le_bytes());
    out.extend_from_slice(value);
}

#[cfg(test)]
fn write_header_field_v4(out: &mut Vec<u8>, id: u8, value: &[u8]) {
    out.push(id);
    out.extend_from_slice(&(value.len() as u32).to_le_bytes());
    out.extend_from_slice(value);
}

#[cfg(test)]
fn write_hashed_blocks(data: &[u8]) -> Vec<u8> {
    let mut out = Vec::new();
    out.extend_from_slice(&0u32.to_le_bytes());
    out.extend_from_slice(&sha256(data));
    out.extend_from_slice(&(data.len() as i32).to_le_bytes());
    out.extend_from_slice(data);
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&[0u8; 32]);
    out.extend_from_slice(&0i32.to_le_bytes());
    out
}

#[cfg(test)]
fn write_hmac_blocks(data: &[u8], hmac_base: &[u8; 64]) -> Vec<u8> {
    let mut out = Vec::new();
    let mut write_block = |index: u64, block: &[u8]| {
        let mut key_src = Vec::new();
        key_src.extend_from_slice(&index.to_le_bytes());
        key_src.extend_from_slice(hmac_base);
        let block_key = sha512(&key_src);
        let mut mac_input = Vec::new();
        mac_input.extend_from_slice(&index.to_le_bytes());
        mac_input.extend_from_slice(&(block.len() as i32).to_le_bytes());
        mac_input.extend_from_slice(block);
        out.extend_from_slice(&hmac_sha256(&block_key, &mac_input));
        out.extend_from_slice(&(block.len() as i32).to_le_bytes());
        out.extend_from_slice(block);
    };
    write_block(0, data);
    write_block(1, &[]);
    out
}

#[cfg(test)]
fn write_variant_map_aes(seed: &[u8], rounds: u64) -> Vec<u8> {
    let mut out = vec![0x00, 0x01];
    write_vd(&mut out, 0x42, b"$UUID", &AES_KDF);
    write_vd(&mut out, 0x42, b"S", seed);
    write_vd(&mut out, 0x05, b"R", &rounds.to_le_bytes());
    out.push(0);
    out
}

#[cfg(test)]
fn write_variant_map_argon() -> Vec<u8> {
    let mut out = vec![0x00, 0x01];
    write_vd(&mut out, 0x42, b"$UUID", &ARGON2ID);
    write_vd(&mut out, 0x42, b"S", &[8u8; 32]);
    write_vd(&mut out, 0x05, b"I", &1u64.to_le_bytes());
    write_vd(&mut out, 0x05, b"M", &(8u64 * 1024).to_le_bytes());
    write_vd(&mut out, 0x04, b"P", &1u32.to_le_bytes());
    write_vd(&mut out, 0x04, b"V", &0x13u32.to_le_bytes());
    out.push(0);
    out
}

#[cfg(test)]
fn write_vd(out: &mut Vec<u8>, kind: u8, key: &[u8], value: &[u8]) {
    out.push(kind);
    out.extend_from_slice(&(key.len() as i32).to_le_bytes());
    out.extend_from_slice(key);
    out.extend_from_slice(&(value.len() as i32).to_le_bytes());
    out.extend_from_slice(value);
}
