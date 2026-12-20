//! Offline item sharing.
//!
//! Each vault has one X25519 sharing key. A contact is someone else's public
//! key. An item is sealed to that key with HPKE Auth mode (RFC 9180), so the
//! recipient can check who sent it. The header, including the creation and
//! expiry times, is the seal's associated data, so those times cannot be
//! edited without breaking the sender's authentication. A share lasts 24
//! hours. The private key stays inside the encrypted vault body.
//!
//! The fingerprint is BLAKE3 of the public key, read as an XOF. The first
//! 16 bytes are eight hex groups (128 bits, shown so two people can compare
//! a short code). The following bits are taken 13 at a time. A sample in
//! `7776..8192` is discarded and the next sample is used, which is rejection
//! sampling: every word in the 7776-word EFF list is equally likely, with no
//! modulo bias. Six accepted samples are `6 * log2(7776) ≈ 77.5` bits.

use core::convert::Infallible;
use hpke::aead::ChaCha20Poly1305;
use hpke::kdf::HkdfSha256;
use hpke::kem::X25519HkdfSha256;

use hpke::rand_core::{TryCryptoRng, TryRng};
use hpke::{
    setup_receiver, setup_sender_with_rng, Deserializable, Kem as KemTrait, OpModeR, OpModeS,
    Serializable,
};
use serde::{Deserialize, Serialize};
use x25519_dalek::{PublicKey, StaticSecret};
use zeroize::Zeroize;

use super::error::Error;
use super::generator::{eff_len, eff_word};

type Kem = X25519HkdfSha256;
type Aead = ChaCha20Poly1305;
type Kdf = HkdfSha256;

const KEY_LEN: usize = 32;
const ENC_LEN: usize = 32;
/// `KVSH` | version | sender | recipient | created_ms | expires_ms | enc | ciphertext.
/// Version 1 never shipped. Readers accept version 2 only.
pub(crate) const SHARE_MAGIC: &[u8; 4] = b"KVSH";
pub(crate) const SHARE_VERSION: u8 = 2;
/// A share is valid for one day from the authenticated creation time.
pub(crate) const SHARE_TTL_MS: u64 = 24 * 60 * 60 * 1000;
/// How far the two clocks may disagree and still accept a share.
pub(crate) const SHARE_SKEW_MS: u64 = 5 * 60 * 1000;
const TS_LEN: usize = 8;
/// `KVPK` | version | public key. Small enough for one QR code.
pub(crate) const CARD_MAGIC: &[u8; 4] = b"KVPK";
pub(crate) const CARD_VERSION: u8 = 1;
const INFO: &[u8] = b"keyvault-share-v2";
/// 13-bit samples cover 8192 values. The EFF list has 7776, so the top 416
/// values are rejected and the rest map one-to-one onto the list.
const SAMPLE_BITS: u32 = 13;
const SAMPLE_SPAN: u16 = 1 << SAMPLE_BITS;
const WORD_LIST_LEN: u16 = 7776;
pub(crate) const FINGERPRINT_WORDS: usize = 6;
/// Enough rejected samples that six accepts is a certainty for a real hash.
const MAX_WORD_SAMPLES: usize = 64;
pub(crate) const MAX_SHARE_BYTES: usize = 48 * 1024;
pub(crate) const MAX_PLAIN_BYTES: usize = 32 * 1024;
/// Binary QR codes past this size are offered as a file instead.
pub(crate) const MAX_QR_BYTES: usize = 1400;
pub(crate) const MAX_CONTACTS: usize = 128;
pub(crate) const MAX_CONTACT_NAME: usize = 64;
const MAX_FIELDS: usize = 32;
const MAX_FIELD_KEY: usize = 32;
const MAX_FIELD_VALUE: usize = 8 * 1024;

#[derive(Clone)]
pub(crate) struct SharingSecret {
    secret: [u8; KEY_LEN],
    public: [u8; KEY_LEN],
}

impl SharingSecret {
    #[cfg(test)]
    pub(crate) fn public_bytes(&self) -> &[u8; KEY_LEN] {
        &self.public
    }

    #[cfg(feature = "fuzzing")]
    pub(crate) fn secret_bytes(&self) -> [u8; KEY_LEN] {
        self.secret
    }
}

impl Drop for SharingSecret {
    fn drop(&mut self) {
        self.secret.zeroize();
    }
}

impl std::fmt::Debug for SharingSecret {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("SharingSecret([redacted])")
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Fingerprint {
    pub(crate) hex_groups: String,
    pub(crate) words: [String; FINGERPRINT_WORDS],
}

/// An imported share id. `expires_ms` of `u64::MAX` is a legacy id that is
/// kept until the vault is erased, because the old file did not store when
/// the share expired.
#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
struct ImportedShare {
    id: String,
    #[serde(default = "legacy_expiry")]
    expires_ms: u64,
}

fn legacy_expiry() -> u64 {
    u64::MAX
}

#[derive(Deserialize)]
#[serde(untagged)]
enum ImportedEntry {
    Id(String),
    Record(ImportedShare),
}

fn deserialize_imported<'de, D>(deserializer: D) -> Result<Vec<ImportedShare>, D::Error>
where
    D: serde::Deserializer<'de>,
{
    let entries = Vec::<ImportedEntry>::deserialize(deserializer)?;
    Ok(entries
        .into_iter()
        .map(|entry| match entry {
            ImportedEntry::Id(id) => ImportedShare {
                id,
                expires_ms: u64::MAX,
            },
            ImportedEntry::Record(record) => record,
        })
        .collect())
}

#[derive(Clone, Default, Serialize, Deserialize)]
pub(crate) struct SharingRecord {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    secret: Option<Vec<u8>>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    contacts: Vec<StoredContact>,
    #[serde(
        default,
        skip_serializing_if = "Vec::is_empty",
        deserialize_with = "deserialize_imported"
    )]
    imported: Vec<ImportedShare>,
}

