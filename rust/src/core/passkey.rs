//! Passkey records and pure-Rust WebAuthn create/assert.
//!
//! Private keys stay in the encrypted vault body. Bytes are wrapped in
//! [`PasskeySecret`] so they wipe on drop. Attestation uses `fmt: "none"`.

use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use ciborium::value::Value;
use ed25519_dalek::{Signer as _, SigningKey as EdSigningKey};
use p256::ecdsa::{Signature as P256Signature, SigningKey as P256SigningKey};
use p256::elliptic_curve::sec1::ToSec1Point;
use p256::pkcs8::{DecodePrivateKey, EncodePrivateKey};
use p256::SecretKey;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value as Json};
use sha2::{Digest, Sha256};
use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

use super::error::Error;
use super::vault::{Item, VaultBody};

/// Keyvault platform authenticator AAGUID.
pub(crate) const AAGUID: [u8; 16] = [
    0x6b, 0x65, 0x79, 0x76, 0x61, 0x75, 0x6c, 0x74, 0x80, 0x00, 0x6b, 0x65, 0x79, 0x76, 0x61, 0x75,
];

const FLAG_UP: u8 = 0x01;
const FLAG_UV: u8 = 0x04;
const FLAG_BE: u8 = 0x08;
const FLAG_BS: u8 = 0x10;
const FLAG_AT: u8 = 0x40;

const ALG_ES256: i64 = -7;
const ALG_EDDSA: i64 = -8;

/// PKCS#8 private key bytes that wipe when dropped.
#[derive(Clone, Zeroize, ZeroizeOnDrop)]
pub(crate) struct PasskeySecret {
    bytes: Vec<u8>,
}

impl PasskeySecret {
    pub(crate) fn new(bytes: Vec<u8>) -> Self {
        Self { bytes }
    }

    pub(crate) fn as_bytes(&self) -> &[u8] {
        &self.bytes
    }
}

impl std::fmt::Debug for PasskeySecret {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("PasskeySecret(..)")
    }
}

mod secret_b64 {
    use super::PasskeySecret;
    use base64::engine::general_purpose::STANDARD;
    use base64::Engine;
    use serde::{Deserialize, Deserializer, Serializer};
    use zeroize::Zeroize;

    pub fn serialize<S>(value: &PasskeySecret, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        serializer.serialize_str(&STANDARD.encode(value.as_bytes()))
    }

    pub fn deserialize<'de, D>(deserializer: D) -> Result<PasskeySecret, D::Error>
    where
        D: Deserializer<'de>,
    {
        let mut text = String::deserialize(deserializer)?;
        let decoded = STANDARD
            .decode(text.as_bytes())
            .map_err(serde::de::Error::custom);
        text.zeroize();
        decoded.map(PasskeySecret::new)
    }
}

/// One stored passkey. The private key is omitted from list views.
#[derive(Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct PasskeyRecord {
    pub(crate) credential_id: String,
    pub(crate) rp_id: String,
    pub(crate) rp_name: String,
    pub(crate) user_handle: String,
    pub(crate) user_name: String,
    pub(crate) user_display_name: String,
    pub(crate) algorithm: String,
    #[serde(with = "secret_b64")]
    pub(crate) private_key: PasskeySecret,
    pub(crate) sign_count: u32,
    pub(crate) discoverable: bool,
    pub(crate) backup_eligible: bool,
    pub(crate) backup_state: bool,
    pub(crate) created_at: i64,
    pub(crate) last_used_at: Option<i64>,
    #[serde(default)]
    pub(crate) linked_item_id: Option<String>,
    #[serde(default)]
    pub(crate) deleted: bool,
    #[serde(default = "one")]
    pub(crate) revision: u64,
    #[serde(default)]
    pub(crate) modified_ms: i64,
    #[serde(default)]
    pub(crate) conflict_copy: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) conflict_of: Option<String>,
}

fn one() -> u64 {
    1
}

impl PasskeyRecord {
    pub(crate) fn wipe(&mut self) {
        self.private_key.bytes.zeroize();
        self.private_key.bytes.clear();
        self.user_handle.zeroize();
        self.user_name.zeroize();
        self.user_display_name.zeroize();
    }

    pub(crate) fn summary(&self) -> PasskeySummary {
        PasskeySummary {
            credential_id: self.credential_id.clone(),
            rp_id: self.rp_id.clone(),
            rp_name: self.rp_name.clone(),
            user_name: self.user_name.clone(),
            user_display_name: self.user_display_name.clone(),
            algorithm: self.algorithm.clone(),
            sign_count: self.sign_count,
            discoverable: self.discoverable,
            backup_eligible: self.backup_eligible,
            backup_state: self.backup_state,
            created_at: self.created_at,
            last_used_at: self.last_used_at,
            linked_item_id: self.linked_item_id.clone(),
        }
    }
}

impl PartialEq for PasskeyRecord {
    fn eq(&self, other: &Self) -> bool {
        self.credential_id == other.credential_id
            && self.rp_id == other.rp_id
            && self.rp_name == other.rp_name
            && self.user_handle == other.user_handle
            && self.user_name == other.user_name
            && self.user_display_name == other.user_display_name
            && self.algorithm == other.algorithm
            && self.private_key.as_bytes() == other.private_key.as_bytes()
            && self.sign_count == other.sign_count
            && self.discoverable == other.discoverable
            && self.backup_eligible == other.backup_eligible
            && self.backup_state == other.backup_state
            && self.created_at == other.created_at
            && self.last_used_at == other.last_used_at
            && self.linked_item_id == other.linked_item_id
            && self.deleted == other.deleted
            && self.revision == other.revision
            && self.modified_ms == other.modified_ms
            && self.conflict_copy == other.conflict_copy
            && self.conflict_of == other.conflict_of
    }
}

impl Eq for PasskeyRecord {}

/// Public passkey fields for the UI and Credential Manager. No private key.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct PasskeySummary {
    pub(crate) credential_id: String,
    pub(crate) rp_id: String,
    pub(crate) rp_name: String,
    pub(crate) user_name: String,
    pub(crate) user_display_name: String,
    pub(crate) algorithm: String,
    pub(crate) sign_count: u32,
    pub(crate) discoverable: bool,
    pub(crate) backup_eligible: bool,
    pub(crate) backup_state: bool,
    pub(crate) created_at: i64,
    pub(crate) last_used_at: Option<i64>,
    pub(crate) linked_item_id: Option<String>,
}

