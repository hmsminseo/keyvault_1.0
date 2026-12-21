//! Versioned vault file.
//!
//! Legacy files (format 1 and the original format 2 envelope) are:
//!
//! ```text
//! magic "KVLT" | version u16 le | header_len u32 le | header json
//! | nonce 24 | ciphertext (includes the 16-byte tag)
//! ```
//!
//! Vault Format v2 keeps the same prefix and adds a key-slot table:
//!
//! ```text
//! magic | version 2 | header_len | header json (kdf, payload nonce, slots)
//! | header-mac nonce 24 | header-mac ciphertext
//! | payload ciphertext
//! ```
//!
//! The payload nonce lives in the authenticated header. The header MAC is
//! an AEAD tag under the vault master key whose associated data is the
//! prefix, so a change to magic, version, KDF parameters, salt, nonce, or
//! the slot table fails decryption immediately. Changing the master
//! password, rotating a recovery key, or upgrading KDF parameters rewrites
//! the header and MAC and leaves the payload ciphertext untouched.

use std::time::{SystemTime, UNIX_EPOCH};

use base64::engine::general_purpose::STANDARD;
use base64::Engine;
use secrecy::{ExposeSecret, SecretString};
use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroizing;

use super::crypto::{
    self, aead_open, aead_seal, KdfParams, VaultKey, KEY_LEN, NONCE_LEN, SALT_LEN,
};
use super::error::Error;
use super::recovery::RecoveryKey;
use super::vault::{self, VaultBody, VaultBodyV1, BODY_VERSION};

pub(crate) const MAGIC: &[u8; 4] = b"KVLT";
pub(crate) const FORMAT_VERSION: u16 = 2;
const FORMAT_VERSION_V1: u16 = 1;
const MAX_HEADER: usize = 64 * 1024;
pub(crate) const MAX_FILE: usize = 32 * 1024 * 1024;
const ALG_KDF: &str = "argon2id";
const ALG_AEAD: &str = "xchacha20poly1305";
const HEADER_MAC_MSG: &[u8] = b"keyvault-header-v2";
const SLOT_PASSWORD: &str = "password";
const SLOT_RECOVERY: &str = "recovery";
const SLOT_HARDWARE: &str = "hardware";
const MAX_SLOTS: usize = 16;
pub(crate) const HARDWARE_SALT_LEN: usize = 32;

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
pub(crate) struct HeaderV2 {
    pub(crate) v: u16,
    pub(crate) vault_id: String,
    pub(crate) created_ms: i64,
    pub(crate) kdf: HeaderKdf,
    pub(crate) payload_nonce: String,
    pub(crate) slots: Vec<KeySlot>,
    #[serde(default)]
    pub(crate) hardware_required: bool,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct KeySlot {
    pub(crate) id: String,
    pub(crate) kind: String,
    pub(crate) alg: String,
    pub(crate) nonce: String,
    pub(crate) ct: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) nickname: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) credential_id: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) salt: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) transport: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) created_at: Option<i64>,
}

impl KeySlot {
    pub(crate) fn plain(id: &str, kind: &str, nonce: String, ct: String) -> Self {
        Self {
            id: id.to_string(),
            kind: kind.to_string(),
            alg: ALG_AEAD.to_string(),
            nonce,
            ct,
            nickname: None,
            credential_id: None,
            salt: None,
            transport: None,
            created_at: None,
        }
    }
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
    pub(crate) header: HeaderV2,
    pub(crate) body: VaultBody,
    pub(crate) key: VaultKey,
    pub(crate) payload_nonce: [u8; NONCE_LEN],
    pub(crate) payload_ct: Vec<u8>,
    pub(crate) reuse_payload: bool,
    pub(crate) migrated_from_legacy: bool,
}

impl std::fmt::Debug for OpenedVault {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("OpenedVault")
            .field("vault_id", &self.header.vault_id)
            .field("items", &self.body.items.len())
            .finish()
    }
}

impl OpenedVault {
    pub(crate) fn mark_payload_dirty(&mut self) {
        self.reuse_payload = false;
        self.payload_ct.clear();
    }

    pub(crate) fn has_recovery_slot(&self) -> bool {
        self.header
            .slots
            .iter()
            .any(|slot| slot.kind == SLOT_RECOVERY)
    }

    pub(crate) fn kdf_params(&self) -> Result<KdfParams, Error> {
        kdf_from_header_kdf(&self.header.kdf)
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
    let slot = wrap_password_slot(&key, password, &kdf, &vault_id)?;
    let mut payload_nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut payload_nonce)?;
    let header = HeaderV2 {
        v: FORMAT_VERSION,
        vault_id: vault_id.clone(),
        created_ms,
        kdf: header_kdf(&kdf),
        payload_nonce: STANDARD.encode(payload_nonce),
        slots: vec![slot],
        hardware_required: false,
    };
    Ok(OpenedVault {
        header,
        body: VaultBody::empty(vault_id),
        key,
        payload_nonce,
        payload_ct: Vec::new(),
        reuse_payload: false,
        migrated_from_legacy: false,
    })
}

pub(crate) fn seal(opened: &mut OpenedVault) -> Result<Vec<u8>, Error> {
    opened.reuse_payload = false;
    seal_inner(opened)
}

