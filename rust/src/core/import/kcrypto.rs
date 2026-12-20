//! Shared primitives for opening other managers' encrypted exports.
//! Everything stays in memory. Keys and plaintext are wiped by the caller.

use aes::cipher::{BlockCipherDecrypt, BlockCipherEncrypt, KeyInit as AesKeyInit};
use aes::Aes256;
use aes_gcm::aead::{Aead, Payload};
use aes_gcm::Aes256Gcm;
use hmac::{Hmac, KeyInit as HmacKeyInit, Mac};
use sha1_hmac::Sha1;
use sha2::{Digest, Sha256, Sha512};
use subtle::ConstantTimeEq;
use zeroize::Zeroize;

use super::super::error::Error;

pub(crate) fn sha256(data: &[u8]) -> [u8; 32] {
    Sha256::digest(data).into()
}

pub(crate) fn sha512(data: &[u8]) -> [u8; 64] {
    Sha512::digest(data).into()
}

pub(crate) fn hmac_sha1(key: &[u8], data: &[u8]) -> [u8; 20] {
    let mut mac =
        <Hmac<Sha1> as HmacKeyInit>::new_from_slice(key).expect("HMAC accepts any key length");
    mac.update(data);
    mac.finalize().into_bytes().into()
}

pub(crate) fn hmac_sha256(key: &[u8], data: &[u8]) -> [u8; 32] {
    let mut mac =
        <Hmac<Sha256> as HmacKeyInit>::new_from_slice(key).expect("HMAC accepts any key length");
    mac.update(data);
    mac.finalize().into_bytes().into()
}

pub(crate) fn hmac_sha512(key: &[u8], data: &[u8]) -> [u8; 64] {
    let mut mac =
        <Hmac<Sha512> as HmacKeyInit>::new_from_slice(key).expect("HMAC accepts any key length");
    mac.update(data);
    mac.finalize().into_bytes().into()
}

pub(crate) fn hmac_equal(left: &[u8], right: &[u8]) -> bool {
    left.len() == right.len() && bool::from(left.ct_eq(right))
}

pub(crate) fn pbkdf2_sha1(password: &[u8], salt: &[u8], rounds: u32, out: &mut [u8]) {
    pbkdf2::pbkdf2_hmac::<Sha1>(password, salt, rounds, out);
}

pub(crate) fn pbkdf2_sha256(password: &[u8], salt: &[u8], rounds: u32, out: &mut [u8]) {
    pbkdf2::pbkdf2_hmac::<Sha256>(password, salt, rounds, out);
}

pub(crate) fn pbkdf2_sha512(password: &[u8], salt: &[u8], rounds: u32, out: &mut [u8]) {
    pbkdf2::pbkdf2_hmac::<Sha512>(password, salt, rounds, out);
}

/// HKDF-Expand only. Bitwarden stretches an already-derived master key this way.
pub(crate) fn hkdf_expand_sha256(prk: &[u8], info: &[u8], out: &mut [u8]) -> Result<(), Error> {
    let hkdf = hkdf::Hkdf::<Sha256>::from_prk(prk).map_err(|_| Error::InvalidInput)?;
    hkdf.expand(info, out).map_err(|_| Error::InvalidInput)
}

pub(crate) fn aes256_cbc_decrypt(
    key: &[u8; 32],
    iv: &[u8; 16],
    data: &[u8],
) -> Result<Vec<u8>, Error> {
    if data.is_empty() || !data.len().is_multiple_of(16) {
        return Err(Error::InvalidInput);
    }
    let cipher = Aes256::new_from_slice(key).map_err(|_| Error::InvalidInput)?;
    let mut out = data.to_vec();
    let mut prev = *iv;
    for chunk in out.chunks_exact_mut(16) {
        let mut block = [0u8; 16];
        block.copy_from_slice(chunk);
        cipher.decrypt_block((&mut block).into());
        for i in 0..16 {
            block[i] ^= prev[i];
        }
        prev.copy_from_slice(chunk);
        chunk.copy_from_slice(&block);
        block.zeroize();
    }
    prev.zeroize();
    Ok(out)
}

#[cfg(test)]
pub(crate) fn aes256_cbc_encrypt(key: &[u8; 32], iv: &[u8; 16], data: &[u8]) -> Vec<u8> {
    let cipher = Aes256::new_from_slice(key).expect("AES-256 key");
    let mut out = data.to_vec();
    let mut prev = *iv;
    for chunk in out.chunks_exact_mut(16) {
        for i in 0..16 {
            chunk[i] ^= prev[i];
        }
        let mut block = [0u8; 16];
        block.copy_from_slice(chunk);
        cipher.encrypt_block((&mut block).into());
        chunk.copy_from_slice(&block);
        prev.copy_from_slice(&block);
        block.zeroize();
    }
    prev.zeroize();
    out
}