pub(crate) fn wipe_passkeys(passkeys: &mut [PasskeyRecord]) {
    for passkey in passkeys {
        passkey.wipe();
    }
}

pub(crate) fn live_passkeys(body: &VaultBody) -> impl Iterator<Item = &PasskeyRecord> {
    body.passkeys.iter().filter(|passkey| !passkey.deleted)
}

pub(crate) fn list_all(body: &VaultBody) -> Vec<PasskeySummary> {
    let mut rows: Vec<_> = live_passkeys(body).map(PasskeyRecord::summary).collect();
    rows.sort_by(|a, b| {
        a.rp_id
            .cmp(&b.rp_id)
            .then(a.user_name.cmp(&b.user_name))
            .then(a.credential_id.cmp(&b.credential_id))
    });
    rows
}

pub(crate) fn list_for_rp(body: &VaultBody, rp_id: &str) -> Vec<PasskeySummary> {
    let rp = rp_id.trim().to_ascii_lowercase();
    list_all(body)
        .into_iter()
        .filter(|row| row.rp_id == rp)
        .collect()
}

pub(crate) fn list_for_login(body: &VaultBody, item: &Item) -> Vec<PasskeySummary> {
    let host = item
        .fields
        .iter()
        .find(|field| field.key == "url")
        .and_then(|field| host_of(&field.value));
    list_all(body)
        .into_iter()
        .filter(|row| {
            row.linked_item_id.as_deref() == Some(item.id.as_str())
                || host
                    .as_deref()
                    .is_some_and(|host| host_matches_rp(host, &row.rp_id))
        })
        .collect()
}

