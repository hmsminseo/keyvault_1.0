#![forbid(unsafe_code)]

pub(crate) mod attachments;
pub(crate) mod autofill;
pub(crate) mod backup;
pub(crate) mod cloud;
pub(crate) mod crypto;
pub(crate) mod csv;
pub(crate) mod ctap;
pub(crate) mod ctap_flow;
pub(crate) mod duplicates;
pub(crate) mod emergency;
pub(crate) mod error;
pub(crate) mod expiry;
pub(crate) mod folder;
pub(crate) mod format;
pub(crate) mod generator;
pub(crate) mod hardware;
pub(crate) mod hibp;
pub(crate) mod history;
pub(crate) mod icon;
pub(crate) mod icons;
pub(crate) mod import;
pub(crate) mod otpauth;
pub(crate) mod passkey;
pub(crate) mod recovery;
pub(crate) mod registry;
pub(crate) mod session;
pub(crate) mod share;
pub(crate) mod smart;
pub(crate) mod sshkey;
pub(crate) mod store;
pub(crate) mod strength;
pub(crate) mod sync;
pub(crate) mod totp;
pub(crate) mod vault;
pub(crate) mod wifi;

#[cfg(test)]
pub(crate) mod testutil;
