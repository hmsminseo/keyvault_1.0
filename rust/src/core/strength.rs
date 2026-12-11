//! A small heuristic for the master-password meter.
//! It is not a guess of real-world crack time.

pub(crate) fn password_strength(password: &str) -> u8 {
    let chars: Vec<char> = password.chars().collect();
    if chars.len() < 8 {
        return 0;
    }
    if chars.iter().all(|c| *c == chars[0]) {
        return 0;
    }
    let classes = [
        chars.iter().any(|c| c.is_lowercase()),
        chars.iter().any(|c| c.is_uppercase()),
        chars.iter().any(|c| c.is_ascii_digit()),
        chars.iter().any(|c| !c.is_alphanumeric()),
    ]
    .into_iter()
    .filter(|present| *present)
    .count();
    if chars.len() >= 20 && classes >= 3 {
        4
    } else if chars.len() >= 16 && classes >= 2 {
        3
    } else if chars.len() >= 12 && classes >= 2 {
        2
    } else {
        1
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn strength_bands() {
        assert_eq!(password_strength("short"), 0);
        assert_eq!(password_strength("aaaaaaaa"), 0);
        assert_eq!(password_strength("abcdefgh"), 1);
        assert_eq!(password_strength("Abcdefghijkl"), 2);
        assert_eq!(password_strength("Abcdefghijklmnop"), 3);
        assert_eq!(password_strength("Abcdefghij1234567890!"), 4);
    }
}