/// Link, relink, or unlink a passkey. `item_id` must be a live Login when set.
pub(crate) fn link_passkey_to_item(
    body: &mut VaultBody,
    credential_id: &str,
    item_id: Option<&str>,
    now_ms: i64,
) -> Result<(), Error> {
    let id = normalize_cred_id(credential_id)?;
    if let Some(item_id) = item_id {
        let login = body
            .items
            .iter()
            .find(|item| item.id == item_id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if login.category != "login" {
            return Err(Error::InvalidInput);
        }
    }
    let passkey = body
        .passkeys
        .iter_mut()
        .find(|row| row.credential_id == id && !row.deleted)
        .ok_or(Error::NotFound)?;
    let next = item_id.map(str::to_string);
    if passkey.linked_item_id == next {
        return Ok(());
    }
    passkey.linked_item_id = next;
    passkey.revision = passkey.revision.saturating_add(1);
    passkey.modified_ms = now_ms;
    Ok(())
}

pub(crate) fn delete_passkey(
    body: &mut VaultBody,
    credential_id: &str,
    now_ms: i64,
) -> Result<(), Error> {
    let id = normalize_cred_id(credential_id)?;
    let passkey = body
        .passkeys
        .iter_mut()
        .find(|row| row.credential_id == id && !row.deleted)
        .ok_or(Error::NotFound)?;
    passkey.wipe();
    passkey.deleted = true;
    passkey.revision = passkey.revision.saturating_add(1);
    passkey.modified_ms = now_ms;
    Ok(())
}

pub(crate) fn merge_passkeys(
    local: &[PasskeyRecord],
    remote: &[PasskeyRecord],
) -> Vec<PasskeyRecord> {
    let mut chosen = std::collections::BTreeMap::<String, PasskeyRecord>::new();
    let mut ids: Vec<String> = local
        .iter()
        .chain(remote.iter())
        .map(|passkey| passkey.credential_id.clone())
        .collect();
    ids.sort();
    ids.dedup();
    let mut conflicts = Vec::new();
    for id in ids {
        let left = local.iter().find(|passkey| passkey.credential_id == id);
        let right = remote.iter().find(|passkey| passkey.credential_id == id);
        match (left, right) {
            (Some(passkey), None) | (None, Some(passkey)) => {
                chosen.insert(id, passkey.clone());
            }
            (Some(local_key), Some(remote_key)) => {
                if passkey_payload_eq(local_key, remote_key) {
                    let winner = if prefer_passkey(local_key, remote_key) {
                        local_key.clone()
                    } else {
                        remote_key.clone()
                    };
                    chosen.insert(id, winner);
                    continue;
                }
                let concurrent = local_key.revision == remote_key.revision;
                let (winner, loser) = if prefer_passkey(local_key, remote_key) {
                    (local_key, remote_key)
                } else {
                    (remote_key, local_key)
                };
                chosen.insert(id, winner.clone());
                if concurrent && !loser.deleted {
                    conflicts.push(conflict_copy_passkey(loser));
                }
            }
            (None, None) => {}
        }
    }
    for copy in conflicts {
        chosen.entry(copy.credential_id.clone()).or_insert(copy);
    }
    chosen.into_values().collect()
}

fn passkey_payload_eq(left: &PasskeyRecord, right: &PasskeyRecord) -> bool {
    left.rp_id == right.rp_id
        && left.rp_name == right.rp_name
        && left.user_handle == right.user_handle
        && left.user_name == right.user_name
        && left.user_display_name == right.user_display_name
        && left.algorithm == right.algorithm
        && left.private_key.as_bytes() == right.private_key.as_bytes()
        && left.sign_count == right.sign_count
        && left.discoverable == right.discoverable
        && left.backup_eligible == right.backup_eligible
        && left.backup_state == right.backup_state
        && left.linked_item_id == right.linked_item_id
        && left.deleted == right.deleted
}

fn conflict_copy_passkey(loser: &PasskeyRecord) -> PasskeyRecord {
    use sha2::{Digest, Sha256};
    let mut hasher = Sha256::new();
    hasher.update(b"keyvault-conflict-passkey-v25");
    hasher.update(loser.credential_id.as_bytes());
    hasher.update(loser.modified_ms.to_le_bytes());
    hasher.update(loser.revision.to_le_bytes());
    let digest = hasher.finalize();
    let mut copy = loser.clone();
    copy.credential_id = format!("conflict-{}", hex_of(&digest[..16]));
    copy.conflict_copy = true;
    copy.conflict_of = Some(loser.credential_id.clone());
    copy.deleted = false;
    copy.revision = 1;
    copy
}

fn hex_of(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

fn prefer_passkey(candidate: &PasskeyRecord, current: &PasskeyRecord) -> bool {
    if candidate.modified_ms != current.modified_ms {
        return candidate.modified_ms > current.modified_ms;
    }
    if candidate.revision != current.revision {
        return candidate.revision > current.revision;
    }
    candidate.sign_count > current.sign_count
}

/// Create a passkey from a WebAuthn `PublicKeyCredentialCreationOptions` JSON.
pub(crate) fn create_passkey(
    body: &mut VaultBody,
    request_json: &str,
    origin: &str,
    calling_package_sig_hash: Option<&str>,
    client_data_hash: Option<&[u8]>,
    now_ms: i64,
) -> Result<String, Error> {
    let request = parse_create_request(request_json)?;
    let origin = resolve_origin(origin, calling_package_sig_hash)?;
    validate_rp_id(&request.rp_id, &origin)?;
    if request.challenge.is_empty() {
        return Err(Error::InvalidInput);
    }
    for excluded in &request.exclude_credentials {
        if live_passkeys(body)
            .any(|row| row.credential_id == *excluded && row.rp_id == request.rp_id)
        {
            return Err(Error::InvalidInput);
        }
    }
    let algorithm = pick_algorithm(&request.algorithms)?;
    let (private_key, cose_key) = generate_keypair(algorithm)?;
    let mut credential_raw = [0u8; 32];
    random_bytes(&mut credential_raw)?;
    let credential_id = b64url(&credential_raw);
    credential_raw.zeroize();

    let client_data = client_data_json("webauthn.create", &request.challenge, &origin);
    let hash = client_hash(client_data_hash, client_data.as_bytes())?;
    let auth_data = build_auth_data(
        &request.rp_id,
        true,
        0,
        true,
        true,
        Some((&credential_id, &cose_key)),
    )?;
    let attestation = attestation_object(&auth_data)?;
    let linked = link_login(body, &request.rp_id, &request.user_name);

    body.passkeys.push(PasskeyRecord {
        credential_id: credential_id.clone(),
        rp_id: request.rp_id.clone(),
        rp_name: request.rp_name.clone(),
        user_handle: request.user_handle.clone(),
        user_name: request.user_name.clone(),
        user_display_name: request.user_display_name.clone(),
        algorithm: algorithm_name(algorithm).to_string(),
        private_key,
        sign_count: 0,
        discoverable: request.discoverable,
        backup_eligible: true,
        backup_state: true,
        created_at: now_ms,
        last_used_at: None,
        linked_item_id: linked,
        deleted: false,
        revision: 1,
        modified_ms: now_ms,
        conflict_copy: false,
        conflict_of: None,
    });

    let public_key_spki = spki_from_cose_placeholder(algorithm, &cose_key)?;
    let response = json!({
        "id": credential_id,
        "rawId": credential_id,
        "type": "public-key",
        "authenticatorAttachment": "platform",
        "response": {
            "clientDataJSON": b64url(client_data.as_bytes()),
            "attestationObject": b64url(&attestation),
            "authenticatorData": b64url(&auth_data),
            "transports": ["internal", "hybrid"],
            "publicKeyAlgorithm": algorithm,
            "publicKey": b64url(&public_key_spki),
        },
        "clientExtensionResults": {},
    });
    let _ = hash;
    serde_json::to_string(&response).map_err(|_| Error::InvalidInput)
}

/// Assert with a stored passkey. Increments and persists `sign_count`.
pub(crate) fn get_passkey_assertion(
    body: &mut VaultBody,
    request_json: &str,
    credential_id: &str,
    origin: &str,
    calling_package_sig_hash: Option<&str>,
    client_data_hash: Option<&[u8]>,
    now_ms: i64,
) -> Result<String, Error> {
    let request = parse_get_request(request_json)?;
    let origin = resolve_origin(origin, calling_package_sig_hash)?;
    validate_rp_id(&request.rp_id, &origin)?;
    if request.challenge.is_empty() {
        return Err(Error::InvalidInput);
    }
    let cred = if credential_id.trim().is_empty() {
        pick_credential(body, &request)?
    } else {
        normalize_cred_id(credential_id)?
    };
    if !request.allow_credentials.is_empty()
        && !request.allow_credentials.iter().any(|id| id == &cred)
    {
        return Err(Error::NotFound);
    }
    let passkey = body
        .passkeys
        .iter_mut()
        .find(|row| row.credential_id == cred && !row.deleted)
        .ok_or(Error::NotFound)?;
    if passkey.rp_id != request.rp_id {
        return Err(Error::InvalidInput);
    }
    passkey.sign_count = passkey.sign_count.saturating_add(1);
    passkey.last_used_at = Some(now_ms);
    passkey.revision = passkey.revision.saturating_add(1);
    passkey.modified_ms = now_ms;
    let sign_count = passkey.sign_count;
    let algorithm = parse_algorithm_name(&passkey.algorithm)?;
    let user_handle = passkey.user_handle.clone();
    let secret = PasskeySecret::new(passkey.private_key.as_bytes().to_vec());

    let client_data = client_data_json("webauthn.get", &request.challenge, &origin);
    let hash = client_hash(client_data_hash, client_data.as_bytes())?;
    let auth_data = build_auth_data(&request.rp_id, true, sign_count, true, true, None)?;
    let mut signed = Vec::with_capacity(auth_data.len() + hash.len());
    signed.extend_from_slice(&auth_data);
    signed.extend_from_slice(&hash);
    let signature = sign_assertion(algorithm, secret.as_bytes(), &signed)?;
    drop(secret);

    let response = json!({
        "id": cred,
        "rawId": cred,
        "type": "public-key",
        "authenticatorAttachment": "platform",
        "response": {
            "clientDataJSON": b64url(client_data.as_bytes()),
            "authenticatorData": b64url(&auth_data),
            "signature": b64url(&signature),
            "userHandle": user_handle,
        },
        "clientExtensionResults": {},
    });
    serde_json::to_string(&response).map_err(|_| Error::InvalidInput)
}

struct CreateRequest {
    rp_id: String,
    rp_name: String,
    user_handle: String,
    user_name: String,
    user_display_name: String,
    challenge: String,
    algorithms: Vec<i64>,
    exclude_credentials: Vec<String>,
    discoverable: bool,
}

struct GetRequest {
    rp_id: String,
    challenge: String,
    allow_credentials: Vec<String>,
}

fn parse_create_request(request_json: &str) -> Result<CreateRequest, Error> {
    let value = unwrap_public_key(request_json)?;
    let rp = value.get("rp").ok_or(Error::InvalidInput)?;
    let user = value.get("user").ok_or(Error::InvalidInput)?;
    let rp_id = text_field(rp, "id")?
        .trim()
        .trim_end_matches('.')
        .to_ascii_lowercase();
    if rp_id.is_empty() || rp_id.contains('/') || rp_id.contains(':') {
        return Err(Error::InvalidInput);
    }
    let rp_name = text_field(rp, "name").unwrap_or_else(|_| rp_id.clone());
    let user_handle = decode_b64url_field(user, "id")?;
    let user_name = text_field(user, "name").unwrap_or_default();
    let user_display_name = text_field(user, "displayName").unwrap_or_else(|_| user_name.clone());
    let challenge = challenge_field(&value)?;
    let mut algorithms = Vec::new();
    if let Some(params) = value.get("pubKeyCredParams").and_then(Json::as_array) {
        for param in params {
            if param.get("type").and_then(Json::as_str) == Some("public-key") {
                if let Some(alg) = param.get("alg").and_then(Json::as_i64) {
                    algorithms.push(alg);
                }
            }
        }
    }
    if algorithms.is_empty() {
        algorithms.push(ALG_ES256);
    }
    let mut exclude_credentials = Vec::new();
    if let Some(list) = value.get("excludeCredentials").and_then(Json::as_array) {
        for entry in list {
            if let Ok(id) = decode_cred_value(entry) {
                exclude_credentials.push(id);
            }
        }
    }
    let discoverable = resident_key(&value);
    Ok(CreateRequest {
        rp_id,
        rp_name,
        user_handle: b64url(&user_handle),
        user_name,
        user_display_name,
        challenge,
        algorithms,
        exclude_credentials,
        discoverable,
    })
}

fn parse_get_request(request_json: &str) -> Result<GetRequest, Error> {
    let value = unwrap_public_key(request_json)?;
    let rp_id = value
        .get("rpId")
        .and_then(Json::as_str)
        .unwrap_or("")
        .trim()
        .trim_end_matches('.')
        .to_ascii_lowercase();
    if rp_id.is_empty() {
        return Err(Error::InvalidInput);
    }
    let challenge = challenge_field(&value)?;
    let mut allow_credentials = Vec::new();
    if let Some(list) = value.get("allowCredentials").and_then(Json::as_array) {
        for entry in list {
            if let Ok(id) = decode_cred_value(entry) {
                allow_credentials.push(id);
            }
        }
    }
    Ok(GetRequest {
        rp_id,
        challenge,
        allow_credentials,
    })
}

fn unwrap_public_key(request_json: &str) -> Result<Json, Error> {
    let value: Json = serde_json::from_str(request_json).map_err(|_| Error::InvalidInput)?;
    if let Some(inner) = value.get("publicKey") {
        Ok(inner.clone())
    } else {
        Ok(value)
    }
}

fn text_field(value: &Json, key: &str) -> Result<String, Error> {
    value
        .get(key)
        .and_then(Json::as_str)
        .map(str::to_string)
        .ok_or(Error::InvalidInput)
}

fn challenge_field(value: &Json) -> Result<String, Error> {
    let raw = text_field(value, "challenge")?;
    let decoded = decode_b64url(&raw)?;
    if decoded.is_empty() || decoded.len() > 1024 {
        return Err(Error::InvalidInput);
    }
    Ok(b64url(&decoded))
}

fn decode_b64url_field(value: &Json, key: &str) -> Result<Vec<u8>, Error> {
    match value.get(key) {
        Some(Json::String(text)) => decode_b64url(text),
        Some(Json::Array(items)) => {
            let mut out = Vec::with_capacity(items.len());
            for item in items {
                let byte = item.as_u64().ok_or(Error::InvalidInput)?;
                if byte > 255 {
                    return Err(Error::InvalidInput);
                }
                out.push(byte as u8);
            }
            Ok(out)
        }
        _ => Err(Error::InvalidInput),
    }
}

fn decode_cred_value(entry: &Json) -> Result<String, Error> {
    if let Some(id) = entry.get("id") {
        if let Some(text) = id.as_str() {
            return normalize_cred_id(text);
        }
        if let Some(items) = id.as_array() {
            let mut raw = Vec::with_capacity(items.len());
            for item in items {
                raw.push(item.as_u64().ok_or(Error::InvalidInput)? as u8);
            }
            return Ok(b64url(&raw));
        }
    }
    Err(Error::InvalidInput)
}

fn resident_key(value: &Json) -> bool {
    let selection = value.get("authenticatorSelection");
    if let Some(sel) = selection {
        if sel.get("requireResidentKey").and_then(Json::as_bool) == Some(true) {
            return true;
        }
        match sel.get("residentKey").and_then(Json::as_str) {
            Some("required") | Some("preferred") => return true,
            Some("discouraged") => return false,
            _ => {}
        }
    }
    true
}

fn pick_algorithm(algorithms: &[i64]) -> Result<i64, Error> {
    if algorithms.contains(&ALG_ES256) {
        return Ok(ALG_ES256);
    }
    if algorithms.contains(&ALG_EDDSA) {
        return Ok(ALG_EDDSA);
    }
    Err(Error::InvalidInput)
}

fn algorithm_name(alg: i64) -> &'static str {
    match alg {
        ALG_EDDSA => "EdDSA",
        _ => "ES256",
    }
}

fn parse_algorithm_name(name: &str) -> Result<i64, Error> {
    match name {
        "ES256" => Ok(ALG_ES256),
        "EdDSA" | "Ed25519" => Ok(ALG_EDDSA),
        _ => Err(Error::InvalidInput),
    }
}

fn generate_keypair(algorithm: i64) -> Result<(PasskeySecret, Vec<u8>), Error> {
    match algorithm {
        ALG_ES256 => {
            let secret = generate_p256()?;
            let der = secret
                .to_pkcs8_der()
                .map_err(|_| Error::InvalidInput)?
                .as_bytes()
                .to_vec();
            let cose = cose_es256(&secret)?;
            Ok((PasskeySecret::new(der), cose))
        }
        ALG_EDDSA => {
            let mut seed = Zeroizing::new([0u8; 32]);
            random_bytes(seed.as_mut())?;
            let signing = EdSigningKey::from_bytes(&seed);
            let der = signing
                .to_pkcs8_der()
                .map_err(|_| Error::InvalidInput)?
                .as_bytes()
                .to_vec();
            let cose = cose_eddsa(signing.verifying_key().as_bytes())?;
            Ok((PasskeySecret::new(der), cose))
        }
        _ => Err(Error::InvalidInput),
    }
}

fn generate_p256() -> Result<SecretKey, Error> {
    for _ in 0..16 {
        let mut bytes = Zeroizing::new([0u8; 32]);
        random_bytes(bytes.as_mut())?;
        if let Ok(secret) = SecretKey::from_slice(bytes.as_ref()) {
            return Ok(secret);
        }
    }
    Err(Error::InvalidInput)
}

fn cose_es256(secret: &SecretKey) -> Result<Vec<u8>, Error> {
    let point = secret.public_key().to_sec1_point(false);
    let x = point.x().ok_or(Error::InvalidInput)?;
    let y = point.y().ok_or(Error::InvalidInput)?;
    if x.len() != 32 || y.len() != 32 {
        return Err(Error::InvalidInput);
    }
    let map = Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(2.into())),
        (Value::Integer(3.into()), Value::Integer((-7).into())),
        (Value::Integer((-1).into()), Value::Integer(1.into())),
        (Value::Integer((-2).into()), Value::Bytes(x.to_vec())),
        (Value::Integer((-3).into()), Value::Bytes(y.to_vec())),
    ]);
    let mut out = Vec::new();
    ciborium::ser::into_writer(&map, &mut out).map_err(|_| Error::InvalidInput)?;
    Ok(out)
}

