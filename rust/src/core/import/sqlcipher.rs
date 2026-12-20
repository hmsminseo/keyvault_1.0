//! SQLCipher page decryption in memory. Raw 32-byte keys only.

use zeroize::Zeroize;

use super::super::error::Error;
use super::kcrypto::{
    aes256_cbc_decrypt, hmac_equal, hmac_sha1, hmac_sha256, hmac_sha512, pbkdf2_sha1,
    pbkdf2_sha256, pbkdf2_sha512,
};

const SALT_LEN: usize = 16;
const IV_LEN: usize = 16;
const SQLITE_MAGIC: &[u8] = b"SQLite format 3\0";

#[derive(Clone, Copy)]
enum HmacAlg {
    Sha1,
    Sha256,
    Sha512,
}

#[derive(Clone, Copy)]
pub(crate) struct SqlCipherProfile {
    pub(crate) page_size: usize,
    hmac: HmacAlg,
}

/// Enpass 6 / `PRAGMA cipher_compatibility = 3`.
pub(crate) const V3: SqlCipherProfile = SqlCipherProfile {
    page_size: 1024,
    hmac: HmacAlg::Sha1,
};

/// SQLCipher 4 defaults.
pub(crate) const V4: SqlCipherProfile = SqlCipherProfile {
    page_size: 4096,
    hmac: HmacAlg::Sha512,
};

const PAGE_4096_SHA256: SqlCipherProfile = SqlCipherProfile {
    page_size: 4096,
    hmac: HmacAlg::Sha256,
};

const PAGE_4096_SHA1: SqlCipherProfile = SqlCipherProfile {
    page_size: 4096,
    hmac: HmacAlg::Sha1,
};

const PAGE_1024_SHA512: SqlCipherProfile = SqlCipherProfile {
    page_size: 1024,
    hmac: HmacAlg::Sha512,
};

impl SqlCipherProfile {
    fn hmac_len(self) -> usize {
        match self.hmac {
            HmacAlg::Sha1 => 20,
            HmacAlg::Sha256 => 32,
            HmacAlg::Sha512 => 64,
        }
    }

    fn reserve(self) -> usize {
        let raw = IV_LEN + self.hmac_len();
        if raw.is_multiple_of(16) {
            raw
        } else {
            ((raw / 16) + 1) * 16
        }
    }

    fn hmac(self, key: &[u8], data: &[u8]) -> Vec<u8> {
        match self.hmac {
            HmacAlg::Sha1 => hmac_sha1(key, data).to_vec(),
            HmacAlg::Sha256 => hmac_sha256(key, data).to_vec(),
            HmacAlg::Sha512 => hmac_sha512(key, data).to_vec(),
        }
    }

    fn derive_hmac_key(self, key: &[u8; 32], hmac_salt: &[u8], out: &mut [u8; 32]) {
        match self.hmac {
            HmacAlg::Sha1 => pbkdf2_sha1(key, hmac_salt, 2, out),
            HmacAlg::Sha256 => pbkdf2_sha256(key, hmac_salt, 2, out),
            HmacAlg::Sha512 => pbkdf2_sha512(key, hmac_salt, 2, out),
        }
    }
}

pub(crate) fn decrypt_raw(db: &[u8], key: &[u8; 32]) -> Result<Vec<u8>, Error> {
    if db.len() < 1024 {
        return Err(Error::InvalidInput);
    }
    let mut last = Error::WrongPassword;
    // Enpass 6 uses SQLCipher v3 first; newer vaults may be v4 or mixed pragmas.
    for profile in [V3, V4, PAGE_4096_SHA256, PAGE_4096_SHA1, PAGE_1024_SHA512] {
        if !db.len().is_multiple_of(profile.page_size) {
            continue;
        }
        match decrypt_with(db, key, profile) {
            Ok(plain) => return Ok(plain),
            Err(err) => last = err,
        }
    }
    Err(last)
}

pub(crate) fn decrypt_with(
    db: &[u8],
    key: &[u8; 32],
    profile: SqlCipherProfile,
) -> Result<Vec<u8>, Error> {
    if db.len() < profile.page_size || !db.len().is_multiple_of(profile.page_size) {
        return Err(Error::InvalidInput);
    }
    let salt = &db[..SALT_LEN];
    let mut hmac_salt = [0u8; SALT_LEN];
    for (i, byte) in salt.iter().enumerate() {
        hmac_salt[i] = byte ^ 0x3a;
    }
    let mut hmac_key = [0u8; 32];
    profile.derive_hmac_key(key, &hmac_salt, &mut hmac_key);

    let pages = db.len() / profile.page_size;
    let mut out = vec![0u8; db.len()];
    for page_no in 1..=pages {
        let start = (page_no - 1) * profile.page_size;
        let page = &db[start..start + profile.page_size];
        decrypt_page(
            page,
            page_no as u32,
            key,
            &hmac_key,
            profile,
            &mut out[start..start + profile.page_size],
        )?;
    }
    hmac_key.zeroize();
    hmac_salt.zeroize();
    if !out.starts_with(SQLITE_MAGIC) {
        out.zeroize();
        return Err(Error::WrongPassword);
    }
    if !header_matches_profile(&out, profile) {
        out.zeroize();
        return Err(Error::WrongPassword);
    }
    Ok(out)
}

