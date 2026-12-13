//! Password and passphrase generation. Every random byte comes from the OS CSPRNG.

use std::sync::LazyLock;

use super::crypto::random_index;
use super::error::Error;

const LOWER: &str = "abcdefghijklmnopqrstuvwxyz";
const UPPER: &str = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const DIGITS: &str = "0123456789";
const SYMBOLS: &str = "!@#$%^&*-_=+?";
const AMBIGUOUS: &str = "0Ool1I|";

static WORDS: LazyLock<Vec<&'static str>> = LazyLock::new(|| {
    include_str!("eff_large_wordlist.txt")
        .lines()
        .filter_map(|line| {
            let mut parts = line.split('\t');
            let _dice = parts.next()?;
            let word = parts.next()?;
            if word.is_empty() {
                None
            } else {
                Some(word)
            }
        })
        .collect()
});

#[derive(Clone, Debug)]
pub(crate) struct PasswordOptions {
    pub(crate) length: u16,
    pub(crate) lower: bool,
    pub(crate) upper: bool,
    pub(crate) digits: bool,
    pub(crate) symbols: bool,
    pub(crate) exclude_ambiguous: bool,
}

pub(crate) fn generate_password(options: &PasswordOptions) -> Result<String, Error> {
    if !(8..=128).contains(&options.length) {
        return Err(Error::InvalidInput);
    }
    let mut alphabet = String::new();
    let mut groups: Vec<String> = Vec::new();
    for (enabled, chars) in [
        (options.lower, LOWER),
        (options.upper, UPPER),
        (options.digits, DIGITS),
        (options.symbols, SYMBOLS),
    ] {
        if !enabled {
            continue;
        }
        let filtered: String = chars
            .chars()
            .filter(|c| !options.exclude_ambiguous || !AMBIGUOUS.contains(*c))
            .collect();
        if filtered.is_empty() {
            return Err(Error::InvalidInput);
        }
        alphabet.push_str(&filtered);
        groups.push(filtered);
    }
    if groups.is_empty() || (options.length as usize) < groups.len() {
        return Err(Error::InvalidInput);
    }
    let chars: Vec<char> = alphabet.chars().collect();
    let mut chosen: Vec<char> = Vec::with_capacity(options.length as usize);
    for group in &groups {
        let pool: Vec<char> = group.chars().collect();
        chosen.push(pool[random_index(pool.len())?]);
    }
    while chosen.len() < options.length as usize {
        chosen.push(chars[random_index(chars.len())?]);
    }
    shuffle(&mut chosen)?;
    Ok(chosen.into_iter().collect())
}

pub(crate) fn generate_passphrase(words: u16, separator: &str) -> Result<String, Error> {
    if !(4..=12).contains(&words) {
        return Err(Error::InvalidInput);
    }
    if separator.chars().count() > 8 || separator.chars().any(|c| c.is_control()) {
        return Err(Error::InvalidInput);
    }
    let list = &*WORDS;
    if list.len() < 1000 {
        return Err(Error::Damaged);
    }
    let mut picked = Vec::with_capacity(words as usize);
    for _ in 0..words {
        picked.push(list[random_index(list.len())?]);
    }
    Ok(picked.join(separator))
}

pub(crate) fn eff_len() -> usize {
    WORDS.len()
}

pub(crate) fn eff_word(index: usize) -> Option<&'static str> {
    WORDS.get(index).copied()
}

fn shuffle(chars: &mut [char]) -> Result<(), Error> {
    if chars.len() < 2 {
        return Ok(());
    }
    // Fisher-Yates with rejection sampling inside `random_index`.
    for i in (1..chars.len()).rev() {
        let j = random_index(i + 1)?;
        chars.swap(i, j);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wordlist_is_the_eff_large_list() {
        assert_eq!(WORDS.len(), 7776);
        assert!(WORDS.contains(&"abacus"));
    }

    #[test]
    fn password_respects_length_and_sets() {
        let password = generate_password(&PasswordOptions {
            length: 20,
            lower: true,
            upper: true,
            digits: true,
            symbols: false,
            exclude_ambiguous: true,
        })
        .unwrap();
        assert_eq!(password.chars().count(), 20);
        assert!(password.chars().any(|c| c.is_ascii_lowercase()));
        assert!(password.chars().any(|c| c.is_ascii_uppercase()));
        assert!(password.chars().any(|c| c.is_ascii_digit()));
        assert!(password.chars().all(|c| c.is_ascii_alphanumeric()));
        assert!(!password.chars().any(|c| AMBIGUOUS.contains(c)));
        let other = generate_password(&PasswordOptions {
            length: 20,
            lower: true,
            upper: true,
            digits: true,
            symbols: false,
            exclude_ambiguous: true,
        })
        .unwrap();
        assert_ne!(password, other);
    }

    #[test]
    fn passphrase_has_the_requested_word_count() {
        let phrase = generate_passphrase(6, "-").unwrap();
        assert_eq!(phrase.split('-').count(), 6);
        assert!(generate_passphrase(2, "-").is_err());
        assert!(generate_password(&PasswordOptions {
            length: 4,
            lower: true,
            upper: false,
            digits: false,
            symbols: false,
            exclude_ambiguous: false,
        })
        .is_err());
    }
}