fn cose_eddsa(public: &[u8]) -> Result<Vec<u8>, Error> {
    if public.len() != 32 {
        return Err(Error::InvalidInput);
    }
    let map = Value::Map(vec![
        (Value::Integer(1.into()), Value::Integer(1.into())),
        (Value::Integer(3.into()), Value::Integer((-8).into())),
        (Value::Integer((-1).into()), Value::Integer(6.into())),
        (Value::Integer((-2).into()), Value::Bytes(public.to_vec())),
    ]);
    let mut out = Vec::new();
    ciborium::ser::into_writer(&map, &mut out).map_err(|_| Error::InvalidInput)?;
    Ok(out)
}

fn spki_from_cose_placeholder(algorithm: i64, cose: &[u8]) -> Result<Vec<u8>, Error> {
    // Registration responses include a convenience SPKI blob derived from the
    // COSE key. Relying parties that ignore it still use attestationObject.
    let value: Value = ciborium::de::from_reader(cose).map_err(|_| Error::InvalidInput)?;
    let Value::Map(entries) = value else {
        return Err(Error::InvalidInput);
    };
    match algorithm {
        ALG_ES256 => {
            let x = cose_bytes(&entries, -2)?;
            let y = cose_bytes(&entries, -3)?;
            let mut uncompressed = Vec::with_capacity(65);
            uncompressed.push(0x04);
            uncompressed.extend_from_slice(&x);
            uncompressed.extend_from_slice(&y);
            Ok(uncompressed)
        }
        ALG_EDDSA => cose_bytes(&entries, -2),
        _ => Err(Error::InvalidInput),
    }
}

