//! Wi-Fi QR payloads (`WIFI:T:...;S:...;P:...;H:...;;`).
//!
//! Special characters `\`, `;`, `,`, `:`, and `"` are escaped with a
//! leading backslash, matching the de-facto camera-app format.

use super::error::Error;

pub(crate) const SECURITY_TYPES: [&str; 4] = ["WPA2/WPA3", "WPA", "WEP", "Open"];

pub(crate) fn normalize_security(raw: &str) -> Result<&'static str, Error> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok("WPA2/WPA3");
    }
    for allowed in SECURITY_TYPES {
        if trimmed.eq_ignore_ascii_case(allowed) {
            return Ok(allowed);
        }
    }
    match trimmed.to_ascii_uppercase().as_str() {
        "WPA2" | "WPA3" | "WPA2WPA3" | "WPA2/WPA3" => Ok("WPA2/WPA3"),
        "WPA" => Ok("WPA"),
        "WEP" => Ok("WEP"),
        "NOPASS" | "NONE" | "OPEN" => Ok("Open"),
        _ => Err(Error::InvalidInput),
    }
}

pub(crate) fn qr_type(security: &str) -> &'static str {
    match security {
        "WEP" => "WEP",
        "Open" => "nopass",
        _ => "WPA",
    }
}

pub(crate) fn escape_wifi_value(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    for ch in raw.chars() {
        if matches!(ch, '\\' | ';' | ',' | ':' | '"') {
            out.push('\\');
        }
        out.push(ch);
    }
    out
}

pub(crate) fn wifi_qr_payload(
    ssid: &str,
    password: &str,
    security: &str,
    hidden: bool,
) -> Result<String, Error> {
    let ssid = ssid.trim();
    if ssid.is_empty() || ssid.len() > 32 {
        return Err(Error::InvalidInput);
    }
    let security = normalize_security(security)?;
    if security != "Open" && password.is_empty() {
        return Err(Error::InvalidInput);
    }
    let mut payload = String::from("WIFI:");
    payload.push_str("T:");
    payload.push_str(qr_type(security));
    payload.push_str(";S:");
    payload.push_str(&escape_wifi_value(ssid));
    payload.push_str(";P:");
    if security != "Open" {
        payload.push_str(&escape_wifi_value(password));
    }
    payload.push_str(";H:");
    payload.push_str(if hidden { "true" } else { "false" });
    payload.push_str(";;");
    Ok(payload)
}

pub(crate) fn hidden_flag(raw: &str) -> bool {
    matches!(
        raw.trim().to_ascii_lowercase().as_str(),
        "1" | "true" | "yes" | "hidden"
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builds_standard_wpa_payload() {
        let payload = wifi_qr_payload("HomeNet", "s3cret", "WPA2/WPA3", false).unwrap();
        assert_eq!(payload, "WIFI:T:WPA;S:HomeNet;P:s3cret;H:false;;");
    }

    #[test]
    fn escapes_reserved_characters() {
        let payload = wifi_qr_payload("Cafe;Net:5\"", "p\\ass,word\"", "WPA", true).unwrap();
        assert_eq!(
            payload,
            r#"WIFI:T:WPA;S:Cafe\;Net\:5\";P:p\\ass\,word\";H:true;;"#
        );
    }

    #[test]
    fn open_network_omits_password_and_uses_nopass() {
        let payload = wifi_qr_payload("Guest", "", "Open", false).unwrap();
        assert_eq!(payload, "WIFI:T:nopass;S:Guest;P:;H:false;;");
    }

    #[test]
    fn rejects_empty_ssid_and_missing_password() {
        assert!(wifi_qr_payload("", "x", "WPA", false).is_err());
        assert!(wifi_qr_payload("Home", "", "WPA2/WPA3", false).is_err());
        assert!(wifi_qr_payload("Home", "x", "WEP-OLD", false).is_err());
    }
}
