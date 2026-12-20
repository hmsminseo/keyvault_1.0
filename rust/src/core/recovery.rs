//! Emergency recovery key.
//!
//! A recovery key is 32 random bytes. It is shown once as Crockford Base32
//! in groups of four, with a mod-37 check symbol. The vault stores only a
//! wrapped copy of the vault master key. The plaintext key is never logged
//! and never written to disk.

use hkdf::Hkdf;
use sha2::Sha256;
use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

use super::crypto::{self, VaultKey, KEY_LEN};
use super::error::Error;
use super::share::{self, QrMatrix};

const ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";
const CHECK: &[u8; 37] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ*~$=U";
const DATA_CHARS: usize = 52;
const INFO: &[u8] = b"keyvault-recovery-slot-v2";

/// Display form of a recovery key. Dropping it wipes the grouped text.
#[derive(Clone, Zeroize, ZeroizeOnDrop)]
pub(crate) struct RecoveryKey {
    bytes: [u8; KEY_LEN],
    grouped: String,
}

impl RecoveryKey {
    pub(crate) fn generate() -> Result<Self, Error> {
        let mut bytes = [0u8; KEY_LEN];
        crypto::fill_random(&mut bytes)?;
        Self::from_bytes(bytes)
    }

    pub(crate) fn from_bytes(bytes: [u8; KEY_LEN]) -> Result<Self, Error> {
        let grouped = encode_grouped(&bytes);
        Ok(Self { bytes, grouped })
    }

    pub(crate) fn parse(text: &str) -> Result<Self, Error> {
        let bytes = decode_grouped(text)?;
        Self::from_bytes(bytes)
    }

    pub(crate) fn grouped(&self) -> &str {
        &self.grouped
    }

    pub(crate) fn qr(&self) -> Result<QrMatrix, Error> {
        share::qr_matrix(self.grouped.as_bytes())
    }

    pub(crate) fn wrap_kek(&self, vault_id: &str) -> Result<Zeroizing<[u8; KEY_LEN]>, Error> {
        derive_recovery_kek(&self.bytes, vault_id)
    }
}

impl std::fmt::Debug for RecoveryKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("RecoveryKey([redacted])")
    }
}

pub(crate) fn derive_recovery_kek(
    key: &[u8; KEY_LEN],
    vault_id: &str,
) -> Result<Zeroizing<[u8; KEY_LEN]>, Error> {
    let hk = Hkdf::<Sha256>::new(Some(vault_id.as_bytes()), key);
    let mut out = Zeroizing::new([0u8; KEY_LEN]);
    hk.expand(INFO, &mut out[..]).map_err(|_| Error::Damaged)?;
    Ok(out)
}

pub(crate) fn wrap_vmk(
    vmk: &VaultKey,
    recovery: &RecoveryKey,
    vault_id: &str,
) -> Result<([u8; crypto::NONCE_LEN], Vec<u8>), Error> {
    let kek = recovery.wrap_kek(vault_id)?;
    crypto::wrap_key(vmk.as_bytes(), &kek, vault_id)
}

pub(crate) fn unwrap_vmk(
    recovery: &RecoveryKey,
    nonce: &[u8; crypto::NONCE_LEN],
    ciphertext: &[u8],
    vault_id: &str,
) -> Result<VaultKey, Error> {
    let kek = recovery.wrap_kek(vault_id)?;
    crypto::unwrap_key(&kek, nonce, ciphertext, vault_id)
}

fn encode_grouped(bytes: &[u8; KEY_LEN]) -> String {
    let mut chars = encode_crockford(bytes);
    chars.push(check_symbol(bytes) as char);
    let mut grouped = String::with_capacity(chars.len() + chars.len() / 4);
    for (i, ch) in chars.chars().enumerate() {
        if i > 0 && i % 4 == 0 {
            grouped.push('-');
        }
        grouped.push(ch);
    }
    grouped
}

fn decode_grouped(text: &str) -> Result<[u8; KEY_LEN], Error> {
    let mut cleaned = String::new();
    for ch in text.chars() {
        if ch == '-' || ch.is_whitespace() {
            continue;
        }
        cleaned.push(normalize_char(ch)?);
    }
    if cleaned.len() != DATA_CHARS + 1 {
        cleaned.zeroize();
        return Err(Error::InvalidInput);
    }
    let (data, check) = cleaned.split_at(DATA_CHARS);
    let bytes = decode_crockford(data)?;
    let expected = check_symbol(&bytes);
    let given = check.chars().next().ok_or(Error::InvalidInput)?;
    cleaned.zeroize();
    if given != expected as char {
        return Err(Error::InvalidInput);
    }
    Ok(bytes)
}

fn encode_crockford(bytes: &[u8; KEY_LEN]) -> String {
    let mut bits: u32 = 0;
    let mut nbits = 0;
    let mut out = String::with_capacity(DATA_CHARS);
    for byte in bytes {
        bits = (bits << 8) | u32::from(*byte);
        nbits += 8;
        while nbits >= 5 {
            nbits -= 5;
            let idx = ((bits >> nbits) & 0x1f) as usize;
            out.push(ALPHABET[idx] as char);
        }
    }
    if nbits > 0 {
        let idx = ((bits << (5 - nbits)) & 0x1f) as usize;
        out.push(ALPHABET[idx] as char);
    }
    out
}

