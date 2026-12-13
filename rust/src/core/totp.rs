//! TOTP codes. SHA-1, 6 digits, and a 30 second period, unless an
//! `otpauth://` URI asks for something else that the library accepts.

use totp_rs::{Algorithm, Secret, Totp};

use super::error::Error;

pub(crate) struct TotpCode {
    pub(crate) code: String,
    pub(crate) period: u16,
    pub(crate) seconds_remaining: u16,
}

pub(crate) fn totp_code(secret: &str, unix_seconds: i64) -> Result<TotpCode, Error> {
    if unix_seconds < 0 {
        return Err(Error::InvalidInput);
    }
    let trimmed = secret.trim();
    if trimmed.is_empty() {
        return Err(Error::InvalidInput);
    }
    let totp = if trimmed.starts_with("otpauth://") {
        Totp::from_url(trimmed).map_err(|_| Error::InvalidInput)?
    } else {
        let compact: String = trimmed
            .chars()
            .filter(|c| !c.is_whitespace() && *c != '-')
            .collect();
        let decoded = Secret::try_from_base32(compact).map_err(|_| Error::InvalidInput)?;
        totp_rs::Builder::new()
            .with_algorithm(Algorithm::SHA1)
            .with_digits(6)
            .with_step_duration(30)
            .with_secret(decoded)
            .build_noncompliant()
    };
    let time = unix_seconds as u64;
    let period = u16::try_from(totp.step()).unwrap_or(30);
    let remaining = period - u16::try_from(time % u64::from(period)).unwrap_or(0);
    Ok(TotpCode {
        code: totp.generate(time).to_string(),
        period,
        seconds_remaining: if remaining == 0 { period } else { remaining },
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// RFC 6238 SHA-1 vectors. The RFC prints 8 digits. Six digits are the
    /// same dynamic-truncation value modulo 1_000_000.
    #[test]
    fn rfc6238_sha1_six_digits() {
        let secret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
        let cases = [
            (59_i64, "287082"),
            (1_111_111_109, "081804"),
            (1_111_111_111, "050471"),
            (1_234_567_890, "005924"),
            (2_000_000_000, "279037"),
        ];
        for (time, expected) in cases {
            let code = totp_code(secret, time).unwrap();
            assert_eq!(code.code, expected);
            assert_eq!(code.period, 30);
        }
        assert_eq!(totp_code(secret, 59).unwrap().seconds_remaining, 1);
    }

    #[test]
    fn spaces_in_the_secret_are_ignored() {
        let code = totp_code("GEZD GNBV GY3T QOJQ GEZD GNBV GY3T QOJQ", 59).unwrap();
        assert_eq!(code.code, "287082");
    }
}
