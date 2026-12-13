//! Password score used by the master-password rule, the item form, and the
//! generator. The score is 0–4. Feedback keys match the strings the UI
//! already shows: `repeated_password` and `weak_password`.

use std::collections::HashSet;
use std::sync::OnceLock;

use super::error::Error;

const MAX_CHARS: usize = 1024;

/// `score` is 0–4. `feedback` is empty when nothing is wrong enough to
/// explain, otherwise one of the UI tokens.
pub(crate) struct Assessment {
    pub(crate) score: u8,
    pub(crate) feedback: &'static str,
}

pub(crate) fn password_strength(password: &str) -> u8 {
    assess(password, &[]).score
}

pub(crate) fn password_strength_with_hints(password: &str, hints: &[&str]) -> u8 {
    assess(password, hints).score
}

/// A master password must be at least 12 characters, not a repeated
/// pattern, and at least score 3.
pub(crate) fn accept_master_password(password: &str) -> Result<u8, Error> {
    accept_master_password_with_hints(password, &[])
}

pub(crate) fn accept_master_password_with_hints(
    password: &str,
    hints: &[&str],
) -> Result<u8, Error> {
    let report = assess(password, hints);
    if password.chars().count() < super::crypto::MIN_MASTER_CHARS {
        return Err(Error::WeakPassword);
    }
    if report.feedback == "repeated_password" {
        return Err(Error::RepeatedPassword);
    }
    if report.score < 3 {
        return Err(Error::WeakPassword);
    }
    Ok(report.score)
}

/// Fuzz entry. Splits on characters, not bytes, so a truncated UTF-8
/// sequence cannot panic.
#[cfg(any(test, feature = "fuzzing"))]
pub(crate) fn assess_bytes(data: &[u8]) {
    let data = if data.len() > 4096 {
        &data[..4096]
    } else {
        data
    };
    let text = String::from_utf8_lossy(data);
    let count = text.chars().count();
    let password: String = text.chars().take(count / 2).collect();
    let hint: String = text.chars().skip(count / 2).collect();
    let _ = assess(&password, &[&hint]);
}

pub(crate) fn assess(password: &str, hints: &[&str]) -> Assessment {
    let chars: Vec<char> = password.chars().take(MAX_CHARS).collect();
    if chars.is_empty() {
        return Assessment {
            score: 0,
            feedback: "",
        };
    }
    let truncated = password.chars().nth(MAX_CHARS).is_some();
    if !truncated && repeated_pattern(&chars) {
        return Assessment {
            score: 0,
            feedback: "repeated_password",
        };
    }

    let lower = lower_bounded(password);
    if is_common(&lower) {
        return Assessment {
            score: 0,
            feedback: "weak_password",
        };
    }

    let classes = class_count(&chars);
    let words = word_count(&chars);
    let mut score = length_band(chars.len());
    if words >= 4 && chars.len() >= 20 {
        score = score.max(3);
    }
    if words >= 5 && chars.len() >= 25 {
        score = score.max(4);
    }
    if classes >= 3 && chars.len() >= 12 {
        score = score.max(3);
    }
    if classes >= 4 && chars.len() >= 18 {
        score = score.max(4);
    }

    if has_straight_run(&chars, 4) || has_keyboard_run(&lower) {
        score = score.saturating_sub(1);
    }
    if (has_year(&lower) || has_digit_date(&lower)) && chars.len() < 20 {
        score = score.saturating_sub(1);
    }
    if classes <= 1 && words < 3 {
        score = score.min(1);
    }
    if hint_hit(&lower, hints) {
        score = score.min(2);
    }

    let score = score.min(4);
    Assessment {
        score,
        feedback: if score < 3 { "weak_password" } else { "" },
    }
}

fn lower_bounded(password: &str) -> String {
    password
        .chars()
        .take(MAX_CHARS)
        .flat_map(char::to_lowercase)
        .collect()
}

fn length_band(len: usize) -> u8 {
    match len {
        0..=7 => 0,
        8..=11 => 1,
        12..=15 => 2,
        16..=19 => 3,
        _ => 4,
    }
}

fn class_count(chars: &[char]) -> u8 {
    let mut lower = false;
    let mut upper = false;
    let mut digit = false;
    let mut symbol = false;
    for char in chars {
        if char.is_lowercase() {
            lower = true;
        } else if char.is_uppercase() {
            upper = true;
        } else if char.is_ascii_digit() {
            digit = true;
        } else if !char.is_whitespace() {
            symbol = true;
        }
    }
    u8::from(lower) + u8::from(upper) + u8::from(digit) + u8::from(symbol)
}

fn word_count(chars: &[char]) -> usize {
    chars
        .split(|char| char.is_whitespace() || *char == '-' || *char == '_')
        .filter(|word| word.len() >= 2)
        .count()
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

fn has_straight_run(chars: &[char], min: usize) -> bool {
    let mut run = 1usize;
    let values: Vec<char> = chars.iter().map(|c| c.to_ascii_lowercase()).collect();
    for pair in values.windows(2) {
        let (left, right) = (pair[0], pair[1]);
        let step = (right as i16) - (left as i16);
        let letters = left.is_ascii_lowercase() && right.is_ascii_lowercase();
        let digits = left.is_ascii_digit() && right.is_ascii_digit();
        if (letters || digits) && (step == 1 || step == -1) {
            run += 1;
            if run >= min {
                return true;
            }
        } else {
            run = 1;
        }
    }
    false
}

fn has_keyboard_run(lower: &str) -> bool {
    let rows = keyboard_rows();
    let chars: Vec<char> = lower.chars().collect();
    if chars.len() < 4 {
        return false;
    }
    for start in 0..chars.len() {
        let end = (start + 8).min(chars.len());
        if end - start < 4 {
            break;
        }
        for stop in (start + 4)..=end {
            if !chars[start..stop].iter().all(|c| c.is_ascii_alphanumeric()) {
                break;
            }
            let window: String = chars[start..stop].iter().collect();
            if rows.iter().any(|row| row.contains(&window)) {
                return true;
            }
        }
    }
    false
}

fn keyboard_rows() -> &'static [String] {
    static ROWS: OnceLock<Vec<String>> = OnceLock::new();
    ROWS.get_or_init(|| {
        const SRC: &[&str] = &[
            "qwertyuiop",
            "asdfghjkl",
            "zxcvbnm",
            "1234567890",
            "1qaz2wsx",
            "qazwsxedc",
        ];
        let mut rows = Vec::with_capacity(SRC.len() * 2);
        for row in SRC {
            rows.push((*row).to_string());
            rows.push(row.chars().rev().collect());
        }
        rows
    })
}

