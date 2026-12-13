//! Have I Been Pwned range query.
//!
//! Only the first five hex characters of the SHA-1 are sent. The rest of
//! the hash stays on this device and is compared with the reply. The
//! request is HTTPS to api.pwnedpasswords.com and sets Add-Padding so the
//! reply size does not reveal whether the prefix matched a real password.

use std::time::Duration;

use sha1::{Digest, Sha1};

use super::error::Error;

const RANGE_URL: &str = "https://api.pwnedpasswords.com/range/";

pub(crate) fn sha1_parts(password: &str) -> (String, String) {
    let digest = Sha1::digest(password.as_bytes());
    let hex: String = digest.iter().map(|byte| format!("{byte:02X}")).collect();
    (hex[..5].to_string(), hex[5..].to_string())
}

/// Count for `suffix` in a range response. Padding rows use a count of 0.
pub(crate) fn suffix_count(body: &str, suffix: &str) -> u32 {
    for line in body.lines() {
        let mut parts = line.split(':');
        let row = parts.next().unwrap_or("").trim();
        let count = parts.next().unwrap_or("0").trim();
        if row.eq_ignore_ascii_case(suffix) {
            return count.parse().unwrap_or(0);
        }
    }
    0
}

pub(crate) fn breach_count(password: &str) -> Result<u32, Error> {
    let (prefix, suffix) = sha1_parts(password);
    if prefix.len() != 5 || !prefix.chars().all(|c| c.is_ascii_hexdigit()) {
        return Err(Error::InvalidInput);
    }
    let url = format!("{RANGE_URL}{prefix}");
    // No redirects: a redirect could leave HTTPS. The only host is the
    // range API, and only the five-character prefix is in the path.
    let agent = ureq::AgentBuilder::new()
        .timeout(Duration::from_secs(10))
        .redirects(0)
        .build();
    let response = agent
        .get(&url)
        .set("Add-Padding", "true")
        .set("User-Agent", "keyvault")
        .call()
        .map_err(|_| Error::Io)?;
    if response.status() != 200 {
        return Err(Error::Io);
    }
    let body = response.into_string().map_err(|_| Error::Io)?;
    Ok(suffix_count(&body, &suffix))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn suffix_count_ignores_padding_rows() {
        let body = "\
ABCDEF0123456789ABCDEF0123456789ABC:12
00112233445566778899AABBCCDDEEFF001:0
";
        assert_eq!(
            suffix_count(body, "ABCDEF0123456789ABCDEF0123456789ABC"),
            12
        );
        assert_eq!(suffix_count(body, "00112233445566778899AABBCCDDEEFF001"), 0);
        assert_eq!(suffix_count(body, "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF"), 0);
    }

    #[test]
    fn sha1_prefix_is_five_hex_chars() {
        let (prefix, suffix) = sha1_parts("password");
        assert_eq!(prefix.len(), 5);
        assert_eq!(suffix.len(), 35);
        assert!(prefix.chars().all(|c| c.is_ascii_hexdigit()));
        // SHA-1("password") starts with 5BAA6.
        assert_eq!(prefix, "5BAA6");
    }
}
