//! Versioned vault file.
//!
//! ```text
//! magic "KVLT" | version u16 le | header_len u32 le | header json
//! | nonce 24 | ciphertext (includes the 16-byte tag)
//! ```
//!
//! The bytes before the nonce are the associated data for the payload.
//! The header carries the Argon2id parameters and the wrapped vault key.
//! The wrap itself is an XChaCha20-Poly1305 ciphertext whose associated
//! data is the vault id, so a wrapped key cannot be moved to another vault.
//!
//! Changing the master password builds a new header. Because the header is
//! associated data, the payload is sealed again under the same vault key
//! and a new nonce. The items are not re-encrypted under a new key.

use std::time::{SystemTime, UNIX_EPOCH};

use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use secrecy::{ExposeSecret, SecretString};
use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroizing;

use super::crypto::{self, aead_open, aead_seal, KdfParams, VaultKey, NONCE_LEN, SALT_LEN};
use super::error::Error;
use super::vault::{VaultBody, BODY_VERSION};

pub(crate) const MAGIC: &[u8; 4] = b"KVLT";
pub(crate) const FORMAT_VERSION: u16 = 1;
const MAX_HEADER: usize = 64 * 1024;
const MAX_FILE: usize = 32 * 1024 * 1024;
const ALG_KDF: &str = "argon2id";
const ALG_AEAD: &str = "xchacha20poly1305";

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct Header {
    pub(crate) v: u16,
    pub(crate) vault_id: String,
    pub(crate) created_ms: i64,
    pub(crate) kdf: HeaderKdf,
    pub(crate) wrap: HeaderWrap,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct HeaderKdf {
    pub(crate) alg: String,
    pub(crate) salt: String,
    pub(crate) m_kib: u32,
    pub(crate) t: u32,
    pub(crate) p: u32,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct HeaderWrap {
    pub(crate) alg: String,
    pub(crate) nonce: String,
    pub(crate) ct: String,
}

pub(crate) struct OpenedVault {
    pub(crate) header: Header,
    pub(crate) body: VaultBody,
    pub(crate) key: VaultKey,
}

impl std::fmt::Debug for OpenedVault {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("OpenedVault")
            .field("vault_id", &self.header.vault_id)
            .field("items", &self.body.items.len())
            .finish()
    }
}

pub(crate) fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| i64::try_from(d.as_millis()).unwrap_or(i64::MAX))
        .unwrap_or(0)
}

pub(crate) fn create_vault(
    password: &SecretString,
    kdf: KdfParams,
    created_ms: i64,
) -> Result<OpenedVault, Error> {
    if password.expose_secret().is_empty() {
        return Err(Error::InvalidInput);
    }
    kdf.validate()?;
    let vault_id = Uuid::new_v4().to_string();
    let key = VaultKey::random()?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let (nonce, ct) = crypto::wrap_key(key.as_bytes(), &kek, &vault_id)?;
    let header = Header {
        v: FORMAT_VERSION,
        vault_id: vault_id.clone(),
        created_ms,
        kdf: header_kdf(&kdf),
        wrap: header_wrap(&nonce, &ct)?,
    };
    Ok(OpenedVault {
        header,
        body: VaultBody::empty(vault_id),
        key,
    })
}

pub(crate) fn seal(opened: &OpenedVault) -> Result<Vec<u8>, Error> {
    if opened.header.vault_id != opened.body.vault_id {
        return Err(Error::Damaged);
    }
    let plaintext = Zeroizing::new(serde_json::to_vec(&opened.body).map_err(|_| Error::Damaged)?);
    let header_bytes = serde_json::to_vec(&opened.header).map_err(|_| Error::Damaged)?;
    let mut file = encode_prefix(&header_bytes)?;
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let aad_len = file.len();
    file.extend_from_slice(&nonce);
    let ciphertext = aead_seal(opened.key.as_bytes(), &nonce, &plaintext, &file[..aad_len])?;
    file.extend_from_slice(&ciphertext);
    if file.len() > MAX_FILE {
        return Err(Error::Damaged);
    }
    Ok(file)
}

pub(crate) fn unlock_with_password(
    sealed: &[u8],
    password: &SecretString,
) -> Result<OpenedVault, Error> {
    let parsed = parse(sealed)?;
    let kdf = kdf_from_header(&parsed.header)?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let nonce = decode_fixed::<NONCE_LEN>(&parsed.header.wrap.nonce)?;
    let wrapped = b64_decode(&parsed.header.wrap.ct)?;
    let key = crypto::unwrap_key(&kek, &nonce, &wrapped, &parsed.header.vault_id)?;
    decrypt_with_key(parsed, key)
}