fn has_year(lower: &str) -> bool {
    let bytes = lower.as_bytes();
    if bytes.len() < 4 {
        return false;
    }
    for index in 0..=bytes.len() - 4 {
        let year = &bytes[index..index + 4];
        let century = (year[0] == b'1' && year[1] == b'9') || (year[0] == b'2' && year[1] == b'0');
        if century && year[2].is_ascii_digit() && year[3].is_ascii_digit() {
            return true;
        }
    }
    false
}

fn has_digit_date(lower: &str) -> bool {
    let bytes = lower.as_bytes();
    if bytes.len() < 8 {
        return false;
    }
    bytes
        .windows(8)
        .any(|window| window.iter().all(u8::is_ascii_digit))
}

fn hint_hit(lower: &str, hints: &[&str]) -> bool {
    let flat = alnum(lower);
    if flat.len() < 4 {
        return false;
    }
    hints.iter().any(|hint| {
        let needle = alnum(&lower_bounded(hint));
        needle.chars().count() >= 4 && flat.contains(&needle)
    })
}

fn alnum(value: &str) -> String {
    value
        .chars()
        .filter(|c| c.is_ascii_alphanumeric())
        .collect()
}

fn is_common(lower: &str) -> bool {
    let list = common_passwords();
    if list.contains(lower) {
        return true;
    }
    let letters: String = lower.chars().filter(|c| c.is_ascii_alphabetic()).collect();
    if letters.len() < 4 || letters.len() + 8 < lower.len() {
        return false;
    }
    if !list.contains(letters.as_str()) {
        return false;
    }
    lower
        .chars()
        .filter(|c| !c.is_ascii_alphabetic())
        .all(|c| c.is_ascii_digit() || !c.is_alphanumeric())
}

fn common_passwords() -> &'static HashSet<&'static str> {
    static LIST: OnceLock<HashSet<&'static str>> = OnceLock::new();
    LIST.get_or_init(|| {
        include_str!("common_passwords.txt")
            .lines()
            .map(str::trim)
            .filter(|line| !line.is_empty() && !line.starts_with('#'))
            .collect()
    })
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
    fn known_weak_passwords_score_below_three() {
        for password in [
            "password",
            "password123",
            "123456",
            "123456789012",
            "qwerty",
            "qwertyuiop",
            "qwertyqwerty",
            "abcdef",
            "abcdabcdabcd",
            "asdfasdf",
            "letmein",
            "welcome1",
            "Summer2020",
            "password1990",
        ] {
            let report = assess(password, &[]);
            assert!(report.score < 3, "{password} scored {}", report.score);
        }
    }

    #[test]
    fn passphrases_and_mixed_passwords_are_accepted() {
        for password in [
            "correct horse battery staple",
            "Screenshot-demo-password-1",
            "a-brand-new-master-password",
            "another-master-password",
            "k3$mQp9#vLx2",
            "river-stone-cedar-maple",
        ] {
            assert!(
                accept_master_password(password).is_ok(),
                "{password} was rejected"
            );
        }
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
        assert_eq!(
            accept_master_password("123456789012").unwrap_err(),
            Error::WeakPassword
        );
        assert_eq!(
            accept_master_password("qwertyqwerty").unwrap_err(),
            Error::WeakPassword
        );
        assert!(accept_master_password("correct horse battery staple").is_ok());
        assert!(accept_master_password("Screenshot-demo-password-1").is_ok());
    }

    #[test]
    fn feedback_keys_match_the_ui() {
        assert_eq!(assess("aaaaaaaaaaaa", &[]).feedback, "repeated_password");
        assert_eq!(assess("password", &[]).feedback, "weak_password");
        assert_eq!(assess("qwertyuiop12", &[]).feedback, "weak_password");
        assert_eq!(assess("correct horse battery staple", &[]).feedback, "");
    }

    #[test]
    fn a_title_or_username_inside_the_password_caps_the_score() {
        let report = assess("Ada-Lovelace-Vault-Key-99", &["Ada Lovelace"]);
        assert!(report.score <= 2, "scored {}", report.score);
        assert_eq!(report.feedback, "weak_password");
        assert!(assess("k3$mQp9#vLx2-extra", &["Ada Lovelace"]).score >= 3);
    }

    #[test]
    fn fuzz_crash_lossy_utf8_split_does_not_panic() {
        // libFuzzer input 98 0a 0a. Lossy UTF-8 turns the first byte into
        // U+FFFD, and splitting that string on a byte index panics.
        assess_bytes(&[0x98, 0x0a, 0x0a]);
        assess_bytes(&[0xff, 0xfe, 0xfd, 0x80]);
    }

    #[test]
    fn the_common_list_is_loaded() {
        assert!(common_passwords().contains("password"));
        assert!(common_passwords().contains("qwerty"));
        assert!(common_passwords().len() > 900);
    }
}
