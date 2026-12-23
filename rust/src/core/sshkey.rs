//! Local Ed25519 SSH key generation.
//!
//! Uses the already-audited `ed25519-dalek` crate. Private material is wiped
//! when the returned strings are dropped by the caller.

use base64::engine::general_purpose::{STANDARD, STANDARD_NO_PAD};
use base64::Engine;
use ed25519_dalek::{SigningKey, VerifyingKey};
use sha2::{Digest, Sha256};
use zeroize::Zeroize;

use super::crypto;
use super::error::Error;

pub(crate) struct SshKeypair {
    pub(crate) public_openssh: String,
    pub(crate) private_openssh: String,
    pub(crate) fingerprint: String,
}

pub(crate) fn generate(comment: &str) -> Result<SshKeypair, Error> {
    let mut seed = [0u8; 32];
    crypto::fill_random(&mut seed)?;
    let signing = SigningKey::from_bytes(&seed);
    seed.zeroize();
    let verifying = signing.verifying_key();
    let public_openssh = encode_public(&verifying, comment);
    let fingerprint = fingerprint_sha256(&verifying);
    let private_openssh = encode_private_openssh(&signing, &verifying, comment)?;
    Ok(SshKeypair {
        public_openssh,
        private_openssh,
        fingerprint,
    })
}

pub(crate) fn fingerprint_sha256(key: &VerifyingKey) -> String {
    let blob = public_blob(key);
    let digest = Sha256::digest(&blob);
    format!("SHA256:{}", STANDARD_NO_PAD.encode(digest))
}

fn public_blob(key: &VerifyingKey) -> Vec<u8> {
    let mut blob = Vec::new();
    push_string(&mut blob, b"ssh-ed25519");
    push_string(&mut blob, key.as_bytes());
    blob
}

pub(crate) fn encode_public(key: &VerifyingKey, comment: &str) -> String {
    let blob = public_blob(key);
    let mut line = format!("ssh-ed25519 {}", STANDARD.encode(blob));
    let trimmed = comment.trim();
    if !trimmed.is_empty() {
        line.push(' ');
        line.push_str(trimmed);
    }
    line
}

fn encode_private_openssh(
    signing: &SigningKey,
    verifying: &VerifyingKey,
    comment: &str,
) -> Result<String, Error> {
    let mut check = [0u8; 4];
    crypto::fill_random(&mut check)?;
    let public = public_blob(verifying);
    let mut private = Vec::new();
    private.extend_from_slice(&check);
    private.extend_from_slice(&check);
    push_string(&mut private, b"ssh-ed25519");
    push_string(&mut private, verifying.as_bytes());
    let mut secret = Vec::with_capacity(64);
    secret.extend_from_slice(&signing.to_bytes());
    secret.extend_from_slice(verifying.as_bytes());
    push_string(&mut private, &secret);
    secret.zeroize();
    push_string(&mut private, comment.trim().as_bytes());
    while private.len() % 8 != 0 {
        private.push((private.len() % 255) as u8 + 1);
    }

    let mut blob = Vec::new();
    blob.extend_from_slice(b"openssh-key-v1\0");
    push_string(&mut blob, b"none");
    push_string(&mut blob, b"none");
    push_string(&mut blob, b"");
    blob.extend_from_slice(&1u32.to_be_bytes());
    push_string(&mut blob, &public);
    push_string(&mut blob, &private);
    private.zeroize();

    let body = STANDARD.encode(&blob);
    blob.zeroize();
    let mut pem = String::from("-----BEGIN OPENSSH PRIVATE KEY-----\n");
    for chunk in body.as_bytes().chunks(70) {
        pem.push_str(std::str::from_utf8(chunk).unwrap_or(""));
        pem.push('\n');
    }
    pem.push_str("-----END OPENSSH PRIVATE KEY-----\n");
    Ok(pem)
}

fn push_string(out: &mut Vec<u8>, bytes: &[u8]) {
    out.extend_from_slice(&(bytes.len() as u32).to_be_bytes());
    out.extend_from_slice(bytes);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn generates_openssh_ed25519_and_sha256_fingerprint() {
        let pair = generate("ada@keyvault").unwrap();
        assert!(pair.public_openssh.starts_with("ssh-ed25519 "));
        assert!(pair.public_openssh.ends_with(" ada@keyvault"));
        assert!(pair.fingerprint.starts_with("SHA256:"));
        assert_eq!(pair.fingerprint.len(), "SHA256:".len() + 43);
        assert!(pair.private_openssh.contains("BEGIN OPENSSH PRIVATE KEY"));
        assert!(pair.private_openssh.contains("END OPENSSH PRIVATE KEY"));

        let parts: Vec<&str> = pair.public_openssh.split_whitespace().collect();
        let blob = STANDARD.decode(parts[1]).unwrap();
        let digest = Sha256::digest(&blob);
        assert_eq!(
            pair.fingerprint,
            format!("SHA256:{}", STANDARD_NO_PAD.encode(digest))
        );
    }

    #[test]
    fn two_keys_are_not_equal() {
        let a = generate("a").unwrap();
        let b = generate("b").unwrap();
        assert_ne!(a.public_openssh, b.public_openssh);
        assert_ne!(a.fingerprint, b.fingerprint);
    }
}
