//! Hardware-key slot KEK.
//!
//! The slot key is HKDF-SHA256 over Argon2id(master password, slot salt)
//! concatenated with the authenticator hmac-secret output. Losing a key
//! never removes the recovery slot.

use hkdf::Hkdf;
use secrecy::SecretString;
use sha2::Sha256;
use zeroize::Zeroizing;

use super::crypto::{self, KdfParams, KEY_LEN, SALT_LEN};
use super::error::Error;
use super::format::HARDWARE_SALT_LEN;

const INFO: &[u8] = b"keyvault-hardware-v2";

pub(crate) fn hardware_kek(
    password: &SecretString,
    vault_kdf: &KdfParams,
    slot_salt: &[u8; HARDWARE_SALT_LEN],
    hmac_secret: &[u8],
) -> Result<Zeroizing<[u8; KEY_LEN]>, Error> {
    if hmac_secret.len() != KEY_LEN {
        return Err(Error::InvalidInput);
    }
    let mut argon_salt = [0u8; SALT_LEN];
    argon_salt.copy_from_slice(&slot_salt[..SALT_LEN]);
    let params = KdfParams {
        m_kib: vault_kdf.m_kib,
        t: vault_kdf.t,
        p: vault_kdf.p,
        salt: argon_salt,
    };
    let argon = crypto::derive_kek(password, &params)?;
    let mut ikm = Zeroizing::new(Vec::with_capacity(KEY_LEN * 2));
    ikm.extend_from_slice(argon.as_slice());
    ikm.extend_from_slice(hmac_secret);
    let hk = Hkdf::<Sha256>::new(Some(slot_salt), &ikm);
    let mut out = Zeroizing::new([0u8; KEY_LEN]);
    hk.expand(INFO, out.as_mut())
        .map_err(|_| Error::InvalidInput)?;
    Ok(out)
}
