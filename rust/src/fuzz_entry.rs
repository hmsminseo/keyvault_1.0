//! Entry points for cargo-fuzz. Built only with `--features fuzzing`.
//! Argon2 accepts only the tiny test parameters in that build, so a
//! crafted header cannot ask for the mobile memory cost.

use std::sync::OnceLock;

use secrecy::SecretString;

use crate::core::format;
use crate::core::share;
use crate::core::totp;
use crate::core::vault::{self, VaultBodyV1};

pub fn validate_sealed(data: &[u8]) {
    let _ = format::validate_sealed(data);
}

pub fn unlock_with_password(data: &[u8]) {
    let password = SecretString::from("correct horse battery staple");
    let _ = format::unlock_with_password(data, &password);
}

pub fn migrate_v1(data: &[u8]) {
    if data.len() > 256 * 1024 {
        return;
    }
    let Ok(old) = serde_json::from_slice::<VaultBodyV1>(data) else {
        return;
    };
    let _ = vault::migrate_v1(old);
}

pub fn open_share(data: &[u8]) {
    let secret = recipient_secret();
    let _ = share::open_share(&secret, data, 1_700_000_000_000);
}

pub fn decode_card(data: &[u8]) {
    let _ = share::decode_card(data);
}

pub fn decode_qr_luma(data: &[u8]) {
    if data.len() < 4 {
        return;
    }
    let width = (u16::from_le_bytes([data[0], data[1]]) as usize) % 256;
    let height = (u16::from_le_bytes([data[2], data[3]]) as usize) % 256;
    if width == 0 || height == 0 {
        return;
    }
    let _ = share::decode_qr_luma(width, height, &data[4..]);
}

pub fn password_strength(data: &[u8]) {
    crate::core::strength::assess_bytes(data);
}

pub fn match_host(data: &[u8]) {
    let data = if data.len() > 2048 {
        &data[..2048]
    } else {
        data
    };
    let text = String::from_utf8_lossy(data);
    let mut parts = text.split('\n');
    let host = parts.next().unwrap_or("");
    let other = parts.next().unwrap_or("");
    let saved = [crate::core::autofill::SavedWeb {
        id: "saved".to_string(),
        registrable: crate::core::autofill::registrable_domain(other).unwrap_or_default(),
    }];
    let _ = crate::core::autofill::registrable_domain(host);
    let _ = crate::core::autofill::match_web(host, &saved);
    let _ = crate::core::autofill::match_app(host, other, &[]);
}

pub fn import_export(data: &[u8]) {
    if data.len() > 64 * 1024 {
        return;
    }
    let _ = crate::core::import::parse_export(crate::core::import::ImportSource::Chrome, data);
    let _ = crate::core::import::parse_export(crate::core::import::ImportSource::Bitwarden, data);
    let _ = crate::core::import::parse_export(crate::core::import::ImportSource::Enpass, data);
    let _ = crate::core::import::parse_export(crate::core::import::ImportSource::OnePassword, data);
    let _ = crate::core::import::parse_export(crate::core::import::ImportSource::KeePass, data);
    let _ = crate::core::import::inspect(crate::core::import::ImportSource::Enpass, data);
    let _ = crate::core::import::inspect(crate::core::import::ImportSource::Bitwarden, data);
    let _ = crate::core::import::inspect(crate::core::import::ImportSource::KeePass, data);
}

pub fn sync_manifest(data: &[u8]) {
    let Ok(manifest) = crate::core::sync::parse_manifest(data) else {
        return;
    };
    let _ = crate::core::sync::classify_copy("vault", &manifest.clocks, &manifest);
    if let Ok(encoded) = crate::core::sync::encode_manifest(&manifest) {
        let _ = crate::core::sync::parse_manifest(&encoded);
    }
}

pub fn totp_code(data: &[u8]) {
    if data.len() < 8 {
        return;
    }
    let seconds = i64::from_le_bytes(data[..8].try_into().unwrap_or([0; 8]));
    let secret = String::from_utf8_lossy(&data[8..]);
    let _ = totp::totp_code(&secret, seconds);
}

fn recipient_secret() -> [u8; 32] {
    static SECRET: OnceLock<[u8; 32]> = OnceLock::new();
    *SECRET.get_or_init(|| {
        share::generate_sharing_key()
            .expect("sharing key")
            .secret_bytes()
    })
}