fn decode_crockford(text: &str) -> Result<[u8; KEY_LEN], Error> {
    if text.len() != DATA_CHARS {
        return Err(Error::InvalidInput);
    }
    let mut bits: u32 = 0;
    let mut nbits = 0;
    let mut out = [0u8; KEY_LEN];
    let mut written = 0;
    for ch in text.chars() {
        let val = alphabet_index(ch as u8).ok_or(Error::InvalidInput)?;
        bits = (bits << 5) | u32::from(val);
        nbits += 5;
        if nbits >= 8 {
            nbits -= 8;
            if written >= KEY_LEN {
                return Err(Error::InvalidInput);
            }
            out[written] = ((bits >> nbits) & 0xff) as u8;
            written += 1;
        }
    }
    if written != KEY_LEN {
        return Err(Error::InvalidInput);
    }
    Ok(out)
}

fn check_symbol(bytes: &[u8; KEY_LEN]) -> u8 {
    let mut acc: u16 = 0;
    for byte in bytes {
        acc = ((acc << 8) + u16::from(*byte)) % 37;
    }
    CHECK[acc as usize]
}

fn alphabet_index(ch: u8) -> Option<u8> {
    ALPHABET.iter().position(|c| *c == ch).map(|i| i as u8)
}

fn normalize_char(ch: char) -> Result<char, Error> {
    let up = ch.to_ascii_uppercase();
    let mapped = match up {
        'O' => '0',
        'I' | 'L' => '1',
        other => other,
    };
    if mapped.is_ascii() && (ALPHABET.contains(&(mapped as u8)) || CHECK.contains(&(mapped as u8)))
    {
        Ok(mapped)
    } else {
        Err(Error::InvalidInput)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn grouped_key_round_trips_and_rejects_a_bad_checksum() {
        let key = RecoveryKey::generate().unwrap();
        let grouped = key.grouped().to_string();
        assert!(grouped.contains('-'));
        assert_eq!(
            grouped.chars().filter(|c| *c != '-').count(),
            DATA_CHARS + 1
        );
        let parsed = RecoveryKey::parse(&grouped).unwrap();
        assert_eq!(parsed.bytes, key.bytes);
        let mut broken = grouped.clone();
        broken.replace_range(0..1, if grouped.starts_with('0') { "1" } else { "0" });
        assert!(RecoveryKey::parse(&broken).is_err());
        let qr = key.qr().unwrap();
        assert!(qr.size >= 21);
        assert_eq!(qr.dark.len(), qr.size as usize * qr.size as usize);
        assert!(has_finder_patterns(&qr));
        assert_eq!(decode_qr_payload(&qr).unwrap(), grouped.as_bytes());
    }

    #[test]
    fn recovery_qr_is_iso_and_round_trips_the_grouped_key() {
        let key = RecoveryKey::from_bytes([0x5a; KEY_LEN]).unwrap();
        let qr = key.qr().unwrap();
        assert!(has_finder_patterns(&qr), "QR finder patterns missing");
        let decoded = decode_qr_payload(&qr).unwrap();
        assert_eq!(decoded, key.grouped().as_bytes());
        let parsed = RecoveryKey::parse(std::str::from_utf8(&decoded).unwrap()).unwrap();
        assert_eq!(parsed.bytes, key.bytes);
    }

    #[test]
    fn crockford_aliases_are_accepted() {
        let key = RecoveryKey::from_bytes([0x11; KEY_LEN]).unwrap();
        let grouped = key.grouped().replace('1', "I").replace('0', "O");
        let parsed = RecoveryKey::parse(&grouped.to_lowercase()).unwrap();
        assert_eq!(parsed.bytes, key.bytes);
    }

    fn has_finder_patterns(qr: &QrMatrix) -> bool {
        let size = qr.size as usize;
        if size < 21 || qr.dark.len() != size * size {
            return false;
        }
        finder_at(qr, 0, 0) && finder_at(qr, size - 7, 0) && finder_at(qr, 0, size - 7)
    }

    fn finder_at(qr: &QrMatrix, origin_x: usize, origin_y: usize) -> bool {
        let size = qr.size as usize;
        for y in 0..7 {
            for x in 0..7 {
                let dark = qr.dark[(origin_y + y) * size + origin_x + x];
                let expect = x == 0
                    || y == 0
                    || x == 6
                    || y == 6
                    || ((2..=4).contains(&x) && (2..=4).contains(&y));
                if dark != expect {
                    return false;
                }
            }
        }
        true
    }

    fn decode_qr_payload(qr: &QrMatrix) -> Result<Vec<u8>, Error> {
        let scale = 8usize;
        let quiet = 4usize;
        let side = (qr.size as usize + quiet * 2) * scale;
        let mut pixels = vec![255u8; side * side];
        for y in 0..qr.size as usize {
            for x in 0..qr.size as usize {
                if !qr.dark[y * qr.size as usize + x] {
                    continue;
                }
                for dy in 0..scale {
                    for dx in 0..scale {
                        let row = (y + quiet) * scale + dy;
                        let col = (x + quiet) * scale + dx;
                        pixels[row * side + col] = 0;
                    }
                }
            }
        }
        share::decode_qr_luma(side, side, &pixels)
    }
}