impl Drop for SharingRecord {
    fn drop(&mut self) {
        if let Some(secret) = &mut self.secret {
            secret.zeroize();
        }
    }
}

impl std::fmt::Debug for SharingRecord {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("SharingRecord")
            .field("has_key", &self.secret.is_some())
            .field("contacts", &self.contacts.len())
            .finish()
    }
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
struct StoredContact {
    id: String,
    name: String,
    public_key: Vec<u8>,
    verified: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ContactView {
    pub(crate) id: String,
    pub(crate) name: String,
    pub(crate) public_key: Vec<u8>,
    pub(crate) verified: bool,
    pub(crate) fingerprint: Fingerprint,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ShareField {
    pub(crate) key: String,
    pub(crate) value: String,
    pub(crate) sensitive: bool,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct OpenedShare {
    pub(crate) sender: [u8; KEY_LEN],
    pub(crate) category: String,
    pub(crate) fields: Vec<ShareField>,
    pub(crate) blob_id: String,
    pub(crate) expires_ms: i64,
}

#[derive(Clone, Debug)]
pub(crate) struct QrMatrix {
    pub(crate) size: u16,
    pub(crate) dark: Vec<bool>,
}

#[derive(Serialize, Deserialize)]
struct Payload {
    v: u16,
    category: String,
    fields: Vec<PayloadField>,
}

#[derive(Serialize, Deserialize)]
struct PayloadField {
    key: String,
    value: String,
    sensitive: bool,
}

pub(crate) fn generate_sharing_key() -> Result<SharingSecret, Error> {
    let mut raw = [0u8; KEY_LEN];
    getrandom::fill(&mut raw).map_err(|_| Error::Io)?;
    let secret = StaticSecret::from(raw);
    raw.zeroize();
    let public = PublicKey::from(&secret);
    let mut secret_bytes = *secret.as_bytes();
    let public_bytes = *public.as_bytes();
    // The published key is the HPKE encoding of the same scalar.
    let sk = <Kem as KemTrait>::PrivateKey::from_bytes(&secret_bytes).map_err(|_| Error::Io)?;
    let pk = Kem::sk_to_pk(&sk);
    let mut hpke_public = [0u8; KEY_LEN];
    hpke_public.copy_from_slice(pk.to_bytes().as_slice());
    if hpke_public != public_bytes {
        secret_bytes.zeroize();
        return Err(Error::Io);
    }
    Ok(SharingSecret {
        secret: secret_bytes,
        public: hpke_public,
    })
}

/// A 13-bit sample from the fingerprint XOF.
///
/// `0..7776` is that index in the EFF list. `7776..8192` is rejected so the
/// accepted indexes are uniform. Anything outside 13 bits is not a sample.
pub(crate) fn fingerprint_word_index(sample: u16) -> Option<u16> {
    if sample >= SAMPLE_SPAN || sample >= WORD_LIST_LEN {
        None
    } else {
        Some(sample)
    }
}

pub(crate) fn fingerprint(public_key: &[u8]) -> Result<Fingerprint, Error> {
    if public_key.len() != KEY_LEN {
        return Err(Error::InvalidInput);
    }
    if eff_len() != usize::from(WORD_LIST_LEN) {
        return Err(Error::Damaged);
    }
    let mut hasher = blake3::Hasher::new();
    hasher.update(public_key);
    let mut reader = hasher.finalize_xof();
    let mut prefix = [0u8; 16];
    reader.fill(&mut prefix);
    let mut hex_groups = String::new();
    for group in 0..8 {
        if group > 0 {
            hex_groups.push(' ');
        }
        for byte in &prefix[group * 2..group * 2 + 2] {
            hex_groups.push_str(&format!("{byte:02X}"));
        }
    }
    let mut acc = 0u32;
    let mut bits = 0u32;
    let mut words = std::array::from_fn(|_| String::new());
    let mut filled = 0usize;
    for _ in 0..MAX_WORD_SAMPLES {
        while bits < SAMPLE_BITS {
            let mut byte = [0u8; 1];
            reader.fill(&mut byte);
            acc = (acc << 8) | u32::from(byte[0]);
            bits += 8;
        }
        bits -= SAMPLE_BITS;
        let sample = ((acc >> bits) & (u32::from(SAMPLE_SPAN) - 1)) as u16;
        acc &= (1u32 << bits) - 1;
        let Some(index) = fingerprint_word_index(sample) else {
            continue;
        };
        words[filled] = eff_word(usize::from(index))
            .ok_or(Error::Damaged)?
            .to_string();
        filled += 1;
        if filled == FINGERPRINT_WORDS {
            return Ok(Fingerprint { hex_groups, words });
        }
    }
    Err(Error::Damaged)
}

/// Reads every complete 13-bit sample and maps it with [fingerprint_word_index].
/// Used to prove the bit extraction is uniform and reversible.
#[cfg(test)]
fn take_word_indexes(bytes: &[u8]) -> Vec<Option<u16>> {
    let mut index = 0usize;
    let mut acc = 0u32;
    let mut bits = 0u32;
    let mut out = Vec::new();
    loop {
        while bits < SAMPLE_BITS {
            if index >= bytes.len() {
                return out;
            }
            acc = (acc << 8) | u32::from(bytes[index]);
            index += 1;
            bits += 8;
        }
        bits -= SAMPLE_BITS;
        let sample = ((acc >> bits) & (u32::from(SAMPLE_SPAN) - 1)) as u16;
        acc &= (1u32 << bits) - 1;
        out.push(fingerprint_word_index(sample));
    }
}

impl SharingRecord {
    pub(crate) fn ensure_key(&mut self) -> Result<[u8; KEY_LEN], Error> {
        if self.secret.is_some() {
            return self.public_key();
        }
        let key = generate_sharing_key()?;
        self.secret = Some(key.secret.to_vec());
        Ok(key.public)
    }

    pub(crate) fn public_key(&self) -> Result<[u8; KEY_LEN], Error> {
        let secret = self.secret.as_ref().ok_or(Error::NotFound)?;
        public_from_secret(secret)
    }

    pub(crate) fn secret_bytes(&self) -> Result<[u8; KEY_LEN], Error> {
        let secret = self.secret.as_ref().ok_or(Error::NotFound)?;
        sender_secret_array(secret)
    }

    pub(crate) fn contacts(&self) -> Result<Vec<ContactView>, Error> {
        self.contacts.iter().map(contact_view).collect()
    }

    pub(crate) fn add_contact(&mut self, name: &str, public_key: &[u8]) -> Result<String, Error> {
        let name = clean_name(name)?;
        let public_key = fixed_key(public_key)?;
        if self.contacts.len() >= MAX_CONTACTS {
            return Err(Error::TooLarge);
        }
        if let Ok(mine) = self.public_key() {
            if mine == public_key {
                return Err(Error::InvalidInput);
            }
        }
        if self
            .contacts
            .iter()
            .any(|contact| contact.public_key.as_slice() == public_key)
        {
            return Err(Error::InvalidInput);
        }
        let id = uuid::Uuid::new_v4().to_string();
        self.contacts.push(StoredContact {
            id: id.clone(),
            name,
            public_key: public_key.to_vec(),
            verified: false,
        });
        Ok(id)
    }

    pub(crate) fn set_verified(&mut self, id: &str, verified: bool) -> Result<(), Error> {
        let contact = self
            .contacts
            .iter_mut()
            .find(|contact| contact.id == id)
            .ok_or(Error::NotFound)?;
        contact.verified = verified;
        Ok(())
    }

    pub(crate) fn already_imported(&self, blob: &[u8]) -> bool {
        let id = blob_id(blob);
        self.imported.iter().any(|known| known.id == id)
    }

    /// Drops ids whose share window, including clock skew, has passed.
    /// Legacy ids (`expires_ms == u64::MAX`) stay.
    pub(crate) fn prune_imported(&mut self, now_ms: i64) {
        if now_ms < 0 {
            return;
        }
        let now = now_ms as u64;
        self.imported.retain(|share| {
            share.expires_ms == u64::MAX || now <= share.expires_ms.saturating_add(SHARE_SKEW_MS)
        });
    }

    pub(crate) fn wipe(&mut self) {
        if let Some(secret) = &mut self.secret {
            secret.zeroize();
        }
        self.secret = None;
    }

    pub(crate) fn same_as(&self, other: &Self) -> bool {
        let secrets = match (&self.secret, &other.secret) {
            (Some(left), Some(right)) => {
                left.len() == right.len()
                    && left
                        .iter()
                        .zip(right.iter())
                        .fold(0u8, |acc, (a, b)| acc | (a ^ b))
                        == 0
            }
            (None, None) => true,
            _ => false,
        };
        secrets && self.contacts == other.contacts && self.imported == other.imported
    }

    pub(crate) fn merged_with(&self, other: &Self) -> Self {
        let secret = self.secret.clone().or_else(|| other.secret.clone());
        let mut contacts = self.contacts.clone();
        for incoming in &other.contacts {
            if let Some(existing) = contacts
                .iter_mut()
                .find(|contact| contact.public_key == incoming.public_key)
            {
                if incoming.verified {
                    existing.verified = true;
                }
            } else {
                contacts.push(incoming.clone());
            }
        }
        let mut imported = self.imported.clone();
        for incoming in &other.imported {
            if let Some(existing) = imported.iter_mut().find(|known| known.id == incoming.id) {
                existing.expires_ms = later_expiry(existing.expires_ms, incoming.expires_ms);
            } else {
                imported.push(incoming.clone());
            }
        }
        Self {
            secret,
            contacts,
            imported,
        }
    }

    pub(crate) fn note_imported(&mut self, blob: &[u8], expires_ms: i64, now_ms: i64) {
        self.prune_imported(now_ms);
        let id = blob_id(blob);
        let expires = u64::try_from(expires_ms).unwrap_or(u64::MAX);
        if let Some(existing) = self.imported.iter_mut().find(|known| known.id == id) {
            existing.expires_ms = later_expiry(existing.expires_ms, expires);
            return;
        }
        self.imported.push(ImportedShare {
            id,
            expires_ms: expires,
        });
    }
}

fn later_expiry(left: u64, right: u64) -> u64 {
    if left == u64::MAX || right == u64::MAX {
        u64::MAX
    } else {
        left.max(right)
    }
}

pub(crate) fn seal_for(
    sender_secret: &[u8],
    recipient: &[u8],
    category: &str,
    fields: &[ShareField],
    omit_totp: bool,
    now_ms: i64,
) -> Result<Vec<u8>, Error> {
    let sender_public = public_from_secret(sender_secret)?;
    let recipient = fixed_key(recipient)?;
    let kept: Vec<&ShareField> = fields
        .iter()
        .filter(|field| !(omit_totp && field.key == "totp"))
        .filter(|field| field.key != "password_history")
        .collect();
    if kept.len() > MAX_FIELDS {
        return Err(Error::TooLarge);
    }
    let payload = Payload {
        v: 1,
        category: category.to_string(),
        fields: kept
            .iter()
            .map(|field| PayloadField {
                key: field.key.clone(),
                value: field.value.clone(),
                sensitive: field.sensitive,
            })
            .collect(),
    };
    let mut plaintext = serde_json::to_vec(&payload).map_err(|_| Error::Damaged)?;
    if plaintext.len() > MAX_PLAIN_BYTES {
        plaintext.zeroize();
        return Err(Error::TooLarge);
    }
    if now_ms < 0 {
        plaintext.zeroize();
        return Err(Error::InvalidInput);
    }
    let created = now_ms as u64;
    let Some(expires) = created.checked_add(SHARE_TTL_MS) else {
        plaintext.zeroize();
        return Err(Error::InvalidInput);
    };
    let sealed = seal_bytes(
        &sender_secret_array(sender_secret)?,
        &sender_public,
        &recipient,
        created,
        expires,
        &plaintext,
    );
    plaintext.zeroize();
    sealed
}

pub(crate) fn open_share(
    recipient_secret: &[u8],
    blob: &[u8],
    now_ms: i64,
) -> Result<OpenedShare, Error> {
    let enc_at = 5 + KEY_LEN * 2 + TS_LEN * 2;
    if blob.len() < enc_at + ENC_LEN + 16 || blob.len() > MAX_SHARE_BYTES {
        return Err(Error::TooLarge);
    }
    if &blob[..4] != SHARE_MAGIC {
        return Err(Error::Damaged);
    }
    if blob[4] != SHARE_VERSION {
        return Err(Error::UnsupportedVersion);
    }
    let mut sender = [0u8; KEY_LEN];
    let mut recipient = [0u8; KEY_LEN];
    sender.copy_from_slice(&blob[5..5 + KEY_LEN]);
    recipient.copy_from_slice(&blob[5 + KEY_LEN..5 + KEY_LEN * 2]);
    let mine = public_from_secret(recipient_secret)?;
    if recipient != mine {
        return Err(Error::InvalidInput);
    }
    let ts_at = 5 + KEY_LEN * 2;
    let created = u64::from_be_bytes(
        blob[ts_at..ts_at + TS_LEN]
            .try_into()
            .map_err(|_| Error::Damaged)?,
    );
    let expires = u64::from_be_bytes(
        blob[ts_at + TS_LEN..enc_at]
            .try_into()
            .map_err(|_| Error::Damaged)?,
    );
    let mut enc = [0u8; ENC_LEN];
    enc.copy_from_slice(&blob[enc_at..enc_at + ENC_LEN]);
    let ciphertext = &blob[enc_at + ENC_LEN..];
    let aad = &blob[..enc_at];
    // The times sit in the header, so a flipped byte fails authentication
    // here. The window is checked only after that succeeds.
    let mut plaintext = open_bytes(recipient_secret, &sender, &enc, ciphertext, aad)?;
    if let Err(error) = share_window(created, expires, now_ms) {
        plaintext.zeroize();
        return Err(error);
    }
    let payload: Payload = match serde_json::from_slice(&plaintext) {
        Ok(payload) => payload,
        Err(_) => {
            plaintext.zeroize();
            return Err(Error::Damaged);
        }
    };
    plaintext.zeroize();
    if payload.v != 1 || payload.fields.len() > MAX_FIELDS {
        return Err(Error::Damaged);
    }
    let mut fields = Vec::with_capacity(payload.fields.len());
    for field in payload.fields {
        if field.key.len() > MAX_FIELD_KEY
            || field.key.is_empty()
            || field.value.len() > MAX_FIELD_VALUE
        {
            return Err(Error::Damaged);
        }
        fields.push(ShareField {
            key: field.key,
            value: field.value,
            sensitive: field.sensitive,
        });
    }
    Ok(OpenedShare {
        sender,
        category: payload.category,
        fields,
        blob_id: blob_id(blob),
        expires_ms: i64::try_from(expires).unwrap_or(i64::MAX),
    })
}

pub(crate) fn encode_card(public_key: &[u8]) -> Result<Vec<u8>, Error> {
    let public_key = fixed_key(public_key)?;
    let mut out = Vec::with_capacity(4 + 1 + KEY_LEN);
    out.extend_from_slice(CARD_MAGIC);
    out.push(CARD_VERSION);
    out.extend_from_slice(&public_key);
    Ok(out)
}

pub(crate) fn decode_card(bytes: &[u8]) -> Result<[u8; KEY_LEN], Error> {
    if bytes.len() != 4 + 1 + KEY_LEN || &bytes[..4] != CARD_MAGIC {
        return Err(Error::Damaged);
    }
    if bytes[4] != CARD_VERSION {
        return Err(Error::UnsupportedVersion);
    }
    fixed_key(&bytes[5..])
}

pub(crate) fn qr_matrix(bytes: &[u8]) -> Result<QrMatrix, Error> {
    if bytes.is_empty() || bytes.len() > MAX_QR_BYTES {
        return Err(Error::TooLarge);
    }
    let code = qrcode::QrCode::new(bytes).map_err(|_| Error::TooLarge)?;
    let size = code.width();
    if size > u16::MAX as usize {
        return Err(Error::TooLarge);
    }
    let dark = code
        .to_colors()
        .into_iter()
        .map(|color| color == qrcode::Color::Dark)
        .collect();
    Ok(QrMatrix {
        size: size as u16,
        dark,
    })
}

/// Reads one QR code from an 8-bit greyscale bitmap. Used for tests and for
/// a picture of a code. The live camera path hands the payload in directly.
pub(crate) fn decode_qr_luma(width: usize, height: usize, pixels: &[u8]) -> Result<Vec<u8>, Error> {
    if width == 0 || height == 0 || pixels.len() != width * height || pixels.len() > 4_000_000 {
        return Err(Error::InvalidInput);
    }
    let mut image =
        rqrr::PreparedImage::prepare_from_greyscale(width, height, |x, y| pixels[y * width + x]);
    let grids = image.detect_grids();
    let grid = grids.first().ok_or(Error::Damaged)?;
    let mut content = Vec::new();
    grid.decode_to(&mut content).map_err(|_| Error::Damaged)?;
    if content.len() > MAX_SHARE_BYTES {
        return Err(Error::TooLarge);
    }
    Ok(content)
}

/// Accepts a share when `expires_at` is exactly 24 hours after `created_at`,
/// `created_at` is not more than [SHARE_SKEW_MS] ahead of `now_ms`, and
/// `now_ms` is not more than [SHARE_SKEW_MS] past `expires_at`.
pub(crate) fn share_window(created: u64, expires: u64, now_ms: i64) -> Result<(), Error> {
    let Some(expected) = created.checked_add(SHARE_TTL_MS) else {
        return Err(Error::InvalidInput);
    };
    if expires != expected || now_ms < 0 {
        return Err(Error::InvalidInput);
    }
    let now = now_ms as u64;
    if created > now.saturating_add(SHARE_SKEW_MS) {
        return Err(Error::ShareNotYetValid);
    }
    if now > expires.saturating_add(SHARE_SKEW_MS) {
        return Err(Error::ShareExpired);
    }
    Ok(())
}

fn seal_bytes(
    sender_secret: &[u8; KEY_LEN],
    sender_public: &[u8; KEY_LEN],
    recipient: &[u8; KEY_LEN],
    created: u64,
    expires: u64,
    plaintext: &[u8],
) -> Result<Vec<u8>, Error> {
    let sk = <Kem as KemTrait>::PrivateKey::from_bytes(sender_secret)
        .map_err(|_| Error::InvalidInput)?;
    let pk_s =
        <Kem as KemTrait>::PublicKey::from_bytes(sender_public).map_err(|_| Error::InvalidInput)?;
    let pk_r =
        <Kem as KemTrait>::PublicKey::from_bytes(recipient).map_err(|_| Error::InvalidInput)?;
    let mut ikm = [0u8; KEY_LEN];
    getrandom::fill(&mut ikm).map_err(|_| Error::Io)?;
    let (short, setup) = {
        let mut rng = FillRng {
            data: &ikm,
            pos: 0,
            short: false,
        };
        let setup = setup_sender_with_rng::<Aead, Kdf, Kem>(
            &OpModeS::Auth((sk, pk_s)),
            &pk_r,
            INFO,
            &mut rng,
        );
        (rng.short, setup)
    };
    ikm.zeroize();
    let (enc, mut ctx) = setup.map_err(|_| Error::InvalidInput)?;
    if short {
        return Err(Error::Io);
    }
    let aad = header(sender_public, recipient, created, expires);
    let mut ciphertext = ctx.seal(plaintext, &aad).map_err(|_| Error::Io)?;
    let enc_bytes = enc.to_bytes();
    if enc_bytes.len() != ENC_LEN {
        ciphertext.zeroize();
        return Err(Error::Damaged);
    }
    let mut out = Vec::with_capacity(aad.len() + ENC_LEN + ciphertext.len());
    out.extend_from_slice(&aad);
    out.extend_from_slice(enc_bytes.as_slice());
    out.extend_from_slice(&ciphertext);
    ciphertext.zeroize();
    if out.len() > MAX_SHARE_BYTES {
        out.zeroize();
        return Err(Error::TooLarge);
    }
    Ok(out)
}

fn open_bytes(
    recipient_secret: &[u8],
    sender: &[u8; KEY_LEN],
    enc: &[u8; ENC_LEN],
    ciphertext: &[u8],
    aad: &[u8],
) -> Result<Vec<u8>, Error> {
    let sk = <Kem as KemTrait>::PrivateKey::from_bytes(recipient_secret)
        .map_err(|_| Error::InvalidInput)?;
    let pk_s = <Kem as KemTrait>::PublicKey::from_bytes(sender).map_err(|_| Error::Damaged)?;
    let enc_key = <Kem as KemTrait>::EncappedKey::from_bytes(enc).map_err(|_| Error::Damaged)?;
    let mut ctx = setup_receiver::<Aead, Kdf, Kem>(&OpModeR::Auth(pk_s), &sk, &enc_key, INFO)
        .map_err(|_| Error::Tampered)?;
    ctx.open(ciphertext, aad).map_err(|_| Error::Tampered)
}

fn header(
    sender: &[u8; KEY_LEN],
    recipient: &[u8; KEY_LEN],
    created: u64,
    expires: u64,
) -> Vec<u8> {
    let mut aad = Vec::with_capacity(5 + KEY_LEN * 2 + TS_LEN * 2);
    aad.extend_from_slice(SHARE_MAGIC);
    aad.push(SHARE_VERSION);
    aad.extend_from_slice(sender);
    aad.extend_from_slice(recipient);
    aad.extend_from_slice(&created.to_be_bytes());
    aad.extend_from_slice(&expires.to_be_bytes());
    aad
}

fn public_from_secret(secret: &[u8]) -> Result<[u8; KEY_LEN], Error> {
    let secret = sender_secret_array(secret)?;
    let sk = <Kem as KemTrait>::PrivateKey::from_bytes(&secret).map_err(|_| Error::Damaged)?;
    let pk = Kem::sk_to_pk(&sk);
    let mut out = [0u8; KEY_LEN];
    out.copy_from_slice(pk.to_bytes().as_slice());
    Ok(out)
}

fn sender_secret_array(secret: &[u8]) -> Result<[u8; KEY_LEN], Error> {
    if secret.len() != KEY_LEN {
        return Err(Error::Damaged);
    }
    let mut out = [0u8; KEY_LEN];
    out.copy_from_slice(secret);
    Ok(out)
}

fn fixed_key(bytes: &[u8]) -> Result<[u8; KEY_LEN], Error> {
    if bytes.len() != KEY_LEN {
        return Err(Error::InvalidInput);
    }
    // Reject a key HPKE itself will not load.
    <Kem as KemTrait>::PublicKey::from_bytes(bytes).map_err(|_| Error::InvalidInput)?;
    let mut out = [0u8; KEY_LEN];
    out.copy_from_slice(bytes);
    Ok(out)
}

fn clean_name(name: &str) -> Result<String, Error> {
    let trimmed = name.trim();
    if trimmed.is_empty()
        || trimmed.chars().count() > MAX_CONTACT_NAME
        || trimmed.chars().any(|c| c.is_control())
    {
        return Err(Error::InvalidInput);
    }
    Ok(trimmed.to_string())
}

fn contact_view(contact: &StoredContact) -> Result<ContactView, Error> {
    let fingerprint = fingerprint(&contact.public_key)?;
    Ok(ContactView {
        id: contact.id.clone(),
        name: contact.name.clone(),
        public_key: contact.public_key.clone(),
        verified: contact.verified,
        fingerprint,
    })
}

fn blob_id(blob: &[u8]) -> String {
    blake3::hash(blob).to_hex().to_string()
}

struct FillRng<'a> {
    data: &'a [u8],
    pos: usize,
    short: bool,
}

impl TryCryptoRng for FillRng<'_> {}

impl TryRng for FillRng<'_> {
    type Error = Infallible;

    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        let mut buf = [0u8; 4];
        self.try_fill_bytes(&mut buf)?;
        Ok(u32::from_le_bytes(buf))
    }

    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        let mut buf = [0u8; 8];
        self.try_fill_bytes(&mut buf)?;
        Ok(u64::from_le_bytes(buf))
    }

    fn try_fill_bytes(&mut self, dest: &mut [u8]) -> Result<(), Infallible> {
        let end = self.pos.saturating_add(dest.len());
        if end > self.data.len() {
            self.short = true;
            dest.fill(0);
            return Ok(());
        }
        dest.copy_from_slice(&self.data[self.pos..end]);
        self.pos = end;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hex(text: &str) -> Vec<u8> {
        (0..text.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&text[i..i + 2], 16).unwrap())
            .collect()
    }

    const NOW: i64 = 1_700_000_000_000;

    fn seal(sender: &SharingSecret, recipient: &[u8], omit_totp: bool) -> Vec<u8> {
        seal_for(
            &sender.secret,
            recipient,
            "login",
            &sample_fields(),
            omit_totp,
            NOW,
        )
        .unwrap()
    }

    fn sample_fields() -> Vec<ShareField> {
        vec![
            ShareField {
                key: "title".into(),
                value: "Bank".into(),
                sensitive: false,
            },
            ShareField {
                key: "password".into(),
                value: "correct horse".into(),
                sensitive: true,
            },
            ShareField {
                key: "totp".into(),
                value: "JBSWY3DPEHPK3PXP".into(),
                sensitive: true,
            },
        ]
    }

    #[test]
    fn rfc9180_auth_x25519_chacha20poly1305_vector() {
        let ikm_e = hex("938d3daa5a8904540bc24f48ae90eed3f4f7f11839560597b55e7c9598c996c0");
        let ikm_r = hex("64835d5ee64aa7aad57c6f2e4f758f7696617f8829e70bc9ac7a5ef95d1c756c");
        let ikm_s = hex("9d8f94537d5a3ddef71234c0baedfad4ca6861634d0b94c3007fed557ad17df6");
        let pk_rm = hex("1a478716d63cb2e16786ee93004486dc151e988b34b475043d3e0175bdb01c44");
        let pk_sm = hex("f0f4f9e96c54aeed3f323de8534fffd7e0577e4ce269896716bcb95643c8712b");
        let enc_expected = hex("f7674cc8cd7baa5872d1f33dbaffe3314239f6197ddf5ded1746760bfc847e0e");
        let pt = hex("4265617574792069732074727574682c20747275746820626561757479");
        let aad = hex("436f756e742d30");
        let ct_expected = hex(
            "ab1a13c9d4f01a87ec3440dbd756e2677bd2ecf9df0ce7ed73869b98e00c09be111cb9fdf077347aeb88e61bdf",
        );
        let info = hex("4f6465206f6e2061204772656369616e2055726e");

        let (_sk_r, pk_r) = Kem::derive_keypair(&ikm_r);
        let (sk_s, pk_s) = Kem::derive_keypair(&ikm_s);
        assert_eq!(pk_r.to_bytes().as_slice(), pk_rm.as_slice());
        assert_eq!(pk_s.to_bytes().as_slice(), pk_sm.as_slice());

        let mut rng = FillRng {
            data: &ikm_e,
            pos: 0,
            short: false,
        };
        let (enc, mut ctx) = setup_sender_with_rng::<Aead, Kdf, Kem>(
            &OpModeS::Auth((sk_s, pk_s)),
            &pk_r,
            &info,
            &mut rng,
        )
        .unwrap();
        assert_eq!(enc.to_bytes().as_slice(), enc_expected.as_slice());
        let ct = ctx.seal(&pt, &aad).unwrap();
        assert_eq!(ct, ct_expected);

        let (sk_r, _) = Kem::derive_keypair(&ikm_r);
        let (_, pk_s) = Kem::derive_keypair(&ikm_s);
        let mut opened =
            setup_receiver::<Aead, Kdf, Kem>(&OpModeR::Auth(pk_s), &sk_r, &enc, &info).unwrap();
        assert_eq!(opened.open(&ct, &aad).unwrap(), pt);
    }

    #[test]
    fn round_trip_rejects_tamper_wrong_recipient_and_swapped_sender() {
        let alice = generate_sharing_key().unwrap();
        let bob = generate_sharing_key().unwrap();
        let cara = generate_sharing_key().unwrap();
        let blob = seal(&alice, &bob.public, true);
        let opened = open_share(&bob.secret, &blob, NOW).unwrap();
        assert_eq!(opened.sender, alice.public);
        assert!(opened.fields.iter().all(|field| field.key != "totp"));
        assert_eq!(opened.fields[1].value, "correct horse");

        let mut with_history = sample_fields();
        with_history.push(ShareField {
            key: "password_history".into(),
            value: "[{\"replaced_ms\":1,\"password\":\"older\"}]".into(),
            sensitive: true,
        });
        let history_blob = seal_for(
            &alice.secret,
            &bob.public,
            "login",
            &with_history,
            true,
            NOW,
        )
        .unwrap();
        let opened_history = open_share(&bob.secret, &history_blob, NOW).unwrap();
        assert!(opened_history
            .fields
            .iter()
            .all(|field| field.key != "password_history"));
        assert!(!opened_history
            .fields
            .iter()
            .any(|field| field.value.contains("older")));

        for index in [0usize, 6, blob.len() / 2, blob.len() - 1] {
            let mut bad = blob.clone();
            bad[index] ^= 0x01;
            assert!(open_share(&bob.secret, &bad, NOW).is_err(), "index {index}");
        }
        assert_eq!(
            open_share(&cara.secret, &blob, NOW).unwrap_err(),
            Error::InvalidInput
        );

        let mut swapped = blob.clone();
        let sender_at = 5;
        swapped[sender_at..sender_at + KEY_LEN].copy_from_slice(&cara.public);
        assert_eq!(
            open_share(&bob.secret, &swapped, NOW).unwrap_err(),
            Error::Tampered
        );
    }

    #[test]
    fn share_window_accepts_a_fresh_share_and_rejects_the_edges() {
        let alice = generate_sharing_key().unwrap();
        let bob = generate_sharing_key().unwrap();
        let blob = seal(&alice, &bob.public, false);
        let opened = open_share(&bob.secret, &blob, NOW).unwrap();
        assert_eq!(opened.fields[1].value, "correct horse");
        assert_eq!(blob[4], SHARE_VERSION);

        let mut version_one = blob.clone();
        version_one[4] = 1;
        assert_eq!(
            open_share(&bob.secret, &version_one, NOW).unwrap_err(),
            Error::UnsupportedVersion
        );

        let ts_at = 5 + 32 * 2;
        let mut stamped = blob.clone();
        stamped[ts_at] ^= 0x01;
        assert_eq!(
            open_share(&bob.secret, &stamped, NOW).unwrap_err(),
            Error::Tampered
        );

        let skew = SHARE_SKEW_MS as i64;
        let ttl = SHARE_TTL_MS as i64;
        let ahead = seal_for(
            &alice.secret,
            &bob.public,
            "login",
            &sample_fields(),
            false,
            NOW + skew - 1,
        )
        .unwrap();
        assert!(open_share(&bob.secret, &ahead, NOW).is_ok());
        let far = seal_for(
            &alice.secret,
            &bob.public,
            "login",
            &sample_fields(),
            false,
            NOW + skew + 60_000,
        )
        .unwrap();
        assert_eq!(
            open_share(&bob.secret, &far, NOW).unwrap_err(),
            Error::ShareNotYetValid
        );

        let almost = seal_for(
            &alice.secret,
            &bob.public,
            "login",
            &sample_fields(),
            false,
            NOW - ttl - skew + 1,
        )
        .unwrap();
        assert!(open_share(&bob.secret, &almost, NOW).is_ok());
        let expired = seal_for(
            &alice.secret,
            &bob.public,
            "login",
            &sample_fields(),
            false,
            NOW - ttl - skew - 1,
        )
        .unwrap();
        assert_eq!(
            open_share(&bob.secret, &expired, NOW).unwrap_err(),
            Error::ShareExpired
        );
        assert_eq!(
            share_window(10, 10 + SHARE_TTL_MS + 1, 10).unwrap_err(),
            Error::InvalidInput
        );
    }

    #[test]
    fn fingerprint_words_are_deterministic_and_indexes_are_uniform() {
        let key = [0x11u8; 32];
        let first = fingerprint(&key).unwrap();
        let second = fingerprint(&key).unwrap();
        assert_eq!(first.words, second.words);
        assert_eq!(first.words.len(), FINGERPRINT_WORDS);
        assert!(first.words.iter().all(|word| !word.is_empty()));
        let mut other = key;
        other[0] ^= 0x01;
        assert_ne!(fingerprint(&other).unwrap().words, first.words);

        for sample in 0..SAMPLE_SPAN {
            let index = fingerprint_word_index(sample);
            if sample < WORD_LIST_LEN {
                assert_eq!(index, Some(sample));
            } else {
                assert_eq!(index, None);
            }
        }

        let samples: Vec<u16> = (0..SAMPLE_SPAN).collect();
        let packed = pack_13(&samples);
        let got = take_word_indexes(&packed);
        assert_eq!(got.len(), usize::from(SAMPLE_SPAN));
        for sample in 0..SAMPLE_SPAN {
            let index = fingerprint_word_index(sample);
            assert_eq!(got[usize::from(sample)], index);
        }
    }

    fn pack_13(samples: &[u16]) -> Vec<u8> {
        let mut bits: u64 = 0;
        let mut n = 0u32;
        let mut out = Vec::new();
        for sample in samples {
            bits = (bits << 13) | u64::from(*sample & 0x1FFF);
            n += 13;
            while n >= 8 {
                n -= 8;
                out.push((bits >> n) as u8);
                bits &= (1u64 << n) - 1;
            }
        }
        assert_eq!(n, 0, "13-bit samples should fill whole bytes");
        out
    }

    #[test]
    fn garbage_unknown_version_and_oversize_are_rejected() {
        let bob = generate_sharing_key().unwrap();
        assert_eq!(
            open_share(&bob.secret, b"nope", NOW).unwrap_err(),
            Error::TooLarge
        );
        assert_eq!(decode_card(b"not-a-card").unwrap_err(), Error::Damaged);
        let mut card = encode_card(&bob.public).unwrap();
        card[4] = 9;
        assert_eq!(decode_card(&card).unwrap_err(), Error::UnsupportedVersion);

        let alice = generate_sharing_key().unwrap();
        let blob = seal(&alice, &bob.public, false);
        let mut unknown = blob.clone();
        unknown[4] = 9;
        assert_eq!(
            open_share(&bob.secret, &unknown, NOW).unwrap_err(),
            Error::UnsupportedVersion
        );
        let huge = vec![0u8; MAX_SHARE_BYTES + 1];
        assert_eq!(
            open_share(&bob.secret, &huge, NOW).unwrap_err(),
            Error::TooLarge
        );
        assert!(qr_matrix(&vec![7u8; MAX_QR_BYTES + 1]).is_err());
    }

    #[test]
    fn known_card_qr_is_a_real_code() {
        let card = encode_card(&[0x11; 32]).unwrap();
        let matrix = qr_matrix(&card).unwrap();
        let scale = 8usize;
        let quiet = 4usize;
        let side = (matrix.size as usize + quiet * 2) * scale;
        let mut pixels = vec![255u8; side * side];
        for y in 0..matrix.size as usize {
            for x in 0..matrix.size as usize {
                if !matrix.dark[y * matrix.size as usize + x] {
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
        assert_eq!(decode_qr_luma(side, side, &pixels).unwrap(), card);
        assert!(matrix.size >= 21);
        assert_eq!(
            matrix.dark.len(),
            (matrix.size as usize) * (matrix.size as usize)
        );
    }

    #[test]
    fn qr_round_trip_and_fingerprint_shape() {
        let key = generate_sharing_key().unwrap();
        let card = encode_card(&key.public).unwrap();
        let matrix = qr_matrix(&card).unwrap();
        let scale = 8usize;
        let quiet = 4usize;
        let side = (matrix.size as usize + quiet * 2) * scale;
        let mut pixels = vec![255u8; side * side];
        for y in 0..matrix.size as usize {
            for x in 0..matrix.size as usize {
                if !matrix.dark[y * matrix.size as usize + x] {
                    continue;
                }
                for dy in 0..scale {
                    for dx in 0..scale {
                        let px = (y + quiet) * scale + dy;
                        let py = (x + quiet) * scale + dx;
                        pixels[px * side + py] = 0;
                    }
                }
            }
        }
        let decoded = decode_qr_luma(side, side, &pixels).unwrap();
        assert_eq!(decoded, card);
        assert_eq!(decode_card(&decoded).unwrap(), key.public);

        let print = fingerprint(&key.public).unwrap();
        let groups: Vec<&str> = print.hex_groups.split(' ').collect();
        assert_eq!(groups.len(), 8);
        assert!(groups.iter().all(|group| group.len() == 4));
        assert_eq!(print.words.len(), FINGERPRINT_WORDS);
        let rendered = format!("{print:?}");
        assert!(!rendered.contains(&hex_encode(&key.secret)));
    }

    fn hex_encode(bytes: &[u8]) -> String {
        bytes.iter().map(|byte| format!("{byte:02x}")).collect()
    }

    #[test]
    fn debug_output_does_not_contain_the_secret() {
        let key = generate_sharing_key().unwrap();
        let rendered = format!("{key:?}");
        assert!(!rendered.contains(&hex_encode(&key.secret)));
        assert!(rendered.contains("redacted"));
    }

    #[test]
    fn imported_ids_prune_after_expiry_and_keep_legacy_strings() {
        let json = r#"{"imported":["legacy-id"]}"#;
        let mut record: SharingRecord = serde_json::from_str(json).unwrap();
        assert_eq!(record.imported[0].id, "legacy-id");
        assert_eq!(record.imported[0].expires_ms, u64::MAX);
        record.prune_imported(i64::MAX / 2);
        assert_eq!(record.imported.len(), 1);

        let blob = b"share-bytes";
        record.note_imported(blob, 1_000, 0);
        assert!(record.already_imported(blob));
        record.prune_imported(1_000 + SHARE_SKEW_MS as i64);
        assert!(record.already_imported(blob));
        record.prune_imported(1_000 + SHARE_SKEW_MS as i64 + 1);
        assert!(!record.already_imported(blob));
        assert_eq!(record.imported.len(), 1);
        assert_eq!(record.imported[0].id, "legacy-id");
    }
}
