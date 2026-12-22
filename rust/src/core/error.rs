//! Error tokens are stable on purpose. Dart maps them to localized text.
//! They never include passwords, keys, or vault contents.

#[derive(Debug, thiserror::Error, PartialEq, Eq)]
pub enum Error {
    #[error("wrong_password")]
    WrongPassword,
    #[error("hardware_required")]
    HardwareRequired,
    #[error("hardware_unsupported")]
    HardwareUnsupported,
    #[error("hardware_pin_required")]
    HardwarePinRequired,
    #[error("hardware_pin_invalid")]
    HardwarePinInvalid,
    #[error("hardware_cancelled")]
    HardwareCancelled,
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
    /// Non-sensitive import diagnostic. The string is built only from a
    /// static site name and integer geometry. It never includes user data.
    #[error("invalid_input:{0}")]
    InvalidInputDetail(String),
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
    /// Conditional write lost the race. Pull, merge, and retry.
    #[error("sync_conflict")]
    SyncConflict,
    /// iCloud Drive is only available on Apple devices.
    #[error("apple_only")]
    AppleOnly,
    /// HTTP was used without the explicit opt-in.
    #[error("insecure_http")]
    InsecureHttp,
}

impl Error {
    pub(crate) fn token(self) -> String {
        self.to_string()
    }

    /// Page-walk geometry only: site, requested page, file pages, header
    /// page count, page size, and reserved bytes.
    pub(crate) fn sqlite_page_oob(
        site: &'static str,
        requested: u32,
        total_pages: u32,
        header_pages: u32,
        page_size: u32,
        reserved: u32,
    ) -> Self {
        let site = match site {
            "root" | "int_r" | "int_c" | "ovf_first" | "ovf_next" => site,
            _ => "root",
        };
        Self::InvalidInputDetail(format!(
            "enpass_sqlite_page_oob:{site}:r={requested}:t={total_pages}:h={header_pages}:p={page_size}:v={reserved}"
        ))
    }
}