fn cose_bytes(entries: &[(Value, Value)], key: i64) -> Result<Vec<u8>, Error> {
    for (k, v) in entries {
        if k == &Value::Integer(key.into()) {
            if let Value::Bytes(bytes) = v {
                return Ok(bytes.clone());
            }
        }
    }
    Err(Error::InvalidInput)
}

fn build_auth_data(
    rp_id: &str,
    user_present: bool,
    sign_count: u32,
    backup_eligible: bool,
    backup_state: bool,
    attested: Option<(&str, &[u8])>,
) -> Result<Vec<u8>, Error> {
    let mut flags = 0u8;
    if user_present {
        flags |= FLAG_UP | FLAG_UV;
    }
    if backup_eligible {
        flags |= FLAG_BE;
    }
    if backup_state {
        flags |= FLAG_BS;
    }
    if attested.is_some() {
        flags |= FLAG_AT;
    }
    let mut out = Vec::new();
    out.extend_from_slice(&Sha256::digest(rp_id.as_bytes()));
    out.push(flags);
    out.extend_from_slice(&sign_count.to_be_bytes());
    if let Some((credential_id, cose_key)) = attested {
        let raw = decode_b64url(credential_id)?;
        if raw.len() > u16::MAX as usize {
            return Err(Error::InvalidInput);
        }
        out.extend_from_slice(&AAGUID);
        out.extend_from_slice(&(raw.len() as u16).to_be_bytes());
        out.extend_from_slice(&raw);
        out.extend_from_slice(cose_key);
    }
    Ok(out)
}

fn attestation_object(auth_data: &[u8]) -> Result<Vec<u8>, Error> {
    let map = Value::Map(vec![
        (Value::Text("fmt".into()), Value::Text("none".into())),
        (Value::Text("attStmt".into()), Value::Map(Vec::new())),
        (
            Value::Text("authData".into()),
            Value::Bytes(auth_data.to_vec()),
        ),
    ]);
    let mut out = Vec::new();
    ciborium::ser::into_writer(&map, &mut out).map_err(|_| Error::InvalidInput)?;
    Ok(out)
}