pub(crate) fn unlock_with_key(sealed: &[u8], key: &VaultKey) -> Result<OpenedVault, Error> {
    let parsed = parse(sealed)?;
    decrypt_with_key(parsed, VaultKey::from_bytes(key.as_bytes())?)
}

pub(crate) fn change_password(
    opened: &mut OpenedVault,
    new_password: &SecretString,
) -> Result<(), Error> {
    if new_password.expose_secret().chars().count() < crypto::MIN_MASTER_CHARS {
        return Err(Error::WeakPassword);
    }
    let mut kdf = kdf_from_header(&opened.header)?;
    crypto::fill_random(&mut kdf.salt)?;
    let kek = crypto::derive_kek(new_password, &kdf)?;
    let (nonce, ct) = crypto::wrap_key(opened.key.as_bytes(), &kek, &opened.header.vault_id)?;
    opened.header.kdf = header_kdf(&kdf);
    opened.header.wrap = header_wrap(&nonce, &ct)?;
    Ok(())
}

pub(crate) fn validate_sealed(bytes: &[u8]) -> Result<(), Error> {
    let _ = parse(bytes)?;
    Ok(())
}

struct Parsed {
    header: Header,
    aad: Vec<u8>,
    nonce: [u8; NONCE_LEN],
    ciphertext: Vec<u8>,
}

fn parse(bytes: &[u8]) -> Result<Parsed, Error> {
    if bytes.len() > MAX_FILE || bytes.len() < 4 + 2 + 4 + NONCE_LEN + 16 {
        return Err(Error::Damaged);
    }
    if bytes.get(..4) != Some(MAGIC.as_slice()) {
        return Err(Error::Damaged);
    }
    let version = u16::from_le_bytes(bytes[4..6].try_into().map_err(|_| Error::Damaged)?);
    if version != FORMAT_VERSION {
        return Err(Error::UnsupportedVersion);
    }
    let header_len =
        u32::from_le_bytes(bytes[6..10].try_into().map_err(|_| Error::Damaged)?) as usize;
    if header_len == 0 || header_len > MAX_HEADER {
        return Err(Error::Damaged);
    }
    let header_end = 10 + header_len;
    let nonce_end = header_end + NONCE_LEN;
    if bytes.len() < nonce_end + 16 {
        return Err(Error::Damaged);
    }
    let header: Header =
        serde_json::from_slice(&bytes[10..header_end]).map_err(|_| Error::Damaged)?;
    if header.v != FORMAT_VERSION || header.wrap.alg != ALG_AEAD || header.kdf.alg != ALG_KDF {
        return Err(Error::UnsupportedVersion);
    }
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&bytes[header_end..nonce_end]);
    Ok(Parsed {
        header,
        aad: bytes[..header_end].to_vec(),
        nonce,
        ciphertext: bytes[nonce_end..].to_vec(),
    })
}

fn decrypt_with_key(parsed: Parsed, key: VaultKey) -> Result<OpenedVault, Error> {
    let plaintext = aead_open(
        key.as_bytes(),
        &parsed.nonce,
        &parsed.ciphertext,
        &parsed.aad,
    )?;
    let body: VaultBody = serde_json::from_slice(&plaintext).map_err(|_| Error::Damaged)?;
    if body.v != BODY_VERSION || body.vault_id != parsed.header.vault_id {
        return Err(Error::Damaged);
    }
    Ok(OpenedVault {
        header: parsed.header,
        body,
        key,
    })
}

fn encode_prefix(header: &[u8]) -> Result<Vec<u8>, Error> {
    if header.len() > MAX_HEADER {
        return Err(Error::Damaged);
    }
    let len = u32::try_from(header.len()).map_err(|_| Error::Damaged)?;
    let mut out = Vec::with_capacity(10 + header.len());
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&FORMAT_VERSION.to_le_bytes());
    out.extend_from_slice(&len.to_le_bytes());
    out.extend_from_slice(header);
    Ok(out)
}

fn header_kdf(kdf: &KdfParams) -> HeaderKdf {
    HeaderKdf {
        alg: ALG_KDF.to_string(),
        salt: STANDARD.encode(kdf.salt),
        m_kib: kdf.m_kib,
        t: kdf.t,
        p: kdf.p,
    }
}

