//! SQLCipher page decryption in memory. Raw 32-byte keys only.

use zeroize::Zeroize;

use super::super::error::Error;
use super::kcrypto::{
    aes256_cbc_decrypt, hmac_equal, hmac_sha1, hmac_sha512, pbkdf2_sha1, pbkdf2_sha512,
};

const SALT_LEN: usize = 16;
const IV_LEN: usize = 16;
const SQLITE_MAGIC: &[u8] = b"SQLite format 3\0";

#[derive(Clone, Copy)]
pub(crate) struct SqlCipherProfile {
    pub(crate) page_size: usize,
    pub(crate) hmac_sha512: bool,
}

pub(crate) const V3: SqlCipherProfile = SqlCipherProfile {
    page_size: 1024,
    hmac_sha512: false,
};

pub(crate) const V4: SqlCipherProfile = SqlCipherProfile {
    page_size: 4096,
    hmac_sha512: true,
};

impl SqlCipherProfile {
    fn hmac_len(self) -> usize {
        if self.hmac_sha512 {
            64
        } else {
            20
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
}

pub(crate) fn decrypt_raw(db: &[u8], key: &[u8; 32]) -> Result<Vec<u8>, Error> {
    if db.len() < 1024 {
        return Err(Error::InvalidInput);
    }
    let mut last = Error::WrongPassword;
    for profile in [V4, V3] {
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
    if profile.hmac_sha512 {
        pbkdf2_sha512(key, &hmac_salt, 2, &mut hmac_key);
    } else {
        pbkdf2_sha1(key, &hmac_salt, 2, &mut hmac_key);
    }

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
    Ok(out)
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
    let hmac_at = profile.page_size - hmac_len;
    let iv_at = profile.page_size - reserve;
    if iv_at < offset || hmac_at < iv_at + IV_LEN {
        return Err(Error::InvalidInput);
    }
    let mut mac_input = Vec::with_capacity(profile.page_size);
    mac_input.extend_from_slice(&page[offset..hmac_at]);
    mac_input.extend_from_slice(&page_no.to_le_bytes());
    let ok = if profile.hmac_sha512 {
        hmac_equal(&hmac_sha512(hmac_key, &mac_input), &page[hmac_at..])
    } else {
        hmac_equal(&hmac_sha1(hmac_key, &mac_input), &page[hmac_at..])
    };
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
    } else {
        dest[..plain.len()].copy_from_slice(&plain);
    }
    dest[20] = reserve as u8;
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
    if profile.hmac_sha512 {
        pbkdf2_sha512(key, &hmac_salt, 2, &mut hmac_key);
    } else {
        pbkdf2_sha1(key, &hmac_salt, 2, &mut hmac_key);
    }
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
        let hmac_at = profile.page_size - hmac_len;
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
        if profile.hmac_sha512 {
            dest[hmac_at..].copy_from_slice(&hmac_sha512(&hmac_key, &mac_input));
        } else {
            dest[hmac_at..hmac_at + 20].copy_from_slice(&hmac_sha1(&hmac_key, &mac_input));
        }
    }
    hmac_key.zeroize();
    out
}
