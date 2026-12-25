//! Parse standard `otpauth://totp/...` setup URIs.
//!
//! HOTP and malformed URIs are rejected. Secrets are returned as the
//! original Base32 text so the rest of the vault can store them unchanged.

use super::error::Error;
use super::totp;

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct OtpAuth {
    pub(crate) secret: String,
    pub(crate) issuer: String,
    pub(crate) account: String,
    pub(crate) digits: u8,
    pub(crate) period: u16,
    pub(crate) algorithm: String,
}

pub(crate) fn parse_otpauth(raw: &str) -> Result<OtpAuth, Error> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.len() > 2_048 {
        return Err(Error::InvalidInput);
    }
    let lower = trimmed.to_ascii_lowercase();
    if !lower.starts_with("otpauth://") {
        return Err(Error::InvalidInput);
    }
    let rest = &trimmed["otpauth://".len()..];
    let (kind, after_kind) = split_once(rest, '/').ok_or(Error::InvalidInput)?;
    if !kind.eq_ignore_ascii_case("totp") {
        return Err(Error::InvalidInput);
    }
    let (label_raw, query) = match after_kind.split_once('?') {
        Some((label, query)) => (label, query),
        None => (after_kind, ""),
    };
    if label_raw.is_empty() {
        return Err(Error::InvalidInput);
    }
    let label = percent_decode(label_raw)?;
    let (path_issuer, account) = match label.split_once(':') {
        Some((issuer, account)) => (issuer.trim().to_string(), account.trim().to_string()),
        None => (String::new(), label.trim().to_string()),
    };
    if account.is_empty() && path_issuer.is_empty() {
        return Err(Error::InvalidInput);
    }

    let mut secret = String::new();
    let mut issuer = path_issuer;
    let mut digits: u8 = 6;
    let mut period: u16 = 30;
    let mut algorithm = "SHA1".to_string();
    let mut saw_secret = false;

    if !query.is_empty() {
        for pair in query.split('&') {
            if pair.is_empty() {
                continue;
            }
            let (key, value) = pair.split_once('=').unwrap_or((pair, ""));
            let key = percent_decode(key)?.to_ascii_lowercase();
            let value = percent_decode(value)?;
            match key.as_str() {
                "secret" => {
                    secret = compact_secret(&value)?;
                    saw_secret = true;
                }
                "issuer" => {
                    if issuer.is_empty() {
                        issuer = value.trim().to_string();
                    }
                }
                "digits" => {
                    digits = value.parse().map_err(|_| Error::InvalidInput)?;
                    if digits != 6 && digits != 8 {
                        return Err(Error::InvalidInput);
                    }
                }
                "period" => {
                    period = value.parse().map_err(|_| Error::InvalidInput)?;
                    if period == 0 || period > 300 {
                        return Err(Error::InvalidInput);
                    }
                }
                "algorithm" => {
                    let algo = value.trim().to_ascii_uppercase();
                    if !matches!(algo.as_str(), "SHA1" | "SHA256" | "SHA512") {
                        return Err(Error::InvalidInput);
                    }
                    algorithm = algo;
                }
                "counter" => return Err(Error::InvalidInput),
                _ => {}
            }
        }
    }
    if !saw_secret || secret.is_empty() {
        return Err(Error::InvalidInput);
    }
    totp::totp_code(&secret, 0)?;
    Ok(OtpAuth {
        secret,
        issuer,
        account,
        digits,
        period,
        algorithm,
    })
}

fn compact_secret(raw: &str) -> Result<String, Error> {
    let compact: String = raw
        .chars()
        .filter(|c| !c.is_whitespace() && *c != '-')
        .collect::<String>()
        .to_ascii_uppercase();
    if compact.is_empty() || compact.len() > 256 {
        return Err(Error::InvalidInput);
    }
    if !compact
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '=')
    {
        return Err(Error::InvalidInput);
    }
    Ok(compact)
}

fn split_once(text: &str, sep: char) -> Option<(&str, &str)> {
    text.split_once(sep)
}

fn percent_decode(raw: &str) -> Result<String, Error> {
    let bytes = raw.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        match bytes[i] {
            b'%' => {
                if i + 2 >= bytes.len() {
                    return Err(Error::InvalidInput);
                }
                let hi = hex(bytes[i + 1])?;
                let lo = hex(bytes[i + 2])?;
                out.push((hi << 4) | lo);
                i += 3;
            }
            b'+' => {
                out.push(b' ');
                i += 1;
            }
            other => {
                out.push(other);
                i += 1;
            }
        }
    }
    String::from_utf8(out).map_err(|_| Error::InvalidInput)
}

fn hex(byte: u8) -> Result<u8, Error> {
    match byte {
        b'0'..=b'9' => Ok(byte - b'0'),
        b'a'..=b'f' => Ok(byte - b'a' + 10),
        b'A'..=b'F' => Ok(byte - b'A' + 10),
        _ => Err(Error::InvalidInput),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_standard_google_style_uri() {
        let parsed = parse_otpauth(
            "otpauth://totp/Example:ada@example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example",
        )
        .unwrap();
        assert_eq!(parsed.secret, "JBSWY3DPEHPK3PXP");
        assert_eq!(parsed.issuer, "Example");
        assert_eq!(parsed.account, "ada@example.com");
        assert_eq!(parsed.digits, 6);
        assert_eq!(parsed.period, 30);
        assert_eq!(parsed.algorithm, "SHA1");
    }

    #[test]
    fn percent_encoded_label_and_query_issuer() {
        let parsed = parse_otpauth(
            "otpauth://totp/ACME%20Co:ada%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME%20Co&digits=8&period=60&algorithm=SHA256",
        )
        .unwrap();
        assert_eq!(parsed.issuer, "ACME Co");
        assert_eq!(parsed.account, "ada@example.com");
        assert_eq!(parsed.digits, 8);
        assert_eq!(parsed.period, 60);
        assert_eq!(parsed.algorithm, "SHA256");
    }

    #[test]
    fn spaces_and_hyphens_in_secret_are_stripped() {
        let parsed =
            parse_otpauth("otpauth://totp/Mail?secret=JBSW%20Y3DP-EHPK3PXP&algorithm=sha1")
                .unwrap();
        assert_eq!(parsed.secret, "JBSWY3DPEHPK3PXP");
        assert_eq!(parsed.account, "Mail");
    }

    #[test]
    fn rejects_hotp_missing_secret_and_garbage() {
        assert!(parse_otpauth("otpauth://hotp/Mail?secret=JBSWY3DPEHPK3PXP&counter=1").is_err());
        assert!(parse_otpauth("otpauth://totp/Mail?issuer=Mail").is_err());
        assert!(parse_otpauth("https://example.com").is_err());
        assert!(parse_otpauth("otpauth://totp/?secret=JBSWY3DPEHPK3PXP").is_err());
        assert!(parse_otpauth("otpauth://totp/Mail?secret=!!!!").is_err());
        assert!(parse_otpauth("otpauth://totp/Mail?secret=JBSWY3DPEHPK3PXP&digits=7").is_err());
        assert!(parse_otpauth("otpauth://totp/Mail?secret=JBSWY3DPEHPK3PXP&period=0").is_err());
        assert!(
            parse_otpauth("otpauth://totp/Mail?secret=JBSWY3DPEHPK3PXP&algorithm=MD5").is_err()
        );
        assert!(parse_otpauth("otpauth://totp/Mail?secret=JBSWY3DPEHPK3PXP&counter=1").is_err());
        assert!(parse_otpauth("").is_err());
    }
}