/// Rewrites the header and MAC after a slot or KDF change. The payload
/// ciphertext stays the same, so items and attachments are not re-encrypted.
pub(crate) fn seal_keep_payload(opened: &mut OpenedVault) -> Result<Vec<u8>, Error> {
    if opened.payload_ct.is_empty() {
        return seal(opened);
    }
    opened.reuse_payload = true;
    seal_inner(opened)
}

fn seal_inner(opened: &mut OpenedVault) -> Result<Vec<u8>, Error> {
    if opened.header.vault_id != opened.body.vault_id {
        return Err(Error::Damaged);
    }
    opened.header.v = FORMAT_VERSION;
    opened.body.v = BODY_VERSION;
    let reuse = opened.reuse_payload && !opened.payload_ct.is_empty();
    if !reuse {
        let plaintext =
            Zeroizing::new(serde_json::to_vec(&opened.body).map_err(|_| Error::Damaged)?);
        let mut nonce = [0u8; NONCE_LEN];
        crypto::fill_random(&mut nonce)?;
        let ct = aead_seal(
            opened.key.as_bytes(),
            &nonce,
            &plaintext,
            &payload_aad(&opened.header.vault_id),
        )?;
        opened.payload_nonce = nonce;
        opened.payload_ct = ct;
        opened.header.payload_nonce = STANDARD.encode(nonce);
    } else {
        opened.header.payload_nonce = STANDARD.encode(opened.payload_nonce);
    }
    let header_bytes = serde_json::to_vec(&opened.header).map_err(|_| Error::Damaged)?;
    let prefix = encode_prefix(&header_bytes, FORMAT_VERSION)?;
    let (mac_nonce, mac) = seal_header_mac(opened.key.as_bytes(), &prefix)?;
    opened.reuse_payload = false;
    opened.migrated_from_legacy = false;
    finish_v2_file(header_bytes, mac_nonce, mac, opened.payload_ct.clone())
}

fn payload_aad(vault_id: &str) -> Vec<u8> {
    let mut aad = Vec::with_capacity(4 + 2 + vault_id.len());
    aad.extend_from_slice(MAGIC);
    aad.extend_from_slice(&FORMAT_VERSION.to_le_bytes());
    aad.extend_from_slice(vault_id.as_bytes());
    aad
}

fn finish_v2_file(
    header_bytes: Vec<u8>,
    mac_nonce: [u8; NONCE_LEN],
    mac: Vec<u8>,
    ciphertext: Vec<u8>,
) -> Result<Vec<u8>, Error> {
    let mut file = encode_prefix(&header_bytes, FORMAT_VERSION)?;
    file.extend_from_slice(&mac_nonce);
    file.extend_from_slice(&mac);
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
    if is_v2_slots(sealed)? {
        unlock_v2_with_password(sealed, password)
    } else {
        unlock_legacy_with_password(sealed, password)
    }
}

/// Checks the master password without opening a hardware-gated vault.
pub(crate) fn verify_password(sealed: &[u8], password: &SecretString) -> Result<(), Error> {
    if is_v2_slots(sealed)? {
        let parsed = parse_v2(sealed)?;
        let kdf = kdf_from_header_kdf(&parsed.header.kdf)?;
        let kek = crypto::derive_kek(password, &kdf)?;
        let slot = password_slot(&parsed.header)?;
        let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
        let wrapped = b64_decode(&slot.ct)?;
        let _ = crypto::unwrap_key(&kek, &nonce, &wrapped, &parsed.header.vault_id)?;
        Ok(())
    } else {
        let _ = unlock_legacy_with_password(sealed, password)?;
        Ok(())
    }
}

pub(crate) fn unlock_with_recovery(
    sealed: &[u8],
    recovery_text: &str,
) -> Result<OpenedVault, Error> {
    if !is_v2_slots(sealed)? {
        return Err(Error::InvalidInput);
    }
    let parsed = parse_v2(sealed)?;
    let recovery = RecoveryKey::parse(recovery_text)?;
    let slot = parsed
        .header
        .slots
        .iter()
        .find(|slot| slot.kind == SLOT_RECOVERY)
        .ok_or(Error::InvalidInput)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let key = super::recovery::unwrap_vmk(&recovery, &nonce, &wrapped, &parsed.header.vault_id)?;
    decrypt_v2(parsed, key)
}

pub(crate) fn unlock_with_key(sealed: &[u8], key: &VaultKey) -> Result<OpenedVault, Error> {
    if is_v2_slots(sealed)? {
        let parsed = parse_v2(sealed)?;
        decrypt_v2(parsed, VaultKey::from_bytes(key.as_bytes())?)
    } else {
        let parsed = parse_legacy(sealed)?;
        decrypt_legacy(parsed, VaultKey::from_bytes(key.as_bytes())?)
    }
}

