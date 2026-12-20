//! Opt-in website icons.
//!
//! Nothing is requested until the caller passes `allow_network = true`.
//! The fetcher sends only a bare host name, over HTTPS, with a short
//! timeout and a 64 KiB cap. Cached files are named by the SHA-256 of
//! that host so the directory listing does not reveal which sites are
//! saved in the vault.

use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::time::Duration;

use sha2::{Digest, Sha256};

use super::error::Error;
use super::store::write_private_atomic;

const MAX_BYTES: usize = 64 * 1024;
const TIMEOUT: Duration = Duration::from_secs(5);
const CACHE_DIR: &str = "icons";

/// Bare host for an icon lookup, or `None` when the value is not a public name.
pub(crate) fn bare_host(input: &str) -> Option<String> {
    let trimmed = input.trim();
    if trimmed.is_empty() {
        return None;
    }
    let without_scheme = strip_scheme(trimmed);
    let without_creds = strip_credentials(without_scheme);
    let authority = without_creds
        .split(['/', '?', '#'])
        .next()
        .unwrap_or("")
        .trim();
    if authority.is_empty() {
        return None;
    }
    if authority.starts_with('[') {
        return None;
    }
    let host = strip_port(authority)?
        .trim_end_matches('.')
        .to_ascii_lowercase();
    if host.is_empty() || !host_allowed(&host) {
        return None;
    }
    Some(host)
}

/// True when `bytes` starts with a PNG, ICO, WebP, or JPEG signature.
pub(crate) fn is_icon_image(bytes: &[u8]) -> bool {
    if bytes.len() < 4 {
        return false;
    }
    if looks_like_markup(bytes) {
        return false;
    }
    is_png(bytes) || is_jpeg(bytes) || is_ico(bytes) || is_webp(bytes)
}

pub(crate) fn cache_key(host: &str) -> String {
    let digest = Sha256::digest(host.as_bytes());
    digest.iter().map(|byte| format!("{byte:02x}")).collect()
}

pub(crate) fn cached_icon(cache_dir: &Path, host: &str) -> Result<Option<Vec<u8>>, Error> {
    let path = cache_path(cache_dir, host);
    if !path.is_file() {
        return Ok(None);
    }
    let bytes = fs::read(&path).map_err(|_| Error::Io)?;
    if !is_icon_image(&bytes) {
        let _ = fs::remove_file(&path);
        return Ok(None);
    }
    Ok(Some(bytes))
}

pub(crate) fn store_icon(cache_dir: &Path, host: &str, bytes: &[u8]) -> Result<(), Error> {
    if !is_icon_image(bytes) {
        return Err(Error::InvalidInput);
    }
    let dir = cache_dir.join(CACHE_DIR);
    fs::create_dir_all(&dir).map_err(|_| Error::Io)?;
    write_private_atomic(&cache_path(cache_dir, host), bytes)
}

pub(crate) fn clear_icon_cache(cache_dir: &Path) -> Result<(), Error> {
    let dir = cache_dir.join(CACHE_DIR);
    if dir.is_dir() {
        fs::remove_dir_all(&dir).map_err(|_| Error::Io)?;
    }
    Ok(())
}

/// Return a cached icon, or fetch one when `allow_network` is true.
///
/// A missing icon is `Ok(None)`. Network, size, and type failures are also
/// `Ok(None)` so a list row can keep the letter monogram.
pub(crate) fn website_icon(
    url: &str,
    cache_dir: &Path,
    allow_network: bool,
) -> Result<Option<Vec<u8>>, Error> {
    let Some(host) = bare_host(url) else {
        return Ok(None);
    };
    if let Some(bytes) = cached_icon(cache_dir, &host)? {
        return Ok(Some(bytes));
    }
    if !allow_network {
        return Ok(None);
    }
    let fetched = fetch_icon(&host);
    if let Some(bytes) = fetched {
        store_icon(cache_dir, &host, &bytes)?;
        return Ok(Some(bytes));
    }
    Ok(None)
}

fn fetch_icon(host: &str) -> Option<Vec<u8>> {
    let duck = format!("https://icons.duckduckgo.com/ip3/{host}.ico");
    if let Some(bytes) = fetch_https(&duck) {
        return Some(bytes);
    }
    let fallback = format!("https://{host}/favicon.ico");
    fetch_https(&fallback)
}