fn header_matches_profile(plain: &[u8], profile: SqlCipherProfile) -> bool {
    if plain.len() < 100 {
        return false;
    }
    let page_size = match u16::from_be_bytes([plain[16], plain[17]]) {
        1 => 65536,
        n => n as usize,
    };
    if page_size != profile.page_size {
        return false;
    }
    let reserved = plain[20] as usize;
    let cipher_reserve = profile.reserve();
    // The SQLite header reserved byte is what the b-tree writer used.
    // It must leave room for the SQLCipher IV and HMAC, and for a usable page.
    if reserved == 0 {
        return cipher_reserve < page_size && page_size - cipher_reserve >= 480;
    }
    reserved >= cipher_reserve && reserved < page_size && page_size - reserved >= 480
}

fn decrypt_page(
    page: &[u8],
    page_no: u32,
    key: &[u8; 32],
    hmac_key: &[u8; 32],
    profile: SqlCipherProfile,
    dest: &mut [u8],
) -> Result<(), Error> {
    let reserve = profile.reserve();
    let hmac_len = profile.hmac_len();
    let offset = if page_no == 1 { SALT_LEN } else { 0 };
    let iv_at = profile.page_size - reserve;
    // SQLCipher stores IV, then HMAC, then any AES-block padding.
    let hmac_at = iv_at + IV_LEN;
    if iv_at < offset || hmac_at + hmac_len > profile.page_size {
        return Err(Error::InvalidInput);
    }
    let mut mac_input = Vec::with_capacity(profile.page_size);
    mac_input.extend_from_slice(&page[offset..hmac_at]);
    mac_input.extend_from_slice(&page_no.to_le_bytes());
    let expected = profile.hmac(hmac_key, &mac_input);
    let ok = hmac_equal(&expected, &page[hmac_at..hmac_at + hmac_len]);
    mac_input.zeroize();
    if !ok {
        return Err(Error::WrongPassword);
    }
    let mut iv = [0u8; 16];
    iv.copy_from_slice(&page[iv_at..iv_at + IV_LEN]);
    let cipher = &page[offset..iv_at];
    let mut plain = aes256_cbc_decrypt(key, &iv, cipher)?;
    dest.fill(0);
    if page_no == 1 {
        dest[..SALT_LEN].copy_from_slice(SQLITE_MAGIC);
        dest[SALT_LEN..SALT_LEN + plain.len()].copy_from_slice(&plain);
        // Keep a reserved-bytes value the decrypted header already stored.
        // Only fill it in when the writer left the byte at zero.
        if dest[20] == 0 {
            dest[20] = reserve as u8;
        }
    } else {
        dest[..plain.len()].copy_from_slice(&plain);
    }
    plain.zeroize();
    iv.zeroize();
    Ok(())
}

#[cfg(test)]
pub(crate) fn encrypt_raw(
    plain: &[u8],
    key: &[u8; 32],
    salt: [u8; 16],
    profile: SqlCipherProfile,
) -> Vec<u8> {
    use super::kcrypto::aes256_cbc_encrypt;
    assert!(plain.len().is_multiple_of(profile.page_size));
    let mut hmac_salt = [0u8; SALT_LEN];
    for (i, byte) in salt.iter().enumerate() {
        hmac_salt[i] = byte ^ 0x3a;
    }
    let mut hmac_key = [0u8; 32];
    profile.derive_hmac_key(key, &hmac_salt, &mut hmac_key);
    let reserve = profile.reserve();
    let hmac_len = profile.hmac_len();
    let pages = plain.len() / profile.page_size;
    let mut out = vec![0u8; plain.len()];
    for page_no in 1..=pages {
        let start = (page_no - 1) * profile.page_size;
        let page = &plain[start..start + profile.page_size];
        let dest = &mut out[start..start + profile.page_size];
        let offset = if page_no == 1 { SALT_LEN } else { 0 };
        let iv_at = profile.page_size - reserve;
        let hmac_at = iv_at + IV_LEN;
        let mut iv = [0u8; 16];
        for (i, byte) in iv.iter_mut().enumerate() {
            *byte = (page_no as u8).wrapping_mul(17).wrapping_add(i as u8);
        }
        let cipher = aes256_cbc_encrypt(key, &iv, &page[offset..iv_at]);
        if page_no == 1 {
            dest[..SALT_LEN].copy_from_slice(&salt);
        }
        dest[offset..iv_at].copy_from_slice(&cipher);
        dest[iv_at..iv_at + IV_LEN].copy_from_slice(&iv);
        let mut mac_input = Vec::new();
        mac_input.extend_from_slice(&dest[offset..hmac_at]);
        mac_input.extend_from_slice(&(page_no as u32).to_le_bytes());
        let mac = profile.hmac(&hmac_key, &mac_input);
        dest[hmac_at..hmac_at + hmac_len].copy_from_slice(&mac);
    }
    hmac_key.zeroize();
    out
}