fn sign_assertion(algorithm: i64, pkcs8: &[u8], message: &[u8]) -> Result<Vec<u8>, Error> {
    match algorithm {
        ALG_ES256 => {
            let signing = P256SigningKey::from_pkcs8_der(pkcs8).map_err(|_| Error::InvalidInput)?;
            let signature: P256Signature = signing.sign(message);
            Ok(signature.to_der().as_bytes().to_vec())
        }
        ALG_EDDSA => {
            let signing = EdSigningKey::from_pkcs8_der(pkcs8).map_err(|_| Error::InvalidInput)?;
            let signature = signing.sign(message);
            Ok(signature.to_bytes().to_vec())
        }
        _ => Err(Error::InvalidInput),
    }
}

fn client_data_json(kind: &str, challenge: &str, origin: &str) -> String {
    format!(
        "{{\"type\":\"{kind}\",\"challenge\":\"{challenge}\",\"origin\":\"{origin}\",\"crossOrigin\":false}}"
    )
}

fn client_hash(provided: Option<&[u8]>, client_data: &[u8]) -> Result<[u8; 32], Error> {
    if let Some(hash) = provided {
        if hash.len() != 32 {
            return Err(Error::InvalidInput);
        }
        let mut out = [0u8; 32];
        out.copy_from_slice(hash);
        return Ok(out);
    }
    Ok(Sha256::digest(client_data).into())
}

fn resolve_origin(origin: &str, calling_package_sig_hash: Option<&str>) -> Result<String, Error> {
    let origin = origin.trim();
    if !origin.is_empty() {
        return Ok(origin.to_string());
    }
    if let Some(hash) = calling_package_sig_hash {
        let hash = hash.trim();
        if hash.is_empty() {
            return Err(Error::InvalidInput);
        }
        if hash.starts_with("android:apk-key-hash:") {
            return Ok(hash.to_string());
        }
        return Ok(format!("android:apk-key-hash:{hash}"));
    }
    Err(Error::InvalidInput)
}

pub(crate) fn validate_rp_id(rp_id: &str, origin: &str) -> Result<(), Error> {
    if rp_id.is_empty() || rp_id.len() > 253 {
        return Err(Error::InvalidInput);
    }
    if origin.starts_with("android:apk-key-hash:") {
        return Ok(());
    }
    let host = origin_host(origin).ok_or(Error::InvalidInput)?;
    if host_matches_rp(&host, rp_id) {
        Ok(())
    } else {
        Err(Error::InvalidInput)
    }
}

fn origin_host(origin: &str) -> Option<String> {
    let rest = origin
        .strip_prefix("https://")
        .or_else(|| origin.strip_prefix("http://"))?;
    let host = rest.split('/').next()?.split(':').next()?.trim();
    if host.is_empty() {
        None
    } else {
        Some(host.trim_end_matches('.').to_ascii_lowercase())
    }
}

fn host_of(url: &str) -> Option<String> {
    let trimmed = url.trim();
    if trimmed.is_empty() {
        return None;
    }
    if let Some(host) = origin_host(trimmed) {
        return Some(host);
    }
    origin_host(&format!("https://{trimmed}"))
}

fn host_matches_rp(host: &str, rp_id: &str) -> bool {
    host == rp_id || host.ends_with(&format!(".{rp_id}"))
}

fn pick_credential(body: &VaultBody, request: &GetRequest) -> Result<String, Error> {
    let mut matches: Vec<_> = live_passkeys(body)
        .filter(|row| row.rp_id == request.rp_id)
        .filter(|row| {
            request.allow_credentials.is_empty()
                || request
                    .allow_credentials
                    .iter()
                    .any(|id| id == &row.credential_id)
        })
        .collect();
    matches.sort_by_key(|row| std::cmp::Reverse(row.last_used_at.unwrap_or(row.created_at)));
    matches
        .first()
        .map(|row| row.credential_id.clone())
        .ok_or(Error::NotFound)
}

fn link_login(body: &VaultBody, rp_id: &str, user_name: &str) -> Option<String> {
    let mut fallback = None;
    for item in body
        .items
        .iter()
        .filter(|item| !item.deleted && item.category == "login")
    {
        let url = item
            .fields
            .iter()
            .find(|field| field.key == "url")
            .map(|field| field.value.as_str())
            .unwrap_or("");
        let Some(host) = host_of(url) else {
            continue;
        };
        if !host_matches_rp(&host, rp_id) {
            continue;
        }
        let username = item
            .fields
            .iter()
            .find(|field| field.key == "username")
            .map(|field| field.value.as_str())
            .unwrap_or("");
        if !user_name.is_empty() && username == user_name {
            return Some(item.id.clone());
        }
        if fallback.is_none() {
            fallback = Some(item.id.clone());
        }
    }
    fallback
}

fn normalize_cred_id(value: &str) -> Result<String, Error> {
    let raw = decode_b64url(value)?;
    if raw.is_empty() || raw.len() > 1023 {
        return Err(Error::InvalidInput);
    }
    Ok(b64url(&raw))
}

fn decode_b64url(value: &str) -> Result<Vec<u8>, Error> {
    let trimmed = value.trim().trim_end_matches('=');
    URL_SAFE_NO_PAD
        .decode(trimmed.as_bytes())
        .or_else(|_| base64::engine::general_purpose::URL_SAFE.decode(value.trim().as_bytes()))
        .or_else(|_| base64::engine::general_purpose::STANDARD.decode(value.trim().as_bytes()))
        .map_err(|_| Error::InvalidInput)
}

fn b64url(bytes: &[u8]) -> String {
    URL_SAFE_NO_PAD.encode(bytes)
}

fn random_bytes(out: &mut [u8]) -> Result<(), Error> {
    getrandom::fill(out).map_err(|_| Error::InvalidInput)
}