fn fetch_https(url: &str) -> Option<Vec<u8>> {
    if !url.starts_with("https://") {
        return None;
    }
    let agent = ureq::AgentBuilder::new()
        .timeout(TIMEOUT)
        .redirects(4)
        .build();
    let response = agent
        .get(url)
        .set("User-Agent", "keyvault")
        .set(
            "Accept",
            "image/png,image/jpeg,image/webp,image/x-icon,image/vnd.microsoft.icon",
        )
        .call()
        .ok()?;
    if response.status() != 200 {
        return None;
    }
    if !response.get_url().starts_with("https://") {
        return None;
    }
    let bytes = read_capped(response).ok()?;
    if is_icon_image(&bytes) {
        Some(bytes)
    } else {
        None
    }
}

fn read_capped(response: ureq::Response) -> Result<Vec<u8>, Error> {
    let mut reader = response.into_reader();
    let mut buf = Vec::new();
    let mut chunk = [0u8; 4096];
    loop {
        let read = reader.read(&mut chunk).map_err(|_| Error::Io)?;
        if read == 0 {
            break;
        }
        if buf.len() + read > MAX_BYTES {
            return Err(Error::TooLarge);
        }
        buf.extend_from_slice(&chunk[..read]);
    }
    Ok(buf)
}

fn cache_path(cache_dir: &Path, host: &str) -> PathBuf {
    cache_dir.join(CACHE_DIR).join(cache_key(host))
}

fn strip_scheme(input: &str) -> &str {
    if let Some(index) = input.find("://") {
        &input[index + 3..]
    } else {
        input
    }
}

fn strip_credentials(input: &str) -> &str {
    let authority_end = input.find(['/', '?', '#']).unwrap_or(input.len());
    let authority = &input[..authority_end];
    if let Some(at) = authority.rfind('@') {
        &input[at + 1..]
    } else {
        input
    }
}

fn strip_port(authority: &str) -> Option<&str> {
    if authority.starts_with('[') {
        return None;
    }
    match authority.rsplit_once(':') {
        Some((host, port)) if !host.is_empty() && port.chars().all(|c| c.is_ascii_digit()) => {
            Some(host)
        }
        Some(_) => None,
        None => Some(authority),
    }
}

fn host_allowed(host: &str) -> bool {
    if host == "localhost" || host.ends_with(".localhost") {
        return false;
    }
    if host.ends_with(".local") || host.ends_with(".internal") || host.ends_with(".lan") {
        return false;
    }
    if is_ipv4(host) {
        return false;
    }
    let labels: Vec<&str> = host.split('.').collect();
    if labels.len() < 2 {
        return false;
    }
    if host.len() > 253 {
        return false;
    }
    labels.iter().all(|label| label_ok(label))
}

fn label_ok(label: &str) -> bool {
    if label.is_empty() || label.len() > 63 {
        return false;
    }
    if label.starts_with('-') || label.ends_with('-') {
        return false;
    }
    label.chars().all(|c| c.is_ascii_alphanumeric() || c == '-')
}

fn is_ipv4(host: &str) -> bool {
    let parts: Vec<&str> = host.split('.').collect();
    if parts.len() != 4 {
        return false;
    }
    parts.iter().all(|part| {
        if part.is_empty() || part.len() > 3 {
            return false;
        }
        if part.len() > 1 && part.starts_with('0') {
            return false;
        }
        part.parse::<u8>().is_ok()
    })
}

fn looks_like_markup(bytes: &[u8]) -> bool {
    let start = bytes
        .iter()
        .position(|byte| !byte.is_ascii_whitespace())
        .unwrap_or(bytes.len());
    let rest = &bytes[start..];
    rest.starts_with(b"<") || rest.starts_with(b"<!DOCTYPE") || rest.starts_with(b"<?xml")
}

fn is_png(bytes: &[u8]) -> bool {
    bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A])
}

fn is_jpeg(bytes: &[u8]) -> bool {
    bytes.starts_with(&[0xFF, 0xD8, 0xFF])
}

