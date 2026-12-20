//! Error tokens are stable on purpose. Dart maps them to localized text.
//! They never include passwords, keys, or vault contents.

#[derive(Debug, thiserror::Error, PartialEq, Eq)]
pub enum Error {
    #[error("wrong_password")]
    WrongPassword,
    /// Seconds remaining before another attempt is accepted.
    #[error("locked_out:{0}")]
    LockedOut(u64),
    #[error("damaged")]
    Damaged,
    #[error("tampered")]
    Tampered,
    #[error("unsupported_version")]
    UnsupportedVersion,
    #[error("not_found")]
    NotFound,
    #[error("session_expired")]
    SessionExpired,
    #[error("weak_password")]
    WeakPassword,
    #[error("repeated_password")]
    RepeatedPassword,
    #[error("invalid_input")]
    InvalidInput,
    /// Non-sensitive import stage. The token is `invalid_input:{stage}`.
    /// `stage` is a static ASCII code and never includes file names or secrets.
    #[error("invalid_input:{0}")]
    InvalidInputStage(&'static str),
    #[error("vault_id_mismatch")]
    VaultIdMismatch,
    #[error("io")]
    Io,
    #[error("too_large")]
    TooLarge,
    #[error("already_imported")]
    AlreadyImported,
    /// The share's authenticated expiry is past, even with clock skew.
    #[error("share_expired")]
    ShareExpired,
    /// The share's authenticated creation time is too far ahead of this clock.
    #[error("share_not_yet_valid")]
    ShareNotYetValid,
    /// Account-restricted Bitwarden JSON cannot be opened with a password.
    #[error("bitwarden_account_encrypted")]
    BitwardenAccountEncrypted,
    /// The selected export is encrypted and needs a master password.
    #[error("needs_password")]
    NeedsPassword,
}

impl Error {
    pub(crate) fn token(self) -> String {
        self.to_string()
    }
}