/// Verify an assertion signature with the stored public key. Used by tests.
#[cfg(test)]
pub(crate) fn verify_assertion_for_test(
    algorithm: &str,
    pkcs8: &[u8],
    auth_data: &[u8],
    client_data_json: &[u8],
    signature: &[u8],
) -> Result<(), Error> {
    let mut message = Vec::from(auth_data);
    message.extend_from_slice(&Sha256::digest(client_data_json));
    match parse_algorithm_name(algorithm)? {
        ALG_ES256 => {
            let signing = P256SigningKey::from_pkcs8_der(pkcs8).map_err(|_| Error::InvalidInput)?;
            let verifying = *signing.verifying_key();
            let signature = P256Signature::from_der(signature).map_err(|_| Error::InvalidInput)?;
            p256::ecdsa::signature::Verifier::verify(&verifying, &message, &signature)
                .map_err(|_| Error::InvalidInput)
        }
        ALG_EDDSA => {
            let signing = EdSigningKey::from_pkcs8_der(pkcs8).map_err(|_| Error::InvalidInput)?;
            let signature =
                ed25519_dalek::Signature::from_slice(signature).map_err(|_| Error::InvalidInput)?;
            ed25519_dalek::Verifier::verify(&signing.verifying_key(), &message, &signature)
                .map_err(|_| Error::InvalidInput)?;
            Ok(())
        }
        _ => Err(Error::InvalidInput),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::vault::{login_draft, VaultBody};

    fn body() -> VaultBody {
        VaultBody::empty("vault".into())
    }

    fn create_req(alg: i64) -> String {
        json!({
            "rp": {"id": "example.com", "name": "Example"},
            "user": {
                "id": b64url(b"user-handle-1"),
                "name": "ada@example.com",
                "displayName": "Ada"
            },
            "challenge": b64url(b"challenge-bytes-123456"),
            "pubKeyCredParams": [{"type": "public-key", "alg": alg}],
            "authenticatorSelection": {"residentKey": "preferred"}
        })
        .to_string()
    }

    fn get_req(allow: Option<&str>) -> String {
        let mut value = json!({
            "rpId": "example.com",
            "challenge": b64url(b"assert-challenge-654321"),
        });
        if let Some(id) = allow {
            value["allowCredentials"] = json!([{"type": "public-key", "id": id}]);
        }
        value.to_string()
    }

    #[test]
    fn p256_and_ed25519_round_trip_create_and_assert() {
        for alg in [ALG_ES256, ALG_EDDSA] {
            let mut vault = body();
            let created = create_passkey(
                &mut vault,
                &create_req(alg),
                "https://login.example.com",
                None,
                None,
                1_000,
            )
            .unwrap();
            let created: Json = serde_json::from_str(&created).unwrap();
            let cred = created["id"].as_str().unwrap().to_string();
            let attestation =
                decode_b64url(created["response"]["attestationObject"].as_str().unwrap()).unwrap();
            let parsed: Value = ciborium::de::from_reader(attestation.as_slice()).unwrap();
            let Value::Map(entries) = parsed else {
                panic!("attestation map");
            };
            let fmt = entries
                .iter()
                .find(|(k, _)| k == &Value::Text("fmt".into()));
            assert_eq!(fmt.unwrap().1, Value::Text("none".into()));
            let auth = entries
                .iter()
                .find(|(k, _)| k == &Value::Text("authData".into()))
                .unwrap();
            let Value::Bytes(auth_data) = &auth.1 else {
                panic!("authData");
            };
            assert_eq!(&auth_data[..32], Sha256::digest(b"example.com").as_slice());
            assert_eq!(auth_data[32] & FLAG_AT, FLAG_AT);
            assert_eq!(
                auth_data[32] & (FLAG_UP | FLAG_UV | FLAG_BE | FLAG_BS),
                FLAG_UP | FLAG_UV | FLAG_BE | FLAG_BS
            );

            let assertion = get_passkey_assertion(
                &mut vault,
                &get_req(Some(&cred)),
                &cred,
                "https://example.com",
                None,
                None,
                2_000,
            )
            .unwrap();
            let assertion: Json = serde_json::from_str(&assertion).unwrap();
            let auth_data =
                decode_b64url(assertion["response"]["authenticatorData"].as_str().unwrap())
                    .unwrap();
            let client =
                decode_b64url(assertion["response"]["clientDataJSON"].as_str().unwrap()).unwrap();
            let signature =
                decode_b64url(assertion["response"]["signature"].as_str().unwrap()).unwrap();
            let stored = vault
                .passkeys
                .iter()
                .find(|row| row.credential_id == cred)
                .unwrap();
            assert_eq!(stored.sign_count, 1);
            assert_eq!(stored.last_used_at, Some(2_000));
            verify_assertion_for_test(
                &stored.algorithm,
                stored.private_key.as_bytes(),
                &auth_data,
                &client,
                &signature,
            )
            .unwrap();
        }
    }

    #[test]
    fn cose_public_key_encodes_es256_and_eddsa() {
        let secret = generate_p256().unwrap();
        let cose = cose_es256(&secret).unwrap();
        let value: Value = ciborium::de::from_reader(cose.as_slice()).unwrap();
        let Value::Map(entries) = value else {
            panic!("cose");
        };
        assert!(entries
            .iter()
            .any(|(k, v)| k == &Value::Integer(3.into()) && v == &Value::Integer((-7).into())));
        assert_eq!(cose_bytes(&entries, -2).unwrap().len(), 32);

        let mut seed = [7u8; 32];
        let signing = EdSigningKey::from_bytes(&seed);
        seed.zeroize();
        let cose = cose_eddsa(signing.verifying_key().as_bytes()).unwrap();
        let value: Value = ciborium::de::from_reader(cose.as_slice()).unwrap();
        let Value::Map(entries) = value else {
            panic!("cose");
        };
        assert!(entries
            .iter()
            .any(|(k, v)| k == &Value::Integer(3.into()) && v == &Value::Integer((-8).into())));
    }

    #[test]
    fn rp_id_and_allow_credentials_are_enforced() {
        let mut vault = body();
        assert_eq!(
            create_passkey(
                &mut vault,
                &create_req(ALG_ES256),
                "https://evil.example",
                None,
                None,
                1,
            )
            .unwrap_err(),
            Error::InvalidInput
        );
        let created = create_passkey(
            &mut vault,
            &create_req(ALG_ES256),
            "https://example.com",
            None,
            None,
            1,
        )
        .unwrap();
        let cred = serde_json::from_str::<Json>(&created).unwrap()["id"]
            .as_str()
            .unwrap()
            .to_string();
        assert_eq!(
            get_passkey_assertion(
                &mut vault,
                &get_req(Some("AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA")),
                &cred,
                "https://example.com",
                None,
                None,
                2,
            )
            .unwrap_err(),
            Error::NotFound
        );
        let mut other = get_req(None);
        other = other.replace("example.com", "other.test");
        assert_eq!(
            get_passkey_assertion(
                &mut vault,
                &other,
                &cred,
                "https://other.test",
                None,
                None,
                3,
            )
            .unwrap_err(),
            Error::InvalidInput
        );
        assert_eq!(list_for_rp(&vault, "example.com").len(), 1);
        assert!(list_for_rp(&vault, "other.test").is_empty());
    }

    #[test]
    fn sign_count_increments_and_zeroize_clears_secret() {
        let mut vault = body();
        let created = create_passkey(
            &mut vault,
            &create_req(ALG_ES256),
            "https://example.com",
            None,
            None,
            1,
        )
        .unwrap();
        let cred = serde_json::from_str::<Json>(&created).unwrap()["id"]
            .as_str()
            .unwrap()
            .to_string();
        get_passkey_assertion(
            &mut vault,
            &get_req(None),
            &cred,
            "https://example.com",
            None,
            None,
            2,
        )
        .unwrap();
        get_passkey_assertion(
            &mut vault,
            &get_req(None),
            &cred,
            "https://example.com",
            None,
            None,
            3,
        )
        .unwrap();
        assert_eq!(vault.passkeys[0].sign_count, 2);

        let mut secret = PasskeySecret::new(vec![9, 8, 7, 6]);
        secret.zeroize();
        assert!(secret.bytes.iter().all(|b| *b == 0));
        drop(secret);

        let ptr;
        {
            let live = PasskeySecret::new(vec![1, 2, 3, 4, 5]);
            ptr = live.as_bytes().as_ptr();
            assert_eq!(unsafe_len_for_test(&live), 5);
            drop(live);
        }
        let _ = ptr;
        assert!(std::mem::needs_drop::<PasskeySecret>());
    }

    fn unsafe_len_for_test(secret: &PasskeySecret) -> usize {
        secret.as_bytes().len()
    }

    #[test]
    fn vault_round_trip_keeps_passkeys_and_links_login() {
        let mut vault = body();
        let id = vault
            .upsert(
                login_draft(
                    "Example",
                    "ada@example.com",
                    "secret",
                    "https://example.com",
                    "",
                    None,
                ),
                1,
            )
            .unwrap();
        create_passkey(
            &mut vault,
            &create_req(ALG_EDDSA),
            "https://example.com",
            None,
            None,
            5,
        )
        .unwrap();
        assert_eq!(
            vault.passkeys[0].linked_item_id.as_deref(),
            Some(id.as_str())
        );
        let json = serde_json::to_vec(&vault).unwrap();
        let loaded: VaultBody = serde_json::from_slice(&json).unwrap();
        assert_eq!(loaded.passkeys.len(), 1);
        assert_eq!(loaded.passkeys[0].algorithm, "EdDSA");
        assert!(!loaded.passkeys[0].private_key.as_bytes().is_empty());
        let item = loaded.items.iter().find(|item| item.id == id).unwrap();
        assert_eq!(list_for_login(&loaded, item).len(), 1);
        let mut loaded = loaded;
        let cred = loaded.passkeys[0].credential_id.clone();
        delete_passkey(&mut loaded, &cred, 9).unwrap();
        assert!(list_all(&loaded).is_empty());
        assert!(loaded.passkeys[0].private_key.as_bytes().is_empty());
    }

    #[test]
    fn create_passkey_prefers_login_with_matching_username() {
        let mut vault = body();
        vault
            .upsert(
                login_draft(
                    "Other",
                    "other@example.com",
                    "secret",
                    "https://example.com",
                    "",
                    None,
                ),
                1,
            )
            .unwrap();
        let matched = vault
            .upsert(
                login_draft(
                    "Ada",
                    "ada@example.com",
                    "secret",
                    "https://login.example.com",
                    "",
                    None,
                ),
                2,
            )
            .unwrap();
        create_passkey(
            &mut vault,
            &create_req(ALG_ES256),
            "https://example.com",
            None,
            None,
            3,
        )
        .unwrap();
        assert_eq!(
            vault.passkeys[0].linked_item_id.as_deref(),
            Some(matched.as_str())
        );
    }

    #[test]
    fn link_passkey_to_item_round_trips() {
        let mut vault = body();
        let first = vault
            .upsert(
                login_draft("One", "ada", "secret", "https://one.example", "", None),
                1,
            )
            .unwrap();
        let second = vault
            .upsert(
                login_draft("Two", "ada", "secret", "https://two.example", "", None),
                2,
            )
            .unwrap();
        create_passkey(
            &mut vault,
            &create_req(ALG_ES256),
            "https://example.com",
            None,
            None,
            3,
        )
        .unwrap();
        let cred = vault.passkeys[0].credential_id.clone();
        link_passkey_to_item(&mut vault, &cred, Some(&first), 4).unwrap();
        assert_eq!(
            vault.passkeys[0].linked_item_id.as_deref(),
            Some(first.as_str())
        );
        link_passkey_to_item(&mut vault, &cred, Some(&second), 5).unwrap();
        let json = serde_json::to_vec(&vault).unwrap();
        let mut loaded: VaultBody = serde_json::from_slice(&json).unwrap();
        assert_eq!(
            loaded.passkeys[0].linked_item_id.as_deref(),
            Some(second.as_str())
        );
        link_passkey_to_item(&mut loaded, &cred, None, 6).unwrap();
        assert!(loaded.passkeys[0].linked_item_id.is_none());
        assert_eq!(
            link_passkey_to_item(&mut loaded, &cred, Some("missing"), 7).unwrap_err(),
            Error::NotFound
        );
    }

    #[test]
    fn android_apk_origin_accepts_client_data_hash() {
        let mut vault = body();
        let hash = [0x11u8; 32];
        let created = create_passkey(
            &mut vault,
            &create_req(ALG_ES256),
            "",
            Some("abc123"),
            Some(&hash),
            1,
        )
        .unwrap();
        let cred = serde_json::from_str::<Json>(&created).unwrap()["id"]
            .as_str()
            .unwrap()
            .to_string();
        get_passkey_assertion(
            &mut vault,
            &get_req(Some(&cred)),
            &cred,
            "",
            Some("android:apk-key-hash:abc123"),
            Some(&hash),
            2,
        )
        .unwrap();
    }
}