fn is_ico(bytes: &[u8]) -> bool {
    bytes.starts_with(&[0x00, 0x00, 0x01, 0x00])
}

fn is_webp(bytes: &[u8]) -> bool {
    bytes.len() >= 12 && bytes.starts_with(b"RIFF") && &bytes[8..12] == b"WEBP"
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn temp_dir() -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir = std::env::temp_dir().join(format!("keyvault-icons-{nanos}"));
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    fn png() -> Vec<u8> {
        let mut bytes = vec![0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A];
        bytes.extend_from_slice(&[0, 0, 0, 0]);
        bytes
    }

    #[test]
    fn extracts_bare_host_from_urls() {
        assert_eq!(
            bare_host("https://example.com/login?next=1#top").as_deref(),
            Some("example.com")
        );
        assert_eq!(
            bare_host("HTTP://Example.COM:443/path").as_deref(),
            Some("example.com")
        );
        assert_eq!(
            bare_host("https://user:secret@mail.example.com/inbox").as_deref(),
            Some("mail.example.com")
        );
        assert_eq!(bare_host("example.com").as_deref(), Some("example.com"));
        assert_eq!(
            bare_host("https://sub.domain.example.co.uk.").as_deref(),
            Some("sub.domain.example.co.uk")
        );
    }

    #[test]
    fn rejects_private_and_ip_hosts() {
        for value in [
            "https://127.0.0.1/",
            "https://192.168.0.10/admin",
            "https://[::1]/",
            "https://localhost/",
            "https://printer.local/",
            "https://vault.internal/",
            "https://nas.lan/",
            "https://intranet/",
            "not a host",
            "https://-bad.example.com/",
            "https://example..com/",
            "",
        ] {
            assert_eq!(bare_host(value), None, "{value}");
        }
    }

    #[test]
    fn magic_bytes_accept_images_and_reject_markup() {
        assert!(is_icon_image(&png()));
        assert!(is_icon_image(&[0xFF, 0xD8, 0xFF, 0xE0]));
        assert!(is_icon_image(&[0x00, 0x00, 0x01, 0x00, 0x01]));
        let mut webp = b"RIFF".to_vec();
        webp.extend_from_slice(&[0, 0, 0, 0]);
        webp.extend_from_slice(b"WEBP");
        assert!(is_icon_image(&webp));
        assert!(!is_icon_image(b"<!DOCTYPE html><html></html>"));
        assert!(!is_icon_image(
            b"<svg xmlns='http://www.w3.org/2000/svg'></svg>"
        ));
        assert!(!is_icon_image(b"<script>alert(1)</script>"));
        assert!(!is_icon_image(b"GIF89a"));
        assert!(!is_icon_image(&[0x00, 0x00, 0x02, 0x00]));
    }

    #[test]
    fn hashed_cache_write_read_and_clear() {
        let dir = temp_dir();
        let host = "bank.example";
        let key = cache_key(host);
        assert_eq!(key.len(), 64);
        assert!(!key.contains("bank"));
        assert!(!key.contains("example"));
        store_icon(&dir, host, &png()).unwrap();
        let stored = dir.join(CACHE_DIR).join(&key);
        assert!(stored.is_file());
        let listed: Vec<_> = fs::read_dir(dir.join(CACHE_DIR))
            .unwrap()
            .map(|entry| entry.unwrap().file_name().to_string_lossy().into_owned())
            .collect();
        assert_eq!(listed, vec![key]);
        assert_eq!(
            cached_icon(&dir, host).unwrap().as_deref(),
            Some(png().as_slice())
        );
        assert_eq!(
            website_icon("https://bank.example/login", &dir, false)
                .unwrap()
                .as_deref(),
            Some(png().as_slice())
        );
        clear_icon_cache(&dir).unwrap();
        assert!(cached_icon(&dir, host).unwrap().is_none());
        assert!(!dir.join(CACHE_DIR).exists());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn network_stays_off_when_disabled() {
        let dir = temp_dir();
        assert!(website_icon("https://example.com", &dir, false)
            .unwrap()
            .is_none());
        assert!(!dir.join(CACHE_DIR).exists());
        let _ = fs::remove_dir_all(&dir);
    }
}
