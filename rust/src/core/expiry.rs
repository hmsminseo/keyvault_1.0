//! Optional item expiry dates.
//!
//! Dates are stored as `YYYY-MM-DD`. Day counts use a civil calendar so a
//! reminder does not depend on a timezone crate. Cards, identity items, and
//! notes may carry a date. Logins and standalone passwords do not.

use super::error::Error;

pub(crate) fn supports_expiry(category: &str) -> bool {
    matches!(category, "card" | "identity" | "note" | "api")
}

/// Empty means no date. Anything else must be a real calendar day.
pub(crate) fn normalize(raw: &str) -> Result<Option<String>, Error> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok(None);
    }
    parse_ymd(trimmed)?;
    Ok(Some(trimmed.to_string()))
}

pub(crate) fn parse_ymd(raw: &str) -> Result<(i32, u32, u32), Error> {
    let bytes = raw.as_bytes();
    if bytes.len() != 10 || bytes[4] != b'-' || bytes[7] != b'-' {
        return Err(Error::InvalidInput);
    }
    let year = parse_digits(&raw[0..4])? as i32;
    let month = parse_digits(&raw[5..7])?;
    let day = parse_digits(&raw[8..10])?;
    if !(1..=12).contains(&month) || day == 0 || day > days_in_month(year, month) {
        return Err(Error::InvalidInput);
    }
    Ok((year, month, day))
}

fn parse_digits(raw: &str) -> Result<u32, Error> {
    if raw.is_empty() || !raw.bytes().all(|b| b.is_ascii_digit()) {
        return Err(Error::InvalidInput);
    }
    raw.parse::<u32>().map_err(|_| Error::InvalidInput)
}

fn days_in_month(year: i32, month: u32) -> u32 {
    match month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 if is_leap(year) => 29,
        2 => 28,
        _ => 0,
    }
}

fn is_leap(year: i32) -> bool {
    year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

/// Days from the Unix epoch to this civil date. 1970-01-01 is day 0.
pub(crate) fn days_from_epoch(year: i32, month: u32, day: u32) -> i64 {
    let mut y = i64::from(year);
    let m = i64::from(month);
    y -= i64::from(m <= 2);
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let mp = if m > 2 { m - 3 } else { m + 9 };
    let doy = (153 * mp + 2) / 5 + i64::from(day) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

pub(crate) fn today_days(now_ms: i64) -> i64 {
    now_ms.div_euclid(86_400_000)
}

/// Negative when the date is already past. Zero means today.
pub(crate) fn days_remaining(expires_at: &str, now_ms: i64) -> Result<i32, Error> {
    let (year, month, day) = parse_ymd(expires_at)?;
    let left = days_from_epoch(year, month, day) - today_days(now_ms);
    i32::try_from(left).map_err(|_| Error::InvalidInput)
}

pub(crate) fn is_soon(expires_at: &str, now_ms: i64, lead_days: u32) -> bool {
    match days_remaining(expires_at, now_ms) {
        Ok(days) => days <= lead_days as i32,
        Err(_) => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_real_dates_and_rejects_impossible_ones() {
        assert_eq!(
            normalize("2027-01-12").unwrap().as_deref(),
            Some("2027-01-12")
        );
        assert!(normalize("").unwrap().is_none());
        assert!(normalize("2027-02-29").is_err());
        assert!(normalize("2024-02-29").is_ok());
        assert!(normalize("12/30").is_err());
        assert!(normalize("2027-13-01").is_err());
    }

    #[test]
    fn remaining_days_cross_month_and_expiry() {
        // 2026-12-20 00:00 UTC
        let now = 1_797_724_800_000;
        assert_eq!(days_remaining("2026-12-20", now).unwrap(), 0);
        assert_eq!(days_remaining("2027-01-01", now).unwrap(), 12);
        assert_eq!(days_remaining("2026-12-19", now).unwrap(), -1);
        assert!(days_remaining("2026-12-19", now).unwrap() < 0);
        assert!(is_soon("2027-01-01", now, 14));
        assert!(!is_soon("2027-02-01", now, 14));
        assert!(is_soon("2026-12-01", now, 7));
    }
}