#[cfg(test)]
pub(crate) fn pkcs7_pad(data: &[u8]) -> Vec<u8> {
    let pad = 16 - (data.len() % 16);
    let mut out = data.to_vec();
    out.extend(std::iter::repeat_n(pad as u8, pad));
    out
}

pub(crate) fn pkcs7_unpad(data: &[u8]) -> Result<Vec<u8>, Error> {
    let Some(&pad) = data.last() else {
        return Err(Error::InvalidInput);
    };
    let pad = pad as usize;
    if pad == 0 || pad > 16 || data.len() < pad {
        return Err(Error::InvalidInput);
    }
    if data[data.len() - pad..]
        .iter()
        .any(|byte| *byte as usize != pad)
    {
        return Err(Error::InvalidInput);
    }
    Ok(data[..data.len() - pad].to_vec())
}

pub(crate) fn aes256_gcm_decrypt(
    key: &[u8],
    nonce: &[u8],
    ciphertext_and_tag: &[u8],
    aad: &[u8],
) -> Result<Vec<u8>, Error> {
    if key.len() != 32 || nonce.len() != 12 {
        return Err(Error::InvalidInput);
    }
    let cipher = Aes256Gcm::new_from_slice(key).map_err(|_| Error::InvalidInput)?;
    let nonce: [u8; 12] = nonce.try_into().map_err(|_| Error::InvalidInput)?;
    cipher
        .decrypt(
            (&nonce).into(),
            Payload {
                msg: ciphertext_and_tag,
                aad,
            },
        )
        .map_err(|_| Error::WrongPassword)
}

pub(crate) fn aes256_ecb_encrypt_block(key: &[u8; 32], block: &mut [u8; 16]) {
    let cipher = Aes256::new_from_slice(key).expect("AES-256 key");
    cipher.encrypt_block(block.into());
}

pub(crate) fn chacha20_apply(key: &[u8; 32], nonce: &[u8; 12], data: &mut [u8]) {
    use chacha20::cipher::{KeyIvInit, StreamCipher};
    let mut cipher = chacha20::ChaCha20::new(key.into(), nonce.into());
    cipher.apply_keystream(data);
}

pub(crate) fn salsa20_apply(key: &[u8; 32], nonce: &[u8; 8], data: &mut [u8]) {
    use salsa20::cipher::{KeyIvInit, StreamCipher};
    let mut cipher = salsa20::Salsa20::new(key.into(), nonce.into());
    cipher.apply_keystream(data);
}

pub(crate) fn gunzip_limited(bytes: &[u8], max: usize) -> Result<Vec<u8>, Error> {
    use std::io::Read;
    let mut decoder = flate2::read::GzDecoder::new(bytes);
    let mut out = Vec::new();
    let mut buf = [0u8; 8192];
    loop {
        let n = decoder.read(&mut buf).map_err(|_| Error::InvalidInput)?;
        if n == 0 {
            break;
        }
        if out.len() + n > max {
            return Err(Error::TooLarge);
        }
        out.extend_from_slice(&buf[..n]);
    }
    Ok(out)
}

pub(crate) fn inflate_limited(bytes: &[u8], max: usize) -> Result<Vec<u8>, Error> {
    use std::io::Read;
    let mut decoder = flate2::read::DeflateDecoder::new(bytes);
    let mut out = Vec::new();
    let mut buf = [0u8; 8192];
    loop {
        let n = decoder.read(&mut buf).map_err(|_| Error::InvalidInput)?;
        if n == 0 {
            break;
        }
        if out.len() + n > max {
            return Err(Error::TooLarge);
        }
        out.extend_from_slice(&buf[..n]);
    }
    Ok(out)
}

pub(crate) fn hex_decode(text: &str) -> Option<Vec<u8>> {
    let text = text.trim();
    if !text.len().is_multiple_of(2) || !text.bytes().all(|b| b.is_ascii_hexdigit()) {
        return None;
    }
    let mut out = Vec::with_capacity(text.len() / 2);
    let bytes = text.as_bytes();
    for i in (0..bytes.len()).step_by(2) {
        let hi = hex_nibble(bytes[i])?;
        let lo = hex_nibble(bytes[i + 1])?;
        out.push((hi << 4) | lo);
    }
    Some(out)
}

fn hex_nibble(byte: u8) -> Option<u8> {
    match byte {
        b'0'..=b'9' => Some(byte - b'0'),
        b'a'..=b'f' => Some(byte - b'a' + 10),
        b'A'..=b'F' => Some(byte - b'A' + 10),
        _ => None,
    }
}

pub(crate) fn constant_eq(left: &[u8], right: &[u8]) -> bool {
    hmac_equal(left, right)
}