pub(crate) fn change_password(
    opened: &mut OpenedVault,
    new_password: &SecretString,
) -> Result<(), Error> {
    super::strength::accept_master_password(new_password.expose_secret())?;
    let mut kdf = opened.kdf_params()?;
    crypto::fill_random(&mut kdf.salt)?;
    let slot = wrap_password_slot(&opened.key, new_password, &kdf, &opened.header.vault_id)?;
    opened.header.kdf = header_kdf(&kdf);
    replace_slot(&mut opened.header, slot);
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn upgrade_kdf(
    opened: &mut OpenedVault,
    password: &SecretString,
    preset: crypto::KdfPreset,
) -> Result<(), Error> {
    let current = opened.kdf_params()?;
    let kek = crypto::derive_kek(password, &current)?;
    let slot = password_slot(&opened.header)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let unlocked = crypto::unwrap_key(&kek, &nonce, &wrapped, &opened.header.vault_id)?;
    if unlocked.as_bytes() != opened.key.as_bytes() {
        return Err(Error::WrongPassword);
    }
    let mut kdf = KdfParams::from_preset(preset)?;
    crypto::fill_random(&mut kdf.salt)?;
    let new_slot = wrap_password_slot(&opened.key, password, &kdf, &opened.header.vault_id)?;
    opened.header.kdf = header_kdf(&kdf);
    replace_slot(&mut opened.header, new_slot);
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn set_recovery_slot(
    opened: &mut OpenedVault,
    recovery: &RecoveryKey,
) -> Result<(), Error> {
    let (nonce, ct) = super::recovery::wrap_vmk(&opened.key, recovery, &opened.header.vault_id)?;
    let slot = KeySlot::plain(
        SLOT_RECOVERY,
        SLOT_RECOVERY,
        STANDARD.encode(nonce),
        STANDARD.encode(ct),
    );
    replace_slot(&mut opened.header, slot);
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn validate_sealed(bytes: &[u8]) -> Result<(), Error> {
    if is_v2_slots(bytes)? {
        let _ = parse_v2(bytes)?;
        Ok(())
    } else {
        let _ = parse_legacy(bytes)?;
        Ok(())
    }
}

#[cfg(test)]
pub(crate) fn file_has_recovery_slot(bytes: &[u8]) -> Result<bool, Error> {
    if !is_v2_slots(bytes)? {
        return Ok(false);
    }
    let parsed = parse_v2(bytes)?;
    Ok(parsed
        .header
        .slots
        .iter()
        .any(|slot| slot.kind == SLOT_RECOVERY))
}

pub(crate) fn inspect_kdf(bytes: &[u8]) -> Result<(KdfParams, bool, bool), Error> {
    if is_v2_slots(bytes)? {
        let parsed = parse_v2(bytes)?;
        let kdf = kdf_from_header_kdf(&parsed.header.kdf)?;
        let recovery = parsed
            .header
            .slots
            .iter()
            .any(|slot| slot.kind == SLOT_RECOVERY);
        Ok((kdf, true, recovery))
    } else {
        let parsed = parse_legacy(bytes)?;
        Ok((kdf_from_header_kdf(&parsed.header.kdf)?, false, false))
    }
}

#[cfg(test)]
pub(crate) fn is_legacy_file(bytes: &[u8]) -> Result<bool, Error> {
    Ok(!is_v2_slots(bytes)?)
}

fn unlock_v2_with_password(sealed: &[u8], password: &SecretString) -> Result<OpenedVault, Error> {
    let parsed = parse_v2(sealed)?;
    let kdf = kdf_from_header_kdf(&parsed.header.kdf)?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let slot = password_slot(&parsed.header)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let key = crypto::unwrap_key(&kek, &nonce, &wrapped, &parsed.header.vault_id)?;
    if hardware_unlock_required(&parsed.header) {
        return Err(Error::HardwareRequired);
    }
    decrypt_v2(parsed, key)
}

pub(crate) fn unlock_with_hardware(
    sealed: &[u8],
    password: &SecretString,
    credential_id: &[u8],
    hmac_secret: &[u8],
) -> Result<OpenedVault, Error> {
    if !is_v2_slots(sealed)? {
        return Err(Error::InvalidInput);
    }
    let parsed = parse_v2(sealed)?;
    let kdf = kdf_from_header_kdf(&parsed.header.kdf)?;
    let password_kek = crypto::derive_kek(password, &kdf)?;
    let password_slot = password_slot(&parsed.header)?;
    let password_nonce = decode_fixed::<NONCE_LEN>(&password_slot.nonce)?;
    let password_wrapped = b64_decode(&password_slot.ct)?;
    let _ = crypto::unwrap_key(
        &password_kek,
        &password_nonce,
        &password_wrapped,
        &parsed.header.vault_id,
    )?;
    let encoded = STANDARD.encode(credential_id);
    let slot = hardware_slots(&parsed.header)
        .find(|slot| slot.credential_id.as_deref() == Some(encoded.as_str()))
        .ok_or(Error::WrongPassword)?;
    let salt = decode_fixed::<HARDWARE_SALT_LEN>(slot.salt.as_deref().ok_or(Error::Damaged)?)?;
    let kek = crate::core::hardware::hardware_kek(password, &kdf, &salt, hmac_secret)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let key = crypto::unwrap_key(&kek, &nonce, &wrapped, &parsed.header.vault_id)?;
    decrypt_v2(parsed, key)
}

pub(crate) fn enroll_hardware_slot(
    opened: &mut OpenedVault,
    password: &SecretString,
    nickname: &str,
    transport: &str,
    credential_id: &[u8],
    salt: &[u8; HARDWARE_SALT_LEN],
    hmac_secret: &[u8],
) -> Result<(), Error> {
    if nickname.trim().is_empty() || credential_id.is_empty() {
        return Err(Error::InvalidInput);
    }
    if transport != "nfc" && transport != "usb" {
        return Err(Error::InvalidInput);
    }
    if opened.header.slots.len() >= MAX_SLOTS {
        return Err(Error::TooLarge);
    }
    let encoded = STANDARD.encode(credential_id);
    if hardware_slots(&opened.header)
        .any(|slot| slot.credential_id.as_deref() == Some(encoded.as_str()))
    {
        return Err(Error::InvalidInput);
    }
    let kdf = opened.kdf_params()?;
    let password_kek = crypto::derive_kek(password, &kdf)?;
    let password_slot = password_slot(&opened.header)?;
    let password_nonce = decode_fixed::<NONCE_LEN>(&password_slot.nonce)?;
    let password_wrapped = b64_decode(&password_slot.ct)?;
    let unlocked = crypto::unwrap_key(
        &password_kek,
        &password_nonce,
        &password_wrapped,
        &opened.header.vault_id,
    )?;
    if unlocked.as_bytes() != opened.key.as_bytes() {
        return Err(Error::WrongPassword);
    }
    let kek = crate::core::hardware::hardware_kek(password, &kdf, salt, hmac_secret)?;
    let (nonce, ct) = crypto::wrap_key(opened.key.as_bytes(), &kek, &opened.header.vault_id)?;
    let id = Uuid::new_v4().to_string();
    opened.header.slots.push(KeySlot {
        id,
        kind: SLOT_HARDWARE.to_string(),
        alg: ALG_AEAD.to_string(),
        nonce: STANDARD.encode(nonce),
        ct: STANDARD.encode(ct),
        nickname: Some(nickname.trim().to_string()),
        credential_id: Some(encoded),
        salt: Some(STANDARD.encode(salt)),
        transport: Some(transport.to_string()),
        created_at: Some(now_ms()),
    });
    opened.header.hardware_required = true;
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn remove_hardware_slot(
    opened: &mut OpenedVault,
    password: &SecretString,
    slot_id: &str,
) -> Result<(), Error> {
    let kdf = opened.kdf_params()?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let slot = password_slot(&opened.header)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let unlocked = crypto::unwrap_key(&kek, &nonce, &wrapped, &opened.header.vault_id)?;
    if unlocked.as_bytes() != opened.key.as_bytes() {
        return Err(Error::WrongPassword);
    }
    let before = opened.header.slots.len();
    opened
        .header
        .slots
        .retain(|slot| !(slot.kind == SLOT_HARDWARE && slot.id == slot_id));
    if opened.header.slots.len() == before {
        return Err(Error::NotFound);
    }
    if !has_hardware_slots(&opened.header) {
        opened.header.hardware_required = false;
    }
    if opened.header.slots.is_empty() {
        return Err(Error::InvalidInput);
    }
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn set_hardware_required(
    opened: &mut OpenedVault,
    password: &SecretString,
    required: bool,
) -> Result<(), Error> {
    let kdf = opened.kdf_params()?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let slot = password_slot(&opened.header)?;
    let nonce = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
    let wrapped = b64_decode(&slot.ct)?;
    let unlocked = crypto::unwrap_key(&kek, &nonce, &wrapped, &opened.header.vault_id)?;
    if unlocked.as_bytes() != opened.key.as_bytes() {
        return Err(Error::WrongPassword);
    }
    if required && !has_hardware_slots(&opened.header) {
        return Err(Error::InvalidInput);
    }
    opened.header.hardware_required = required;
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn rewrap_hardware_slots(
    opened: &mut OpenedVault,
    new_password: &SecretString,
    hmac_by_credential: &[(Vec<u8>, Vec<u8>)],
) -> Result<(), Error> {
    if !has_hardware_slots(&opened.header) {
        return Ok(());
    }
    let kdf = opened.kdf_params()?;
    let mut updates = Vec::new();
    for slot in hardware_slots(&opened.header) {
        let credential = b64_decode(slot.credential_id.as_deref().ok_or(Error::Damaged)?)?;
        let hmac = hmac_by_credential
            .iter()
            .find(|(id, _)| id == &credential)
            .map(|(_, hmac)| hmac.as_slice())
            .ok_or(Error::HardwareRequired)?;
        let salt = decode_fixed::<HARDWARE_SALT_LEN>(slot.salt.as_deref().ok_or(Error::Damaged)?)?;
        let kek = crate::core::hardware::hardware_kek(new_password, &kdf, &salt, hmac)?;
        let (nonce, ct) = crypto::wrap_key(opened.key.as_bytes(), &kek, &opened.header.vault_id)?;
        updates.push((slot.id.clone(), STANDARD.encode(nonce), STANDARD.encode(ct)));
    }
    for (id, nonce, ct) in updates {
        if let Some(slot) = opened.header.slots.iter_mut().find(|slot| slot.id == id) {
            slot.nonce = nonce;
            slot.ct = ct;
        }
    }
    opened.reuse_payload = true;
    Ok(())
}

pub(crate) fn inspect_hardware(bytes: &[u8]) -> Result<(bool, Vec<HardwareKeyInfo>), Error> {
    if !is_v2_slots(bytes)? {
        return Ok((false, Vec::new()));
    }
    let parsed = parse_v2(bytes)?;
    let keys = hardware_slots(&parsed.header)
        .map(|slot| HardwareKeyInfo {
            id: slot.id.clone(),
            nickname: slot.nickname.clone().unwrap_or_default(),
            transport: slot.transport.clone().unwrap_or_else(|| "nfc".to_string()),
            created_at: slot.created_at.unwrap_or(0),
            credential_id: slot
                .credential_id
                .as_deref()
                .and_then(|text| STANDARD.decode(text).ok())
                .unwrap_or_default(),
            salt: slot
                .salt
                .as_deref()
                .and_then(|text| STANDARD.decode(text).ok())
                .unwrap_or_default(),
        })
        .collect();
    Ok((parsed.header.hardware_required, keys))
}

#[derive(Clone, Debug)]
pub(crate) struct HardwareKeyInfo {
    pub(crate) id: String,
    pub(crate) nickname: String,
    pub(crate) transport: String,
    pub(crate) created_at: i64,
    pub(crate) credential_id: Vec<u8>,
    pub(crate) salt: Vec<u8>,
}

fn unlock_legacy_with_password(
    sealed: &[u8],
    password: &SecretString,
) -> Result<OpenedVault, Error> {
    let parsed = parse_legacy(sealed)?;
    let kdf = kdf_from_header_kdf(&parsed.header.kdf)?;
    let kek = crypto::derive_kek(password, &kdf)?;
    let nonce = decode_fixed::<NONCE_LEN>(&parsed.header.wrap.nonce)?;
    let wrapped = b64_decode(&parsed.header.wrap.ct)?;
    let key = crypto::unwrap_key(&kek, &nonce, &wrapped, &parsed.header.vault_id)?;
    decrypt_legacy(parsed, key)
}

struct ParsedLegacy {
    header: Header,
    aad: Vec<u8>,
    nonce: [u8; NONCE_LEN],
    ciphertext: Vec<u8>,
}

struct ParsedV2 {
    header: HeaderV2,
    prefix: Vec<u8>,
    mac_nonce: [u8; NONCE_LEN],
    mac: Vec<u8>,
    payload_nonce: [u8; NONCE_LEN],
    ciphertext: Vec<u8>,
}

fn is_v2_slots(bytes: &[u8]) -> Result<bool, Error> {
    if bytes.len() < 10 || bytes.get(..4) != Some(MAGIC.as_slice()) {
        return Ok(false);
    }
    let version = u16::from_le_bytes(bytes[4..6].try_into().map_err(|_| Error::Damaged)?);
    if version != FORMAT_VERSION {
        return Ok(false);
    }
    let header_len =
        u32::from_le_bytes(bytes[6..10].try_into().map_err(|_| Error::Damaged)?) as usize;
    if header_len == 0 || header_len > MAX_HEADER || bytes.len() < 10 + header_len {
        return Ok(false);
    }
    let value: serde_json::Value =
        serde_json::from_slice(&bytes[10..10 + header_len]).map_err(|_| Error::Damaged)?;
    Ok(value.get("slots").is_some())
}

fn parse_legacy(bytes: &[u8]) -> Result<ParsedLegacy, Error> {
    if bytes.len() > MAX_FILE || bytes.len() < 4 + 2 + 4 + NONCE_LEN + 16 {
        return Err(Error::Damaged);
    }
    if bytes.get(..4) != Some(MAGIC.as_slice()) {
        return Err(Error::Damaged);
    }
    let version = u16::from_le_bytes(bytes[4..6].try_into().map_err(|_| Error::Damaged)?);
    if version != FORMAT_VERSION && version != FORMAT_VERSION_V1 {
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
    if header.v != version || header.wrap.alg != ALG_AEAD || header.kdf.alg != ALG_KDF {
        return Err(Error::UnsupportedVersion);
    }
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&bytes[header_end..nonce_end]);
    Ok(ParsedLegacy {
        header,
        aad: bytes[..header_end].to_vec(),
        nonce,
        ciphertext: bytes[nonce_end..].to_vec(),
    })
}

fn parse_v2(bytes: &[u8]) -> Result<ParsedV2, Error> {
    if bytes.len() > MAX_FILE || bytes.len() < 4 + 2 + 4 + NONCE_LEN + 16 + 16 {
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
    let mac_nonce_end = header_end + NONCE_LEN;
    if bytes.len() < mac_nonce_end + 16 {
        return Err(Error::Damaged);
    }
    let header: HeaderV2 =
        serde_json::from_slice(&bytes[10..header_end]).map_err(|_| Error::Damaged)?;
    validate_header_v2(&header)?;
    let mut mac_nonce = [0u8; NONCE_LEN];
    mac_nonce.copy_from_slice(&bytes[header_end..mac_nonce_end]);
    // MAC ciphertext is XChaCha20-Poly1305 of HEADER_MAC_MSG: 16-byte tag + message.
    let mac_len = HEADER_MAC_MSG.len() + 16;
    let mac_end = mac_nonce_end + mac_len;
    if bytes.len() < mac_end + 16 {
        return Err(Error::Damaged);
    }
    let payload_nonce = decode_fixed::<NONCE_LEN>(&header.payload_nonce)?;
    Ok(ParsedV2 {
        header,
        prefix: bytes[..header_end].to_vec(),
        mac_nonce,
        mac: bytes[mac_nonce_end..mac_end].to_vec(),
        payload_nonce,
        ciphertext: bytes[mac_end..].to_vec(),
    })
}

fn validate_header_v2(header: &HeaderV2) -> Result<(), Error> {
    if header.v != FORMAT_VERSION || header.kdf.alg != ALG_KDF {
        return Err(Error::UnsupportedVersion);
    }
    if header.slots.is_empty() || header.slots.len() > MAX_SLOTS {
        return Err(Error::Damaged);
    }
    let mut saw_password = false;
    for slot in &header.slots {
        if slot.alg != ALG_AEAD || slot.id.is_empty() || slot.kind.is_empty() {
            return Err(Error::Damaged);
        }
        match slot.kind.as_str() {
            SLOT_PASSWORD => saw_password = true,
            SLOT_RECOVERY | SLOT_HARDWARE => {}
            _ => return Err(Error::UnsupportedVersion),
        }
        let _ = decode_fixed::<NONCE_LEN>(&slot.nonce)?;
        let _ = b64_decode(&slot.ct)?;
    }
    if !saw_password {
        return Err(Error::Damaged);
    }
    kdf_from_header_kdf(&header.kdf)?;
    Ok(())
}

fn decrypt_legacy(parsed: ParsedLegacy, key: VaultKey) -> Result<OpenedVault, Error> {
    let plaintext = aead_open(
        key.as_bytes(),
        &parsed.nonce,
        &parsed.ciphertext,
        &parsed.aad,
    )?;
    let body = decode_body(parsed.header.v, &plaintext)?;
    if body.vault_id != parsed.header.vault_id {
        return Err(Error::Damaged);
    }
    let header = HeaderV2 {
        v: FORMAT_VERSION,
        vault_id: parsed.header.vault_id.clone(),
        created_ms: parsed.header.created_ms,
        kdf: parsed.header.kdf,
        payload_nonce: STANDARD.encode(parsed.nonce),
        slots: vec![KeySlot {
            id: SLOT_PASSWORD.to_string(),
            kind: SLOT_PASSWORD.to_string(),
            alg: parsed.header.wrap.alg,
            nonce: parsed.header.wrap.nonce,
            ct: parsed.header.wrap.ct,
            nickname: None,
            credential_id: None,
            salt: None,
            transport: None,
            created_at: None,
        }],
        hardware_required: false,
    };
    Ok(OpenedVault {
        header,
        body,
        key,
        payload_nonce: parsed.nonce,
        payload_ct: Vec::new(),
        reuse_payload: false,
        migrated_from_legacy: true,
    })
}

fn decrypt_v2(parsed: ParsedV2, key: VaultKey) -> Result<OpenedVault, Error> {
    let mac_plain = aead_open(
        key.as_bytes(),
        &parsed.mac_nonce,
        &parsed.mac,
        &parsed.prefix,
    )
    .map_err(|_| Error::Tampered)?;
    if mac_plain.as_slice() != HEADER_MAC_MSG {
        return Err(Error::Tampered);
    }
    let plaintext = aead_open(
        key.as_bytes(),
        &parsed.payload_nonce,
        &parsed.ciphertext,
        &payload_aad(&parsed.header.vault_id),
    )?;
    let body = decode_body(FORMAT_VERSION, &plaintext)?;
    if body.vault_id != parsed.header.vault_id {
        return Err(Error::Damaged);
    }
    Ok(OpenedVault {
        header: parsed.header,
        body,
        key,
        payload_nonce: parsed.payload_nonce,
        payload_ct: parsed.ciphertext,
        reuse_payload: true,
        migrated_from_legacy: false,
    })
}

fn decode_body(version: u16, plaintext: &[u8]) -> Result<VaultBody, Error> {
    if version == FORMAT_VERSION_V1 {
        let old: VaultBodyV1 = serde_json::from_slice(plaintext).map_err(|_| Error::Damaged)?;
        vault::migrate_v1(old)
    } else {
        let body: VaultBody = serde_json::from_slice(plaintext).map_err(|_| Error::Damaged)?;
        if body.v != BODY_VERSION && body.v != 1 {
            return Err(Error::Damaged);
        }
        if body.v == 1 {
            let old: VaultBodyV1 = serde_json::from_slice(plaintext).map_err(|_| Error::Damaged)?;
            vault::migrate_v1(old)
        } else {
            Ok(body)
        }
    }
}

fn encode_prefix(header: &[u8], version: u16) -> Result<Vec<u8>, Error> {
    if header.len() > MAX_HEADER {
        return Err(Error::Damaged);
    }
    let len = u32::try_from(header.len()).map_err(|_| Error::Damaged)?;
    let mut out = Vec::with_capacity(10 + header.len());
    out.extend_from_slice(MAGIC);
    out.extend_from_slice(&version.to_le_bytes());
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

fn kdf_from_header_kdf(kdf: &HeaderKdf) -> Result<KdfParams, Error> {
    if kdf.alg != ALG_KDF {
        return Err(Error::UnsupportedVersion);
    }
    let salt = decode_fixed::<SALT_LEN>(&kdf.salt)?;
    let params = KdfParams {
        m_kib: kdf.m_kib,
        t: kdf.t,
        p: kdf.p,
        salt,
    };
    params.validate()?;
    Ok(params)
}

fn wrap_password_slot(
    key: &VaultKey,
    password: &SecretString,
    kdf: &KdfParams,
    vault_id: &str,
) -> Result<KeySlot, Error> {
    let kek = crypto::derive_kek(password, kdf)?;
    let (nonce, ct) = crypto::wrap_key(key.as_bytes(), &kek, vault_id)?;
    Ok(KeySlot::plain(
        SLOT_PASSWORD,
        SLOT_PASSWORD,
        STANDARD.encode(nonce),
        STANDARD.encode(ct),
    ))
}

pub(crate) fn hardware_slots(header: &HeaderV2) -> impl Iterator<Item = &KeySlot> {
    header
        .slots
        .iter()
        .filter(|slot| slot.kind == SLOT_HARDWARE)
}

pub(crate) fn has_hardware_slots(header: &HeaderV2) -> bool {
    hardware_slots(header).next().is_some()
}

pub(crate) fn hardware_unlock_required(header: &HeaderV2) -> bool {
    header.hardware_required && has_hardware_slots(header)
}

fn password_slot(header: &HeaderV2) -> Result<&KeySlot, Error> {
    header
        .slots
        .iter()
        .find(|slot| slot.kind == SLOT_PASSWORD)
        .ok_or(Error::Damaged)
}

fn replace_slot(header: &mut HeaderV2, slot: KeySlot) {
    if let Some(existing) = header.slots.iter_mut().find(|item| item.kind == slot.kind) {
        *existing = slot;
    } else {
        header.slots.push(slot);
    }
}

fn seal_header_mac(
    key: &[u8; KEY_LEN],
    prefix: &[u8],
) -> Result<([u8; NONCE_LEN], Vec<u8>), Error> {
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let ct = aead_seal(key, &nonce, HEADER_MAC_MSG, prefix)?;
    Ok((nonce, ct))
}

fn decode_fixed<const N: usize>(text: &str) -> Result<[u8; N], Error> {
    let bytes = b64_decode(text)?;
    bytes.try_into().map_err(|_| Error::Damaged)
}

fn b64_decode(text: &str) -> Result<Vec<u8>, Error> {
    STANDARD.decode(text).map_err(|_| Error::Damaged)
}

/// Writes a legacy envelope so migration tests can open files produced by
/// earlier builds.
#[cfg(test)]
pub(crate) fn seal_legacy(
    opened: &OpenedVault,
    version: u16,
    body: &[u8],
) -> Result<Vec<u8>, Error> {
    let kdf = opened.kdf_params()?;
    // Tests pass the already-derived wrap by rebuilding from the in-memory
    // password slot. Legacy files store that wrap at the header root.
    let slot = password_slot(&opened.header)?;
    let header = Header {
        v: version,
        vault_id: opened.header.vault_id.clone(),
        created_ms: opened.header.created_ms,
        kdf: opened.header.kdf.clone(),
        wrap: HeaderWrap {
            alg: ALG_AEAD.to_string(),
            nonce: slot.nonce.clone(),
            ct: slot.ct.clone(),
        },
    };
    let _ = kdf;
    let header_bytes = serde_json::to_vec(&header).map_err(|_| Error::Damaged)?;
    let mut file = encode_prefix(&header_bytes, version)?;
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let aad_len = file.len();
    file.extend_from_slice(&nonce);
    let ciphertext = aead_seal(opened.key.as_bytes(), &nonce, body, &file[..aad_len])?;
    file.extend_from_slice(&ciphertext);
    Ok(file)
}

#[cfg(test)]
pub(crate) fn seal_body_version(
    opened: &OpenedVault,
    version: u16,
    body: &[u8],
) -> Result<Vec<u8>, Error> {
    seal_legacy(opened, version, body)
}

#[cfg(test)]
mod tests {
    use secrecy::SecretString;

    use super::*;
    use crate::core::vault::login_draft;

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
                login_draft(
                    "Bank",
                    "ada",
                    "s3cret",
                    "https://example.com",
                    "hello",
                    None,
                ),
                10,
            )
            .unwrap();
        opened.mark_payload_dirty();
        let sealed = seal(&mut opened).unwrap();
        let again = unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap();
        assert_eq!(again.body.list("").len(), 1);
        assert_eq!(again.body.list("")[0].title, "Bank");
        assert_eq!(again.key.as_bytes(), opened.key.as_bytes());
        assert_eq!(
            unlock_with_password(&sealed, &pw("wrong horse battery staple")).unwrap_err(),
            Error::WrongPassword
        );
        assert!(!is_legacy_file(&sealed).unwrap());
    }

    #[test]
    fn tampered_ciphertext_fails_and_tampered_header_fails() {
        let mut opened = sample();
        let mut sealed = seal(&mut opened).unwrap();
        let last = sealed.len() - 1;
        sealed[last] ^= 0x5a;
        assert_eq!(
            unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap_err(),
            Error::Tampered
        );

        let mut header_flipped = seal(&mut opened).unwrap();
        header_flipped[20] ^= 0x01;
        assert!(
            unlock_with_password(&header_flipped, &pw("correct horse battery staple")).is_err()
        );
    }

    #[test]
    fn aad_header_tamper_is_rejected() {
        let mut opened = sample();
        let mut sealed = seal(&mut opened).unwrap();
        // Flip a byte inside the JSON header (KDF metadata).
        sealed[24] ^= 0x01;
        assert!(unlock_with_password(&sealed, &pw("correct horse battery staple")).is_err());
        let mut kdf_flip = seal(&mut opened).unwrap();
        if let Some(pos) = kdf_flip.windows(5).position(|w| w == b"m_kib") {
            kdf_flip[pos] ^= 0x01;
        }
        assert!(unlock_with_password(&kdf_flip, &pw("correct horse battery staple")).is_err());
    }

    #[test]
    fn password_change_keeps_the_vault_key_and_the_items() {
        let mut opened = sample();
        opened
            .body
            .upsert(login_draft("Mail", "ada", "s3cret", "", "", None), 10)
            .unwrap();
        opened.mark_payload_dirty();
        let key_before = *opened.key.as_bytes();
        let sealed_before = seal(&mut opened).unwrap();
        let parsed_before = parse_v2(&sealed_before).unwrap();
        change_password(&mut opened, &pw("a-brand-new-master-password")).unwrap();
        assert_eq!(opened.key.as_bytes(), &key_before);
        let sealed = seal_keep_payload(&mut opened).unwrap();
        let parsed_after = parse_v2(&sealed).unwrap();
        assert_eq!(parsed_after.ciphertext, parsed_before.ciphertext);
        assert_eq!(
            unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap_err(),
            Error::WrongPassword
        );
        let again = unlock_with_password(&sealed, &pw("a-brand-new-master-password")).unwrap();
        assert_eq!(again.body.list("")[0].title, "Mail");
        assert_eq!(again.key.as_bytes(), &key_before);
    }

    #[test]
    fn recovery_key_unlocks_and_rotation_replaces_the_slot() {
        let mut opened = sample();
        opened
            .body
            .upsert(login_draft("Mail", "ada", "s3cret", "", "", None), 10)
            .unwrap();
        opened.mark_payload_dirty();
        let first = RecoveryKey::generate().unwrap();
        set_recovery_slot(&mut opened, &first).unwrap();
        let sealed = seal(&mut opened).unwrap();
        assert!(file_has_recovery_slot(&sealed).unwrap());
        let unlocked = unlock_with_recovery(&sealed, first.grouped()).unwrap();
        assert_eq!(unlocked.body.list("")[0].title, "Mail");
        let rotated = RecoveryKey::generate().unwrap();
        let mut opened = unlocked;
        set_recovery_slot(&mut opened, &rotated).unwrap();
        opened.mark_payload_dirty();
        let sealed = seal(&mut opened).unwrap();
        assert!(unlock_with_recovery(&sealed, first.grouped()).is_err());
        let again = unlock_with_recovery(&sealed, rotated.grouped()).unwrap();
        assert_eq!(again.body.list("")[0].title, "Mail");
    }

    #[test]
    fn v1_file_migrates_to_v2_on_open() {
        let opened = sample();
        let json = format!(
            r#"{{"v":1,"vault_id":"{}","items":[{{"id":"legacy","revision":3,"modified_ms":11,"deleted":false,"kind":"login","login":{{"title":"Legacy","username":"ada","password":"s3cret","url":"https://example.com","notes":"hi","totp":null}}}}]}}"#,
            opened.header.vault_id
        );
        let sealed = seal_body_version(&opened, 1, json.as_bytes()).unwrap();
        assert_eq!(u16::from_le_bytes(sealed[4..6].try_into().unwrap()), 1);
        assert!(is_legacy_file(&sealed).unwrap());
        let mut migrated =
            unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap();
        assert!(migrated.migrated_from_legacy);
        let view = migrated.body.get("legacy").unwrap();
        assert_eq!(view.value("title"), "Legacy");
        assert_eq!(view.value("password"), "s3cret");
        assert!(!view.favorite);
        let rewritten = seal(&mut migrated).unwrap();
        assert_eq!(u16::from_le_bytes(rewritten[4..6].try_into().unwrap()), 2);
        assert!(!is_legacy_file(&rewritten).unwrap());
        let again = unlock_with_password(&rewritten, &pw("correct horse battery staple")).unwrap();
        assert_eq!(again.body.get("legacy").unwrap().value("username"), "ada");
    }

    #[test]
    fn unknown_version_is_rejected() {
        let mut sealed = seal(&mut sample()).unwrap();
        sealed[4] = 9;
        sealed[5] = 0;
        assert_eq!(
            validate_sealed(&sealed).unwrap_err(),
            Error::UnsupportedVersion
        );
    }

    #[test]
    fn malformed_input_never_panics() {
        let samples: &[&[u8]] = &[
            b"",
            b"KVLT",
            b"not a vault file",
            &[0u8; 8],
            &[0xff; 64],
            &[0u8; 128],
        ];
        for bytes in samples {
            let _ = validate_sealed(bytes);
            let _ = unlock_with_password(bytes, &pw("correct horse battery staple"));
        }
        let mut junk = [0u8; 96];
        for length in [0usize, 1, 3, 9, 16, 40, 96] {
            junk[length.saturating_sub(1)] = 0x5a;
            let _ = unlock_with_password(&junk[..length], &pw("x"));
        }
        let mut sealed = seal(&mut sample()).unwrap();
        if sealed.len() > 20 {
            sealed[20] ^= 0xff;
        }
        let _ = unlock_with_password(&sealed, &pw("correct horse battery staple"));
    }

    #[test]
    fn unlock_with_mobile_kdf_reports_milliseconds() {
        let kdf = KdfParams::mobile_default().unwrap();
        let started = std::time::Instant::now();
        let mut opened = create_vault(&pw("correct horse battery staple"), kdf, 1).unwrap();
        let sealed = seal(&mut opened).unwrap();
        let created_ms = started.elapsed().as_secs_f64() * 1000.0;
        let unlocking = std::time::Instant::now();
        let again = unlock_with_password(&sealed, &pw("correct horse battery staple")).unwrap();
        let unlock_ms = unlocking.elapsed().as_secs_f64() * 1000.0;
        eprintln!("CREATE_MS={created_ms}");
        eprintln!("UNLOCK_MS={unlock_ms}");
        assert_eq!(again.header.vault_id, opened.header.vault_id);
        assert!(unlocking.elapsed().as_secs() < 30);
    }
}
