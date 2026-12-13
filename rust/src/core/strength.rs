//! Master-password score. zxcvbn-tsrs estimates how guessable a password is.
//! The meter shows that score. Setup and password changes require score 3.

use super::error::Error;

pub(crate) fn password_strength(password: &str) -> u8 {
    if password.is_empty() {
        return 0;
    }
    u8::from(zxcvbn_tsrs::zxcvbn(password, &[]).score())
}

/// A master password must be at least 12 characters, not a repeated
/// pattern, and at least zxcvbn score 3.
pub(crate) fn accept_master_password(password: &str) -> Result<u8, Error> {
    let chars: Vec<char> = password.chars().collect();
    if chars.len() < super::crypto::MIN_MASTER_CHARS {
        return Err(Error::WeakPassword);
    }
    if repeated_pattern(&chars) {
        return Err(Error::RepeatedPassword);
    }
    let score = password_strength(password);
    if score < 3 {
        return Err(Error::WeakPassword);
    }
    Ok(score)
}

/// True when the password is one character, or a short block copied until
/// the string is full (`aaaa`, `abcabcabcabc`).
fn repeated_pattern(chars: &[char]) -> bool {
    if chars.is_empty() {
        return false;
    }
    if chars.iter().all(|c| *c == chars[0]) {
        return true;
    }
    for size in 1..=4 {
        if chars.len() < size * 2 || !chars.len().is_multiple_of(size) {
            continue;
        }
        let block = &chars[..size];
        if chars.chunks(size).all(|chunk| chunk == block) {
            return true;
        }
    }
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn strength_bands() {
        assert_eq!(password_strength("short"), 0);
        assert_eq!(password_strength("aaaaaaaa"), 0);
        assert!(password_strength("correct horse battery staple") >= 3);
    }

    #[test]
    fn master_password_rejects_short_repeated_and_guessable() {
        assert_eq!(
            accept_master_password("short-pass").unwrap_err(),
            Error::WeakPassword
        );
        assert_eq!(
            accept_master_password("aaaaaaaaaaaa").unwrap_err(),
            Error::RepeatedPassword
        );
        assert_eq!(
            accept_master_password("abcabcabcabc").unwrap_err(),
            Error::RepeatedPassword
        );
        assert!(accept_master_password("correct horse battery staple").is_ok());
        assert!(accept_master_password("Screenshot-demo-password-1").is_ok());
    }
}