fn header_wrap(nonce: &[u8; NONCE_LEN], ct: &[u8]) -> Result<HeaderWrap, Error> {
    Ok(HeaderWrap {
        alg: ALG_AEAD.to_string(),
        nonce: STANDARD.encode(nonce),
        ct: STANDARD.encode(ct),
    })
}

fn kdf_from_header(header: &Header) -> Result<KdfParams, Error> {
    if header.kdf.alg != ALG_KDF {
        return Err(Error::UnsupportedVersion);
    }
    let salt = decode_fixed::<SALT_LEN>(&header.kdf.salt)?;
    let params = KdfParams {
        m_kib: header.kdf.m_kib,
        t: header.kdf.t,
        p: header.kdf.p,
        salt,
    };
    params.validate()?;
    Ok(params)
}

fn decode_fixed<const N: usize>(text: &str) -> Result<[u8; N], Error> {
    let bytes = b64_decode(text)?;
    bytes.try_into().map_err(|_| Error::Damaged)
}

fn b64_decode(text: &str) -> Result<Vec<u8>, Error> {
    STANDARD.decode(text).map_err(|_| Error::Damaged)
}

#[cfg(test)]
mod tests {
    use secrecy::SecretString;

    use super::*;
    use crate::core::vault::LoginDraft;

    fn pw(text: &str) -> SecretString {
        SecretString::from(text.to_string())
    }

    fn sample() -> OpenedVault {
        let kdf = KdfParams::fast_for_tests().unwrap();
        create_vault(&pw("correct horse battery staple"), kdf, 1_700_000_000_000).unwrap()
    }

    #[test]
    fn round_trip_and_wrong_password() {
        let mut opened = sample();
        opened
            .body
            .upsert(
                LoginDraft {
                    id: None,
                    title: "Bank".to_string(),
                    username: "ada".to_string(),
                    password: "s3cret".to_string(),
                    url: "https://example.com".to_string(),
                    notes: "hello".to_string(),
                    totp: None,
                },
                10,
            )
            .unwrap();
        let sealed = seal(&opened).unwrap();
        let again = unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap();
        assert_eq!(again.body.list("").len(), 1);
        assert_eq!(again.body.list("")[0].title, "Bank");
        assert_eq!(again.key.as_bytes(), opened.key.as_bytes());
        assert_eq!(
            unlock_with_password(&sealed, &pw("wrong horse battery staple")).unwrap_err(),
            Error::WrongPassword
        );
    }

    #[test]
    fn tampered_ciphertext_fails_and_tampered_header_fails() {
        let opened = sample();
        let mut sealed = seal(&opened).unwrap();
        let last = sealed.len() - 1;
        sealed[last] ^= 0x5a;
        assert_eq!(
            unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap_err(),
            Error::Tampered
        );

        let mut header_flipped = seal(&opened).unwrap();
        header_flipped[20] ^= 0x01;
        assert!(
            unlock_with_password(&header_flipped, &pw("correct horse battery staple")).is_err()
        );
    }

    #[test]
    fn password_change_keeps_the_vault_key_and_the_items() {
        let mut opened = sample();
        opened
            .body
            .upsert(
                LoginDraft {
                    id: None,
                    title: "Mail".to_string(),
                    username: "ada".to_string(),
                    password: "s3cret".to_string(),
                    url: String::new(),
                    notes: String::new(),
                    totp: None,
                },
                10,
            )
            .unwrap();
        let key_before = *opened.key.as_bytes();
        change_password(&mut opened, &pw("a-brand-new-master-password")).unwrap();
        assert_eq!(opened.key.as_bytes(), &key_before);
        let sealed = seal(&opened).unwrap();
        assert_eq!(
            unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap_err(),
            Error::WrongPassword
        );
        let again = unlock_with_password(&sealed, &pw("a-brand-new-master-password")).unwrap();
        assert_eq!(again.body.list("")[0].title, "Mail");
        assert_eq!(again.key.as_bytes(), &key_before);
    }

    #[test]
    fn unknown_version_is_rejected() {
        let mut sealed = seal(&sample()).unwrap();
        sealed[4] = 9;
        sealed[5] = 0;
        assert_eq!(
            validate_sealed(&sealed).unwrap_err(),
            Error::UnsupportedVersion
        );
    }
}
