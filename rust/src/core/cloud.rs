//! Zero-knowledge multi-cloud sync.
//!
//! Vault bytes are sealed in Vault Format v2 before they leave this process.
//! Remote stores only see the opaque blob plus a small non-sensitive manifest.
//! Secrets live in [`SyncSecrets`] and are wiped on drop. Nothing here logs a
//! token, password, or vault field.

use std::collections::BTreeMap;
use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::time::Duration;

use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use hkdf::Hkdf;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

use super::crypto::{self, aead_open, aead_seal, VaultKey, KEY_LEN, NONCE_LEN};
use super::error::Error;
use super::folder::{self, VAULT_FILE};
use super::format::{self, OpenedVault};
use super::store::write_private_atomic;
use super::vault::{conflict_copy_count, merge_bodies_with_base};
use hmac::{Hmac, KeyInit, Mac};

pub(crate) const CONFIG_FILE: &str = "sync.config";
pub(crate) const PRESYNC_BACKUP: &str = "vault.keyvault.presync";
pub(crate) const MANIFEST_NAME: &str = "sync.manifest";
const CONFIG_MAGIC: &[u8; 4] = b"KVSC";
const CONFIG_INFO: &[u8] = b"keyvault-sync-config-v25";
const MAX_BLOB: usize = format::MAX_FILE;
const MAX_MANIFEST: usize = 4_096;

/// In-memory secrets. Dropping this value wipes every field.
#[derive(Clone, Default, Serialize, Deserialize, Zeroize, ZeroizeOnDrop)]
pub(crate) struct SyncSecrets {
    #[serde(default)]
    pub(crate) username: String,
    #[serde(default)]
    pub(crate) password: String,
    #[serde(default)]
    pub(crate) bearer: String,
    #[serde(default)]
    pub(crate) access_key: String,
    #[serde(default)]
    pub(crate) secret_key: String,
    #[serde(default)]
    pub(crate) client_id: String,
    #[serde(default)]
    pub(crate) client_secret: String,
    #[serde(default)]
    pub(crate) refresh_token: String,
    #[serde(default)]
    pub(crate) access_token: String,
    #[serde(default)]
    pub(crate) pkce_verifier: String,
}

#[derive(Clone, Serialize, Deserialize)]
pub(crate) struct SyncConfig {
    pub(crate) provider: String,
    #[serde(default)]
    pub(crate) endpoint: String,
    #[serde(default)]
    pub(crate) remote_path: String,
    #[serde(default)]
    pub(crate) region: String,
    #[serde(default)]
    pub(crate) bucket: String,
    #[serde(default)]
    pub(crate) prefix: String,
    #[serde(default)]
    pub(crate) folder_path: String,
    #[serde(default)]
    pub(crate) redirect_uri: String,
    #[serde(default)]
    pub(crate) allow_http: bool,
    #[serde(default)]
    pub(crate) auto_sync: bool,
    #[serde(default)]
    pub(crate) last_synced_ms: i64,
    #[serde(default)]
    pub(crate) last_etag: String,
    #[serde(default)]
    pub(crate) device_id: String,
    #[serde(default)]
    pub(crate) conflict_count: u32,
    #[serde(default)]
    pub(crate) account_label: String,
    #[serde(skip)]
    pub(crate) secrets: SyncSecrets,
}

impl Default for SyncConfig {
    fn default() -> Self {
        Self {
            provider: String::new(),
            endpoint: String::new(),
            remote_path: "Keyvault".to_string(),
            region: "auto".to_string(),
            bucket: String::new(),
            prefix: "Keyvault/".to_string(),
            folder_path: String::new(),
            redirect_uri: "http://127.0.0.1:17825/oauth".to_string(),
            allow_http: false,
            auto_sync: true,
            last_synced_ms: 0,
            last_etag: String::new(),
            device_id: String::new(),
            conflict_count: 0,
            account_label: String::new(),
            secrets: SyncSecrets::default(),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct RemoteBlob {
    pub(crate) bytes: Vec<u8>,
    pub(crate) etag: String,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct SyncReport {
    pub(crate) conflict_count: u32,
    pub(crate) etag: String,
    pub(crate) uploaded: bool,
}

/// One remote home for a sealed vault. Every provider implements this.
pub(crate) trait SyncBackend {
    fn provider_id(&self) -> &'static str;
    fn test_connection(&mut self) -> Result<(), Error>;
    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error>;
    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error>;
}

#[derive(Clone, Debug)]
pub(crate) struct HttpRequest {
    pub(crate) method: String,
    pub(crate) url: String,
    pub(crate) headers: Vec<(String, String)>,
    pub(crate) body: Vec<u8>,
}

#[derive(Clone, Debug)]
pub(crate) struct HttpResponse {
    pub(crate) status: u16,
    pub(crate) headers: Vec<(String, String)>,
    pub(crate) body: Vec<u8>,
}

impl HttpResponse {
    fn header(&self, name: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(key, _)| key.eq_ignore_ascii_case(name))
            .map(|(_, value)| value.as_str())
    }
}

pub(crate) trait HttpClient {
    fn send(&self, request: HttpRequest) -> Result<HttpResponse, Error>;
}

pub(crate) struct UreqClient;

impl HttpClient for UreqClient {
    fn send(&self, request: HttpRequest) -> Result<HttpResponse, Error> {
        let agent = ureq::AgentBuilder::new()
            .timeout(Duration::from_secs(20))
            .redirects(0)
            .build();
        let mut call = agent.request(&request.method, &request.url);
        for (key, value) in &request.headers {
            call = call.set(key, value);
        }
        let result = if request.body.is_empty() && request.method == "GET" {
            call.call()
        } else {
            call.send_bytes(&request.body)
        };
        match result {
            Ok(response) => read_ureq(response),
            Err(ureq::Error::Status(_, response)) => read_ureq(response),
            Err(_) => Err(Error::Io),
        }
    }
}

fn read_ureq(response: ureq::Response) -> Result<HttpResponse, Error> {
    let status = response.status();
    let mut headers = Vec::new();
    for name in ["etag", "ETag", "content-type"] {
        if let Some(value) = response.header(name) {
            headers.push((name.to_string(), value.to_string()));
        }
    }
    let mut body = Vec::new();
    response
        .into_reader()
        .take((MAX_BLOB + 1) as u64)
        .read_to_end(&mut body)
        .map_err(|_| Error::Io)?;
    if body.len() > MAX_BLOB {
        return Err(Error::TooLarge);
    }
    Ok(HttpResponse {
        status,
        headers,
        body,
    })
}

/// In-memory HTTP stand-in for unit tests. Never opens a socket.
#[cfg(test)]
#[derive(Default)]
pub(crate) struct MemoryHttp {
    pub(crate) objects: BTreeMap<String, (String, Vec<u8>)>,
    pub(crate) next: u64,
}

#[cfg(test)]
impl HttpClient for MemoryHttp {
    fn send(&self, _request: HttpRequest) -> Result<HttpResponse, Error> {
        Err(Error::Io)
    }
}

/// Mutable mock so tests can record writes.
#[cfg(test)]
pub(crate) struct MemoryHttpMut {
    inner: std::cell::RefCell<MemoryHttp>,
}

#[cfg(test)]
impl MemoryHttpMut {
    pub(crate) fn new() -> Self {
        Self {
            inner: std::cell::RefCell::new(MemoryHttp::default()),
        }
    }
}

#[cfg(test)]
fn mock_object_key(url: &str) -> String {
    if url.contains("googleapis.com") {
        "gdrive-vault".to_string()
    } else if url.contains("dropboxapi.com") {
        "dropbox-vault".to_string()
    } else if url.contains("graph.microsoft.com") {
        "onedrive-vault".to_string()
    } else {
        url.to_string()
    }
}

#[cfg(test)]
impl HttpClient for MemoryHttpMut {
    fn send(&self, request: HttpRequest) -> Result<HttpResponse, Error> {
        let mut http = self.inner.borrow_mut();
        let method = request.method.to_ascii_uppercase();
        let key = mock_object_key(&request.url);
        if method == "PROPFIND" || method == "HEAD" {
            let exists = http.objects.contains_key(&key);
            return Ok(HttpResponse {
                status: if exists { 207 } else { 404 },
                headers: Vec::new(),
                body: Vec::new(),
            });
        }
        if method == "GET" {
            if let Some((etag, bytes)) = http.objects.get(&key) {
                return Ok(HttpResponse {
                    status: 200,
                    headers: vec![("etag".to_string(), etag.clone())],
                    body: bytes.clone(),
                });
            }
            return Ok(HttpResponse {
                status: 404,
                headers: Vec::new(),
                body: Vec::new(),
            });
        }
        if method == "PUT" || method == "POST" {
            if let Some(expected) = request
                .headers
                .iter()
                .find(|(key, _)| key.eq_ignore_ascii_case("if-match"))
                .map(|(_, value)| value.as_str())
            {
                let current = http
                    .objects
                    .get(&key)
                    .map(|(etag, _)| etag.as_str())
                    .unwrap_or("");
                if !current.is_empty() && current != expected {
                    return Ok(HttpResponse {
                        status: 412,
                        headers: vec![("etag".to_string(), current.to_string())],
                        body: Vec::new(),
                    });
                }
            }
            http.next = http.next.saturating_add(1);
            let etag = format!("\"{}\"", http.next);
            http.objects.insert(key, (etag.clone(), request.body));
            return Ok(HttpResponse {
                status: 200,
                headers: vec![("etag".to_string(), etag)],
                body: b"{}".to_vec(),
            });
        }
        Ok(HttpResponse {
            status: 405,
            headers: Vec::new(),
            body: Vec::new(),
        })
    }
}

pub(crate) fn require_https(url: &str, allow_http: bool) -> Result<(), Error> {
    if url.starts_with("https://") {
        return Ok(());
    }
    if url.starts_with("http://") {
        if allow_http {
            return Ok(());
        }
        return Err(Error::InsecureHttp);
    }
    Err(Error::InvalidInput)
}

fn join_url(base: &str, path: &str) -> String {
    format!(
        "{}/{}",
        base.trim_end_matches('/'),
        path.trim_start_matches('/')
    )
}

fn hex_lower(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

fn hmac_sha256(key: &[u8], data: &[u8]) -> [u8; 32] {
    let mut mac =
        <Hmac<Sha256> as KeyInit>::new_from_slice(key).expect("HMAC accepts any key length");
    mac.update(data);
    mac.finalize().into_bytes().into()
}

pub(crate) fn sha256_hex(bytes: &[u8]) -> String {
    hex_lower(&Sha256::digest(bytes))
}

/// AWS Signature Version 4 for S3-compatible stores. Pure Rust.
#[allow(clippy::too_many_arguments)]
pub(crate) fn sign_sigv4(
    method: &str,
    url: &str,
    region: &str,
    access_key: &str,
    secret_key: &str,
    payload: &[u8],
    amz_date: &str,
    extra_headers: &[(&str, &str)],
) -> Result<Vec<(String, String)>, Error> {
    let parsed = parse_url(url)?;
    let date = amz_date.get(..8).ok_or(Error::InvalidInput)?;
    let payload_hash = sha256_hex(payload);
    let mut headers: BTreeMap<String, String> = BTreeMap::new();
    headers.insert("host".to_string(), parsed.host.clone());
    headers.insert("x-amz-content-sha256".to_string(), payload_hash.clone());
    headers.insert("x-amz-date".to_string(), amz_date.to_string());
    for (key, value) in extra_headers {
        headers.insert(key.to_ascii_lowercase(), (*value).to_string());
    }
    let signed_headers = headers.keys().cloned().collect::<Vec<_>>().join(";");
    let mut canonical_headers = String::new();
    for (key, value) in &headers {
        canonical_headers.push_str(key);
        canonical_headers.push(':');
        canonical_headers.push_str(value.trim());
        canonical_headers.push('\n');
    }
    let canonical = format!(
        "{method}\n{}\n{}\n{canonical_headers}\n{signed_headers}\n{payload_hash}",
        parsed.path, parsed.query
    );
    let scope = format!("{date}/{region}/s3/aws4_request");
    let string_to_sign = format!(
        "AWS4-HMAC-SHA256\n{amz_date}\n{scope}\n{}",
        sha256_hex(canonical.as_bytes())
    );
    let mut k_date = hmac_sha256(format!("AWS4{secret_key}").as_bytes(), date.as_bytes());
    let mut k_region = hmac_sha256(&k_date, region.as_bytes());
    let mut k_service = hmac_sha256(&k_region, b"s3");
    let mut k_signing = hmac_sha256(&k_service, b"aws4_request");
    let signature = hex_lower(&hmac_sha256(&k_signing, string_to_sign.as_bytes()));
    k_date.zeroize();
    k_region.zeroize();
    k_service.zeroize();
    k_signing.zeroize();
    let authorization = format!(
        "AWS4-HMAC-SHA256 Credential={access_key}/{scope}, SignedHeaders={signed_headers}, Signature={signature}"
    );
    Ok(vec![
        ("Authorization".to_string(), authorization),
        ("x-amz-content-sha256".to_string(), payload_hash),
        ("x-amz-date".to_string(), amz_date.to_string()),
        ("Host".to_string(), parsed.host),
    ])
}

struct ParsedUrl {
    host: String,
    path: String,
    query: String,
}

fn parse_url(url: &str) -> Result<ParsedUrl, Error> {
    let without = url
        .strip_prefix("https://")
        .or_else(|| url.strip_prefix("http://"))
        .ok_or(Error::InvalidInput)?;
    let (host_port, rest) = without.split_once('/').unwrap_or((without, ""));
    let (path, query) = rest.split_once('?').unwrap_or((rest, ""));
    Ok(ParsedUrl {
        host: host_port.to_string(),
        path: format!("/{path}"),
        query: query.to_string(),
    })
}

pub(crate) fn pkce_pair() -> Result<(String, String), Error> {
    let mut bytes = [0u8; 32];
    crypto::fill_random(&mut bytes)?;
    let verifier = URL_SAFE_NO_PAD.encode(bytes);
    bytes.zeroize();
    let challenge = URL_SAFE_NO_PAD.encode(Sha256::digest(verifier.as_bytes()));
    Ok((verifier, challenge))
}

pub(crate) fn oauth_authorize_url(
    provider: &str,
    client_id: &str,
    redirect_uri: &str,
    challenge: &str,
) -> Result<String, Error> {
    if client_id.is_empty() || redirect_uri.is_empty() || challenge.is_empty() {
        return Err(Error::InvalidInput);
    }
    let (base, scope) = match provider {
        "gdrive" => (
            "https://accounts.google.com/o/oauth2/v2/auth",
            "https://www.googleapis.com/auth/drive.appdata",
        ),
        "onedrive" => (
            "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
            "Files.ReadWrite.AppFolder offline_access User.Read",
        ),
        "dropbox" => (
            "https://www.dropbox.com/oauth2/authorize",
            "files.content.write files.content.read account_info.read",
        ),
        _ => return Err(Error::InvalidInput),
    };
    let extra = match provider {
        "gdrive" => "&access_type=offline&prompt=consent",
        "dropbox" => "&token_access_type=offline",
        _ => "",
    };
    Ok(format!(
        "{base}?response_type=code&client_id={}&redirect_uri={}&code_challenge={challenge}&code_challenge_method=S256&scope={}{extra}",
        urlencoding_lite(client_id),
        urlencoding_lite(redirect_uri),
        urlencoding_lite(scope)
    ))
}

fn urlencoding_lite(value: &str) -> String {
    let mut out = String::new();
    for byte in value.bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(byte as char)
            }
            _ => out.push_str(&format!("%{byte:02X}")),
        }
    }
    out
}

pub(crate) fn oauth_token_url(provider: &str) -> Result<&'static str, Error> {
    match provider {
        "gdrive" => Ok("https://oauth2.googleapis.com/token"),
        "onedrive" => Ok("https://login.microsoftonline.com/common/oauth2/v2.0/token"),
        "dropbox" => Ok("https://api.dropboxapi.com/oauth2/token"),
        _ => Err(Error::InvalidInput),
    }
}

fn form_body(pairs: &[(&str, &str)]) -> Vec<u8> {
    pairs
        .iter()
        .map(|(key, value)| format!("{}={}", urlencoding_lite(key), urlencoding_lite(value)))
        .collect::<Vec<_>>()
        .join("&")
        .into_bytes()
}

pub(crate) fn refresh_oauth_token(
    http: &dyn HttpClient,
    provider: &str,
    client_id: &str,
    refresh_token: &str,
) -> Result<(String, String), Error> {
    if client_id.is_empty() || refresh_token.is_empty() {
        return Err(Error::InvalidInput);
    }
    let body = form_body(&[
        ("grant_type", "refresh_token"),
        ("refresh_token", refresh_token),
        ("client_id", client_id),
    ]);
    let response = http.send(HttpRequest {
        method: "POST".to_string(),
        url: oauth_token_url(provider)?.to_string(),
        headers: vec![(
            "Content-Type".to_string(),
            "application/x-www-form-urlencoded".to_string(),
        )],
        body,
    })?;
    parse_token_response(&response.body)
}

pub(crate) fn exchange_oauth_code(
    http: &dyn HttpClient,
    provider: &str,
    client_id: &str,
    redirect_uri: &str,
    code: &str,
    verifier: &str,
) -> Result<(String, String), Error> {
    let body = form_body(&[
        ("grant_type", "authorization_code"),
        ("code", code),
        ("client_id", client_id),
        ("redirect_uri", redirect_uri),
        ("code_verifier", verifier),
    ]);
    let response = http.send(HttpRequest {
        method: "POST".to_string(),
        url: oauth_token_url(provider)?.to_string(),
        headers: vec![(
            "Content-Type".to_string(),
            "application/x-www-form-urlencoded".to_string(),
        )],
        body,
    })?;
    parse_token_response(&response.body)
}

pub(crate) fn oauth_account_label(
    http: &dyn HttpClient,
    provider: &str,
    access_token: &str,
) -> Result<String, Error> {
    if access_token.is_empty() {
        return Err(Error::InvalidInput);
    }
    let (method, url, extra) = match provider {
        "gdrive" => (
            "GET",
            "https://www.googleapis.com/oauth2/v2/userinfo",
            Vec::new(),
        ),
        "onedrive" => ("GET", "https://graph.microsoft.com/v1.0/me", Vec::new()),
        "dropbox" => (
            "POST",
            "https://api.dropboxapi.com/2/users/get_current_account",
            vec![("Content-Type".to_string(), "application/json".to_string())],
        ),
        _ => return Err(Error::InvalidInput),
    };
    let mut headers = vec![(
        "Authorization".to_string(),
        format!("Bearer {access_token}"),
    )];
    headers.extend(extra);
    let response = http.send(HttpRequest {
        method: method.to_string(),
        url: url.to_string(),
        headers,
        body: if method == "POST" {
            b"null".to_vec()
        } else {
            Vec::new()
        },
    })?;
    if !(200..300).contains(&response.status) {
        return Err(Error::Io);
    }
    let value: serde_json::Value =
        serde_json::from_slice(&response.body).map_err(|_| Error::Damaged)?;
    let email = value
        .get("email")
        .and_then(|item| item.as_str())
        .or_else(|| value.get("mail").and_then(|item| item.as_str()))
        .or_else(|| {
            value
                .get("userPrincipalName")
                .and_then(|item| item.as_str())
        })
        .unwrap_or("");
    let name = value
        .get("name")
        .and_then(|item| item.as_str())
        .or_else(|| value.get("displayName").and_then(|item| item.as_str()))
        .or_else(|| value.get("display_name").and_then(|item| item.as_str()))
        .unwrap_or("");
    if !email.is_empty() {
        return Ok(email.to_string());
    }
    if !name.is_empty() {
        return Ok(name.to_string());
    }
    Ok(String::new())
}

fn parse_token_response(body: &[u8]) -> Result<(String, String), Error> {
    let value: serde_json::Value = serde_json::from_slice(body).map_err(|_| Error::Damaged)?;
    let access = value
        .get("access_token")
        .and_then(|item| item.as_str())
        .unwrap_or("")
        .to_string();
    let refresh = value
        .get("refresh_token")
        .and_then(|item| item.as_str())
        .unwrap_or("")
        .to_string();
    if access.is_empty() {
        return Err(Error::InvalidInput);
    }
    Ok((access, refresh))
}

pub(crate) struct WebDavBackend<'a> {
    http: &'a dyn HttpClient,
    url: String,
    auth: String,
}

impl<'a> WebDavBackend<'a> {
    pub(crate) fn new(
        http: &'a dyn HttpClient,
        endpoint: &str,
        remote_path: &str,
        secrets: &SyncSecrets,
        allow_http: bool,
    ) -> Result<Self, Error> {
        require_https(endpoint, allow_http)?;
        let url = join_url(endpoint, &format!("{remote_path}/{VAULT_FILE}"));
        let auth = if !secrets.bearer.is_empty() {
            format!("Bearer {}", secrets.bearer)
        } else {
            let token = base64::engine::general_purpose::STANDARD
                .encode(format!("{}:{}", secrets.username, secrets.password));
            format!("Basic {token}")
        };
        Ok(Self { http, url, auth })
    }
}

impl SyncBackend for WebDavBackend<'_> {
    fn provider_id(&self) -> &'static str {
        "webdav"
    }

    fn test_connection(&mut self) -> Result<(), Error> {
        let response = self.http.send(HttpRequest {
            method: "PROPFIND".to_string(),
            url: self.url.clone(),
            headers: vec![
                ("Authorization".to_string(), self.auth.clone()),
                ("Depth".to_string(), "0".to_string()),
            ],
            body: Vec::new(),
        })?;
        if response.status == 401 || response.status == 403 {
            return Err(Error::InvalidInput);
        }
        Ok(())
    }

    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error> {
        pull_get(
            self.http,
            &self.url,
            &[("Authorization", self.auth.as_str())],
        )
    }

    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error> {
        push_put(
            self.http,
            &self.url,
            sealed,
            expected_etag,
            &[("Authorization", self.auth.as_str())],
        )
    }
}

pub(crate) struct S3Backend<'a> {
    http: &'a dyn HttpClient,
    url: String,
    region: String,
    access_key: String,
    secret_key: String,
}

impl<'a> S3Backend<'a> {
    pub(crate) fn new(
        http: &'a dyn HttpClient,
        endpoint: &str,
        bucket: &str,
        prefix: &str,
        region: &str,
        secrets: &SyncSecrets,
        allow_http: bool,
    ) -> Result<Self, Error> {
        require_https(endpoint, allow_http)?;
        if bucket.is_empty() || secrets.access_key.is_empty() || secrets.secret_key.is_empty() {
            return Err(Error::InvalidInput);
        }
        let key = format!("{}{VAULT_FILE}", ensure_slash(prefix));
        let url = join_url(endpoint, &format!("{bucket}/{key}"));
        Ok(Self {
            http,
            url,
            region: if region.is_empty() {
                "us-east-1".to_string()
            } else {
                region.to_string()
            },
            access_key: secrets.access_key.clone(),
            secret_key: secrets.secret_key.clone(),
        })
    }

    fn signed(
        &self,
        method: &str,
        payload: &[u8],
        extra: &[(&str, &str)],
    ) -> Result<Vec<(String, String)>, Error> {
        sign_sigv4(
            method,
            &self.url,
            &self.region,
            &self.access_key,
            &self.secret_key,
            payload,
            "20261222T000000Z",
            extra,
        )
    }
}

impl Drop for S3Backend<'_> {
    fn drop(&mut self) {
        self.secret_key.zeroize();
        self.access_key.zeroize();
    }
}

impl SyncBackend for S3Backend<'_> {
    fn provider_id(&self) -> &'static str {
        "s3"
    }

    fn test_connection(&mut self) -> Result<(), Error> {
        let headers = self.signed("GET", &[], &[])?;
        let response = self.http.send(HttpRequest {
            method: "GET".to_string(),
            url: self.url.clone(),
            headers,
            body: Vec::new(),
        })?;
        if response.status == 403 {
            return Err(Error::InvalidInput);
        }
        Ok(())
    }

    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error> {
        let headers = self.signed("GET", &[], &[])?;
        let response = self.http.send(HttpRequest {
            method: "GET".to_string(),
            url: self.url.clone(),
            headers,
            body: Vec::new(),
        })?;
        blob_from_get(response)
    }

    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error> {
        let extra = expected_etag
            .filter(|etag| !etag.is_empty())
            .map(|etag| vec![("if-match", etag)])
            .unwrap_or_default();
        let headers = self.signed("PUT", sealed, &extra)?;
        let response = self.http.send(HttpRequest {
            method: "PUT".to_string(),
            url: self.url.clone(),
            headers,
            body: sealed.to_vec(),
        })?;
        etag_from_put(response)
    }
}

fn ensure_slash(prefix: &str) -> String {
    if prefix.is_empty() {
        String::new()
    } else if prefix.ends_with('/') {
        prefix.to_string()
    } else {
        format!("{prefix}/")
    }
}

pub(crate) struct DriveBackend<'a> {
    http: &'a dyn HttpClient,
    provider: &'static str,
    token: String,
    download: String,
    upload: String,
}

impl<'a> DriveBackend<'a> {
    pub(crate) fn google(http: &'a dyn HttpClient, token: &str) -> Self {
        Self {
            http,
            provider: "gdrive",
            token: token.to_string(),
            download: "https://www.googleapis.com/drive/v3/files/keyvault-vault?alt=media"
                .to_string(),
            upload:
                "https://www.googleapis.com/upload/drive/v3/files/keyvault-vault?uploadType=media"
                    .to_string(),
        }
    }

    pub(crate) fn onedrive(http: &'a dyn HttpClient, token: &str) -> Self {
        Self {
            http,
            provider: "onedrive",
            token: token.to_string(),
            download:
                "https://graph.microsoft.com/v1.0/me/drive/special/approot:/vault.keyvault:/content"
                    .to_string(),
            upload:
                "https://graph.microsoft.com/v1.0/me/drive/special/approot:/vault.keyvault:/content"
                    .to_string(),
        }
    }

    pub(crate) fn dropbox(http: &'a dyn HttpClient, token: &str) -> Self {
        Self {
            http,
            provider: "dropbox",
            token: token.to_string(),
            download: "https://content.dropboxapi.com/2/files/download".to_string(),
            upload: "https://content.dropboxapi.com/2/files/upload".to_string(),
        }
    }

    fn auth_headers(&self) -> Vec<(String, String)> {
        let mut headers = vec![(
            "Authorization".to_string(),
            format!("Bearer {}", self.token),
        )];
        if self.provider == "dropbox" {
            headers.push((
                "Dropbox-API-Arg".to_string(),
                "{\"path\":\"/Keyvault/vault.keyvault\"}".to_string(),
            ));
        }
        headers
    }
}

impl Drop for DriveBackend<'_> {
    fn drop(&mut self) {
        self.token.zeroize();
    }
}

impl SyncBackend for DriveBackend<'_> {
    fn provider_id(&self) -> &'static str {
        self.provider
    }

    fn test_connection(&mut self) -> Result<(), Error> {
        if self.token.is_empty() {
            return Err(Error::InvalidInput);
        }
        let response = self.http.send(HttpRequest {
            method: "GET".to_string(),
            url: self.download.clone(),
            headers: self.auth_headers(),
            body: Vec::new(),
        })?;
        if response.status == 401 || response.status == 403 {
            return Err(Error::InvalidInput);
        }
        Ok(())
    }

    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error> {
        let response = self.http.send(HttpRequest {
            method: "GET".to_string(),
            url: self.download.clone(),
            headers: self.auth_headers(),
            body: Vec::new(),
        })?;
        blob_from_get(response)
    }

    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error> {
        let mut headers = self.auth_headers();
        if let Some(etag) = expected_etag.filter(|value| !value.is_empty()) {
            headers.push(("If-Match".to_string(), etag.to_string()));
        }
        let method = if self.provider == "gdrive" {
            "POST"
        } else {
            "PUT"
        };
        let response = self.http.send(HttpRequest {
            method: method.to_string(),
            url: self.upload.clone(),
            headers,
            body: sealed.to_vec(),
        })?;
        etag_from_put(response)
    }
}

pub(crate) struct FolderBackend {
    dir: PathBuf,
}

impl FolderBackend {
    pub(crate) fn new(path: &Path) -> Result<Self, Error> {
        if path.to_string_lossy().starts_with("content:") {
            return Err(Error::InvalidInput);
        }
        let dir = folder::ensure_sync_folder(path)?;
        Ok(Self { dir })
    }

    fn vault_path(&self) -> PathBuf {
        self.dir.join(VAULT_FILE)
    }
}

impl SyncBackend for FolderBackend {
    fn provider_id(&self) -> &'static str {
        "folder"
    }

    fn test_connection(&mut self) -> Result<(), Error> {
        if self.dir.is_dir() {
            Ok(())
        } else {
            Err(Error::NotFound)
        }
    }

    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error> {
        let path = self.vault_path();
        if !path.is_file() {
            return Ok(None);
        }
        let bytes = fs::read(&path).map_err(|_| Error::Io)?;
        let etag = sha256_hex(&bytes);
        Ok(Some(RemoteBlob { bytes, etag }))
    }

    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error> {
        if let Some(expected) = expected_etag.filter(|value| !value.is_empty()) {
            if let Some(current) = self.pull_remote()? {
                if current.etag != expected {
                    return Err(Error::SyncConflict);
                }
            }
        }
        folder::write_vault_with_backups(&self.dir, sealed)?;
        let hash = sha256_hex(sealed);
        let manifest = encode_public_manifest(1, "folder", 0, &hash)?;
        folder::write_manifest(&self.dir, &manifest)?;
        let _ = MANIFEST_NAME;
        Ok(hash)
    }
}

pub(crate) struct ICloudBackend {
    inner: Option<FolderBackend>,
}

impl ICloudBackend {
    pub(crate) fn new(container: Option<&Path>) -> Result<Self, Error> {
        if !icloud_supported() {
            return Ok(Self { inner: None });
        }
        let path = container.ok_or(Error::NotFound)?;
        Ok(Self {
            inner: Some(FolderBackend::new(path)?),
        })
    }
}

pub(crate) fn icloud_supported() -> bool {
    cfg!(any(target_os = "ios", target_os = "macos"))
}

impl SyncBackend for ICloudBackend {
    fn provider_id(&self) -> &'static str {
        "icloud"
    }

    fn test_connection(&mut self) -> Result<(), Error> {
        match self.inner.as_mut() {
            Some(inner) => inner.test_connection(),
            None => Err(Error::AppleOnly),
        }
    }

    fn pull_remote(&mut self) -> Result<Option<RemoteBlob>, Error> {
        match self.inner.as_mut() {
            Some(inner) => inner.pull_remote(),
            None => Err(Error::AppleOnly),
        }
    }

    fn push_remote(&mut self, sealed: &[u8], expected_etag: Option<&str>) -> Result<String, Error> {
        match self.inner.as_mut() {
            Some(inner) => inner.push_remote(sealed, expected_etag),
            None => Err(Error::AppleOnly),
        }
    }
}

fn pull_get(
    http: &dyn HttpClient,
    url: &str,
    headers: &[(&str, &str)],
) -> Result<Option<RemoteBlob>, Error> {
    let response = http.send(HttpRequest {
        method: "GET".to_string(),
        url: url.to_string(),
        headers: headers
            .iter()
            .map(|(key, value)| ((*key).to_string(), (*value).to_string()))
            .collect(),
        body: Vec::new(),
    })?;
    blob_from_get(response)
}

fn blob_from_get(response: HttpResponse) -> Result<Option<RemoteBlob>, Error> {
    if response.status == 404 {
        return Ok(None);
    }
    if !(200..300).contains(&response.status) {
        return Err(Error::Io);
    }
    if response.body.len() > MAX_BLOB {
        return Err(Error::TooLarge);
    }
    format::validate_sealed(&response.body)?;
    let etag = response
        .header("etag")
        .unwrap_or("")
        .trim_matches('"')
        .to_string();
    Ok(Some(RemoteBlob {
        bytes: response.body,
        etag,
    }))
}

fn push_put(
    http: &dyn HttpClient,
    url: &str,
    sealed: &[u8],
    expected_etag: Option<&str>,
    headers: &[(&str, &str)],
) -> Result<String, Error> {
    format::validate_sealed(sealed)?;
    let mut all: Vec<(String, String)> = headers
        .iter()
        .map(|(key, value)| ((*key).to_string(), (*value).to_string()))
        .collect();
    if let Some(etag) = expected_etag.filter(|value| !value.is_empty()) {
        all.push(("If-Match".to_string(), (*etag).to_string()));
    }
    let response = http.send(HttpRequest {
        method: "PUT".to_string(),
        url: url.to_string(),
        headers: all,
        body: sealed.to_vec(),
    })?;
    etag_from_put(response)
}

fn etag_from_put(response: HttpResponse) -> Result<String, Error> {
    if response.status == 412 {
        return Err(Error::SyncConflict);
    }
    if !(200..300).contains(&response.status) {
        return Err(Error::Io);
    }
    Ok(response
        .header("etag")
        .unwrap_or("")
        .trim_matches('"')
        .to_string())
}

pub(crate) fn encode_public_manifest(
    schema: u16,
    device_id: &str,
    updated_ms: i64,
    content_hash: &str,
) -> Result<Vec<u8>, Error> {
    if device_id.is_empty() || device_id.len() > 64 || content_hash.len() != 64 {
        return Err(Error::InvalidInput);
    }
    let value = serde_json::json!({
        "schema": schema,
        "device_id": device_id,
        "updated_ms": updated_ms,
        "content_hash": content_hash,
    });
    let bytes = serde_json::to_vec(&value).map_err(|_| Error::Io)?;
    if bytes.len() > MAX_MANIFEST {
        return Err(Error::TooLarge);
    }
    Ok(bytes)
}

#[cfg(test)]
pub(crate) fn manifest_hides_plaintext(bytes: &[u8]) -> bool {
    let text = String::from_utf8_lossy(bytes).to_lowercase();
    !text.contains("password")
        && !text.contains("username")
        && !text.contains("passkey")
        && !text.contains("title")
}

fn derive_config_key(vault_key: &VaultKey) -> Result<Zeroizing<[u8; KEY_LEN]>, Error> {
    let hk = Hkdf::<Sha256>::new(None, vault_key.as_bytes());
    let mut out = Zeroizing::new([0u8; KEY_LEN]);
    hk.expand(CONFIG_INFO, out.as_mut())
        .map_err(|_| Error::InvalidInput)?;
    Ok(out)
}

pub(crate) fn seal_config(
    vault_key: &VaultKey,
    vault_id: &str,
    config: &SyncConfig,
) -> Result<Vec<u8>, Error> {
    let mut payload = serde_json::to_vec(&config_with_secrets(config)).map_err(|_| Error::Io)?;
    let key = derive_config_key(vault_key)?;
    let mut nonce = [0u8; NONCE_LEN];
    crypto::fill_random(&mut nonce)?;
    let sealed = aead_seal(&key, &nonce, &payload, vault_id.as_bytes())?;
    payload.zeroize();
    let mut out = Vec::with_capacity(4 + NONCE_LEN + sealed.len());
    out.extend_from_slice(CONFIG_MAGIC);
    out.extend_from_slice(&nonce);
    out.extend_from_slice(&sealed);
    Ok(out)
}

pub(crate) fn open_config(
    vault_key: &VaultKey,
    vault_id: &str,
    bytes: &[u8],
) -> Result<SyncConfig, Error> {
    if bytes.len() < 4 + NONCE_LEN + 16 || &bytes[..4] != CONFIG_MAGIC {
        return Err(Error::Damaged);
    }
    let mut nonce = [0u8; NONCE_LEN];
    nonce.copy_from_slice(&bytes[4..4 + NONCE_LEN]);
    let key = derive_config_key(vault_key)?;
    let plain = aead_open(&key, &nonce, &bytes[4 + NONCE_LEN..], vault_id.as_bytes())?;
    let stored: StoredConfig = serde_json::from_slice(&plain).map_err(|_| Error::Damaged)?;
    Ok(stored.into_config())
}

#[derive(Serialize, Deserialize)]
struct StoredConfig {
    #[serde(flatten)]
    config: SyncConfig,
    #[serde(default)]
    username: String,
    #[serde(default)]
    password: String,
    #[serde(default)]
    bearer: String,
    #[serde(default)]
    access_key: String,
    #[serde(default)]
    secret_key: String,
    #[serde(default)]
    client_id: String,
    #[serde(default)]
    client_secret: String,
    #[serde(default)]
    refresh_token: String,
    #[serde(default)]
    access_token: String,
    #[serde(default)]
    pkce_verifier: String,
}

impl Drop for StoredConfig {
    fn drop(&mut self) {
        self.password.zeroize();
        self.bearer.zeroize();
        self.secret_key.zeroize();
        self.client_secret.zeroize();
        self.refresh_token.zeroize();
        self.access_token.zeroize();
        self.pkce_verifier.zeroize();
    }
}

fn config_with_secrets(config: &SyncConfig) -> StoredConfig {
    StoredConfig {
        config: SyncConfig {
            secrets: SyncSecrets::default(),
            ..config.clone()
        },
        username: config.secrets.username.clone(),
        password: config.secrets.password.clone(),
        bearer: config.secrets.bearer.clone(),
        access_key: config.secrets.access_key.clone(),
        secret_key: config.secrets.secret_key.clone(),
        client_id: config.secrets.client_id.clone(),
        client_secret: config.secrets.client_secret.clone(),
        refresh_token: config.secrets.refresh_token.clone(),
        access_token: config.secrets.access_token.clone(),
        pkce_verifier: config.secrets.pkce_verifier.clone(),
    }
}

impl StoredConfig {
    fn into_config(mut self) -> SyncConfig {
        let mut config = self.config.clone();
        config.secrets = SyncSecrets {
            username: std::mem::take(&mut self.username),
            password: std::mem::take(&mut self.password),
            bearer: std::mem::take(&mut self.bearer),
            access_key: std::mem::take(&mut self.access_key),
            secret_key: std::mem::take(&mut self.secret_key),
            client_id: std::mem::take(&mut self.client_id),
            client_secret: std::mem::take(&mut self.client_secret),
            refresh_token: std::mem::take(&mut self.refresh_token),
            access_token: std::mem::take(&mut self.access_token),
            pkce_verifier: std::mem::take(&mut self.pkce_verifier),
        };
        config
    }
}

pub(crate) fn config_path(vault_path: &Path) -> PathBuf {
    let parent = vault_path.parent().unwrap_or_else(|| Path::new("."));
    let name = vault_path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("");
    if name == "vault.keyvault" || name.is_empty() {
        parent.join(CONFIG_FILE)
    } else {
        let stem = vault_path
            .file_stem()
            .and_then(|stem| stem.to_str())
            .unwrap_or("vault");
        parent.join(format!("{stem}.sync.config"))
    }
}

pub(crate) fn write_config(
    vault_path: &Path,
    vault_key: &VaultKey,
    vault_id: &str,
    config: &SyncConfig,
) -> Result<(), Error> {
    let sealed = seal_config(vault_key, vault_id, config)?;
    write_private_atomic(&config_path(vault_path), &sealed)
}

pub(crate) fn read_config(
    vault_path: &Path,
    vault_key: &VaultKey,
    vault_id: &str,
) -> Result<SyncConfig, Error> {
    let path = config_path(vault_path);
    if !path.is_file() {
        return Ok(SyncConfig::default());
    }
    let bytes = fs::read(&path).map_err(|_| Error::Io)?;
    open_config(vault_key, vault_id, &bytes)
}

pub(crate) fn write_presync_backup(vault_path: &Path, sealed: &[u8]) -> Result<PathBuf, Error> {
    let backup = vault_path
        .parent()
        .unwrap_or_else(|| Path::new("."))
        .join(PRESYNC_BACKUP);
    write_private_atomic(&backup, sealed)?;
    Ok(backup)
}

pub(crate) fn merge_remote_into_local(
    local_sealed: &[u8],
    remote_sealed: Option<&[u8]>,
    key: &VaultKey,
    vault_path: &Path,
) -> Result<(Vec<u8>, u32), Error> {
    write_presync_backup(vault_path, local_sealed)?;
    let Some(remote_sealed) = remote_sealed else {
        return Ok((local_sealed.to_vec(), 0));
    };
    format::validate_sealed(remote_sealed)?;
    let mut local_open = format::unlock_with_key(local_sealed, key)?;
    let remote_open = format::unlock_with_key(remote_sealed, key)?;
    if local_open.body.vault_id != remote_open.body.vault_id {
        return Err(Error::VaultIdMismatch);
    }
    let merged = merge_bodies_with_base(&local_open.body, &remote_open.body, None)?;
    let conflicts = conflict_copy_count(&merged);
    local_open.body = merged;
    local_open.mark_payload_dirty();
    let sealed = format::seal(&mut local_open)?;
    Ok((sealed, conflicts))
}

pub(crate) fn sync_with_backend(
    backend: &mut dyn SyncBackend,
    local_sealed: &[u8],
    key: &VaultKey,
    vault_path: &Path,
    last_etag: &str,
) -> Result<(Vec<u8>, SyncReport), Error> {
    format::validate_sealed(local_sealed)?;
    if backend.provider_id().is_empty() {
        return Err(Error::InvalidInput);
    }
    backend.test_connection()?;
    let remote = backend.pull_remote()?;
    let remote_bytes = remote.as_ref().map(|blob| blob.bytes.as_slice());
    let remote_etag = remote
        .as_ref()
        .map(|blob| blob.etag.as_str())
        .unwrap_or(last_etag);
    let (merged, conflicts) = merge_remote_into_local(local_sealed, remote_bytes, key, vault_path)?;
    let expected = if remote_etag.is_empty() {
        None
    } else {
        Some(remote_etag)
    };
    match backend.push_remote(&merged, expected) {
        Ok(etag) => Ok((
            merged,
            SyncReport {
                conflict_count: conflicts,
                etag,
                uploaded: true,
            },
        )),
        Err(Error::SyncConflict) => {
            let again = backend.pull_remote()?;
            let (merged, conflicts) = merge_remote_into_local(
                &merged,
                again.as_ref().map(|blob| blob.bytes.as_slice()),
                key,
                vault_path,
            )?;
            let etag =
                backend.push_remote(&merged, again.as_ref().map(|blob| blob.etag.as_str()))?;
            Ok((
                merged,
                SyncReport {
                    conflict_count: conflicts,
                    etag,
                    uploaded: true,
                },
            ))
        }
        Err(error) => Err(error),
    }
}

pub(crate) fn backend_for<'a>(
    config: &'a SyncConfig,
    http: &'a dyn HttpClient,
) -> Result<Box<dyn SyncBackend + 'a>, Error> {
    match config.provider.as_str() {
        "webdav" => Ok(Box::new(WebDavBackend::new(
            http,
            &config.endpoint,
            &config.remote_path,
            &config.secrets,
            config.allow_http,
        )?)),
        "s3" => Ok(Box::new(S3Backend::new(
            http,
            &config.endpoint,
            &config.bucket,
            &config.prefix,
            &config.region,
            &config.secrets,
            config.allow_http,
        )?)),
        "gdrive" => Ok(Box::new(DriveBackend::google(
            http,
            &config.secrets.access_token,
        ))),
        "onedrive" => Ok(Box::new(DriveBackend::onedrive(
            http,
            &config.secrets.access_token,
        ))),
        "dropbox" => Ok(Box::new(DriveBackend::dropbox(
            http,
            &config.secrets.access_token,
        ))),
        "folder" => Ok(Box::new(FolderBackend::new(Path::new(
            &config.folder_path,
        ))?)),
        "icloud" => Ok(Box::new(ICloudBackend::new(
            if config.folder_path.is_empty() {
                None
            } else {
                Some(Path::new(&config.folder_path))
            },
        )?)),
        _ => Err(Error::InvalidInput),
    }
}

pub(crate) fn apply_merged_session(
    opened: &mut OpenedVault,
    merged_sealed: &[u8],
) -> Result<(), Error> {
    let remote = format::unlock_with_key(merged_sealed, &opened.key)?;
    opened.body = remote.body;
    opened.mark_payload_dirty();
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::crypto::KdfParams;
    use crate::core::passkey::{merge_passkeys, PasskeyRecord, PasskeySecret};
    use crate::core::vault::login_draft;
    use secrecy::SecretString;

    fn pw() -> SecretString {
        SecretString::from("correct horse battery staple".to_string())
    }

    fn sealed_with(title: &str) -> (OpenedVault, Vec<u8>) {
        let kdf = KdfParams::fast_for_tests().unwrap();
        let mut opened = format::create_vault(&pw(), kdf, 10).unwrap();
        opened
            .body
            .upsert(login_draft(title, "ada", "pw", "", "", None), 20)
            .unwrap();
        let sealed = format::seal(&mut opened).unwrap();
        (opened, sealed)
    }

    fn temp_vault() -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "keyvault-cloud-{}-{}",
            std::process::id(),
            now_label()
        ));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir.join("vault.keyvault")
    }

    fn now_label() -> u128 {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    }

    #[test]
    fn public_manifest_has_no_vault_plaintext() {
        let hash = sha256_hex(b"sealed");
        let bytes = encode_public_manifest(1, "device-a", 10, &hash).unwrap();
        assert!(manifest_hides_plaintext(&bytes));
        let text = String::from_utf8(bytes).unwrap();
        assert!(text.contains("device-a"));
        assert!(!text.contains("Bank"));
    }

    #[test]
    fn encrypted_config_round_trip_and_wrong_key_fails() {
        let (opened, _) = sealed_with("Bank");
        let mut config = SyncConfig {
            provider: "webdav".to_string(),
            endpoint: "https://dav.example".to_string(),
            ..SyncConfig::default()
        };
        config.secrets.password = "dav-secret".to_string();
        let sealed = seal_config(&opened.key, &opened.body.vault_id, &config).unwrap();
        assert!(!String::from_utf8_lossy(&sealed).contains("dav-secret"));
        let opened_config = open_config(&opened.key, &opened.body.vault_id, &sealed).unwrap();
        assert_eq!(opened_config.secrets.password, "dav-secret");
        let other = VaultKey::random().unwrap();
        assert!(open_config(&other, &opened.body.vault_id, &sealed).is_err());
    }

    #[test]
    fn legacy_sync_config_keeps_provider_and_tokens() {
        let (opened, _) = sealed_with("Bank");
        let legacy = br#"{
            "provider":"gdrive",
            "access_token":"old-access",
            "refresh_token":"old-refresh",
            "client_id":"client.apps.googleusercontent.com",
            "account_label":"ada@example.com"
        }"#;
        let key = derive_config_key(&opened.key).unwrap();
        let mut nonce = [0u8; NONCE_LEN];
        nonce[0] = 7;
        let sealed_body = aead_seal(&key, &nonce, legacy, opened.body.vault_id.as_bytes()).unwrap();
        let mut sealed = Vec::new();
        sealed.extend_from_slice(CONFIG_MAGIC);
        sealed.extend_from_slice(&nonce);
        sealed.extend_from_slice(&sealed_body);
        let config = open_config(&opened.key, &opened.body.vault_id, &sealed).unwrap();
        assert_eq!(config.provider, "gdrive");
        assert_eq!(config.account_label, "ada@example.com");
        assert_eq!(config.secrets.access_token, "old-access");
        assert_eq!(config.secrets.refresh_token, "old-refresh");
        assert!(config.folder_path.is_empty());
        assert_eq!(config.last_synced_ms, 0);

        let folder = br#"{
            "provider":"folder",
            "folder_path":"content://com.android.externalstorage.documents/tree/primary%3ADocuments",
            "auto_sync":true,
            "last_synced_ms":1700000000000
        }"#;
        let sealed_folder =
            aead_seal(&key, &nonce, folder, opened.body.vault_id.as_bytes()).unwrap();
        let mut sealed = Vec::new();
        sealed.extend_from_slice(CONFIG_MAGIC);
        sealed.extend_from_slice(&nonce);
        sealed.extend_from_slice(&sealed_folder);
        let config = open_config(&opened.key, &opened.body.vault_id, &sealed).unwrap();
        assert_eq!(config.provider, "folder");
        assert_eq!(
            config.folder_path,
            "content://com.android.externalstorage.documents/tree/primary%3ADocuments"
        );
        assert_eq!(config.last_synced_ms, 1_700_000_000_000);
        assert!(config.account_label.is_empty());
    }

    #[test]
    fn presync_backup_is_written_before_merge() {
        let (opened, local) = sealed_with("Local");
        let path = temp_vault();
        fs::write(&path, &local).unwrap();
        let (_, remote) = {
            let mut other = format::unlock_with_key(&local, &opened.key).unwrap();
            other
                .body
                .upsert(login_draft("Remote", "ada", "pw", "", "", None), 30)
                .unwrap();
            let sealed = format::seal(&mut other).unwrap();
            (other, sealed)
        };
        let (merged, _) =
            merge_remote_into_local(&local, Some(&remote), &opened.key, &path).unwrap();
        let backup = path.parent().unwrap().join(PRESYNC_BACKUP);
        assert_eq!(fs::read(&backup).unwrap(), local);
        let body = format::unlock_with_key(&merged, &opened.key).unwrap();
        let titles: Vec<_> = body
            .body
            .list("")
            .into_iter()
            .map(|row| row.title)
            .collect();
        assert!(titles.contains(&"Local".to_string()));
        assert!(titles.contains(&"Remote".to_string()));
        let _ = fs::remove_dir_all(path.parent().unwrap());
    }

    #[test]
    fn sigv4_signs_a_put_and_changes_with_the_secret() {
        let first = sign_sigv4(
            "PUT",
            "https://s3.example/bucket/Keyvault/vault.keyvault",
            "auto",
            "AKIA",
            "secret-one",
            b"blob",
            "20261222T000000Z",
            &[],
        )
        .unwrap();
        let second = sign_sigv4(
            "PUT",
            "https://s3.example/bucket/Keyvault/vault.keyvault",
            "auto",
            "AKIA",
            "secret-two",
            b"blob",
            "20261222T000000Z",
            &[],
        )
        .unwrap();
        let auth = |headers: &[(String, String)]| {
            headers
                .iter()
                .find(|(key, _)| key == "Authorization")
                .unwrap()
                .1
                .clone()
        };
        assert!(auth(&first).starts_with("AWS4-HMAC-SHA256 Credential=AKIA/"));
        assert_ne!(auth(&first), auth(&second));
        assert!(!auth(&first).contains("secret-one"));
    }

    #[test]
    fn etag_mismatch_does_not_overwrite_memory_http() {
        let http = MemoryHttpMut::new();
        let url = "https://dav.example/Keyvault/vault.keyvault";
        let (_, sealed) = sealed_with("One");
        http.send(HttpRequest {
            method: "PUT".to_string(),
            url: url.to_string(),
            headers: Vec::new(),
            body: sealed.clone(),
        })
        .unwrap();
        let stale = http
            .send(HttpRequest {
                method: "PUT".to_string(),
                url: url.to_string(),
                headers: vec![("If-Match".to_string(), "\"999\"".to_string())],
                body: sealed,
            })
            .unwrap();
        assert_eq!(stale.status, 412);
    }

    fn round_trip_backend(backend: &mut dyn SyncBackend, sealed: &[u8]) {
        backend.test_connection().unwrap();
        assert!(backend.pull_remote().unwrap().is_none());
        let etag = backend.push_remote(sealed, None).unwrap();
        let pulled = backend.pull_remote().unwrap().unwrap();
        assert_eq!(pulled.bytes, sealed);
        assert!(!etag.is_empty() || backend.provider_id() == "gdrive");
        format::validate_sealed(&pulled.bytes).unwrap();
    }

    #[test]
    fn webdav_s3_drive_onedrive_dropbox_round_trip_on_mock_http() {
        let (_, sealed) = sealed_with("Cloud");
        let http = MemoryHttpMut::new();
        let mut secrets = SyncSecrets::default();
        secrets.username = "ada".to_string();
        secrets.password = "pw".to_string();
        let mut webdav =
            WebDavBackend::new(&http, "https://dav.example", "Keyvault", &secrets, false).unwrap();
        round_trip_backend(&mut webdav, &sealed);

        secrets.access_key = "AKIA".to_string();
        secrets.secret_key = "secret".to_string();
        let mut s3 = S3Backend::new(
            &http,
            "https://s3.example",
            "bucket",
            "Keyvault/",
            "auto",
            &secrets,
            false,
        )
        .unwrap();
        round_trip_backend(&mut s3, &sealed);

        secrets.access_token = "token".to_string();
        let mut drive = DriveBackend::google(&http, "token");
        round_trip_backend(&mut drive, &sealed);
        let mut onedrive = DriveBackend::onedrive(&http, "token");
        round_trip_backend(&mut onedrive, &sealed);
        let mut dropbox = DriveBackend::dropbox(&http, "token");
        round_trip_backend(&mut dropbox, &sealed);
    }

    #[test]
    fn folder_backend_rejects_android_content_uris() {
        assert!(matches!(
            FolderBackend::new(Path::new(
                "content://com.android.externalstorage.documents/tree/primary%3ADocuments"
            )),
            Err(Error::InvalidInput)
        ));
    }

    #[test]
    fn folder_and_icloud_backends_share_the_merge_engine() {
        let (opened, sealed) = sealed_with("Folder");
        let dir = std::env::temp_dir().join(format!("keyvault-folder-cloud-{}", now_label()));
        fs::create_dir_all(&dir).unwrap();
        let mut folder = FolderBackend::new(&dir).unwrap();
        round_trip_backend(&mut folder, &sealed);

        let mut icloud = ICloudBackend::new(Some(&dir)).unwrap();
        if icloud_supported() {
            icloud.test_connection().unwrap();
        } else {
            assert_eq!(icloud.test_connection(), Err(Error::AppleOnly));
        }

        let path = dir.join("vault.keyvault");
        fs::write(&path, &sealed).unwrap();
        let mut remote_open = format::unlock_with_key(&sealed, &opened.key).unwrap();
        remote_open
            .body
            .upsert(login_draft("Other", "ada", "pw", "", "", None), 40)
            .unwrap();
        let remote = format::seal(&mut remote_open).unwrap();
        folder.push_remote(&remote, None).unwrap();
        let (merged, report) =
            sync_with_backend(&mut folder, &sealed, &opened.key, &path, "").unwrap();
        assert!(report.uploaded);
        let body = format::unlock_with_key(&merged, &opened.key).unwrap();
        assert_eq!(body.body.list("").len(), 2);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn http_without_opt_in_is_rejected() {
        let http = MemoryHttpMut::new();
        let secrets = SyncSecrets::default();
        assert!(matches!(
            WebDavBackend::new(&http, "http://dav.example", "Keyvault", &secrets, false),
            Err(Error::InsecureHttp)
        ));
        assert!(
            WebDavBackend::new(&http, "http://dav.example", "Keyvault", &secrets, true).is_ok()
        );
    }

    #[test]
    fn pkce_challenge_is_s256_and_oauth_urls_are_https() {
        let (verifier, challenge) = pkce_pair().unwrap();
        assert!(verifier.len() >= 32);
        assert_eq!(
            challenge,
            URL_SAFE_NO_PAD.encode(Sha256::digest(verifier.as_bytes()))
        );
        let google_redirect =
            "com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v:/oauth2redirect";
        let google = oauth_authorize_url(
            "gdrive",
            "753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v.apps.googleusercontent.com",
            google_redirect,
            &challenge,
        )
        .unwrap();
        assert!(google.starts_with("https://accounts.google.com/o/oauth2/v2/auth?"));
        assert!(google.contains("response_type=code"));
        assert!(google.contains(
            "client_id=753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v.apps.googleusercontent.com"
        ));
        assert!(google.contains(
            "redirect_uri=com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v%3A%2Foauth2redirect"
        ));
        assert!(google.contains("code_challenge_method=S256"));
        assert!(google.contains("scope=https%3A%2F%2Fwww.googleapis.com%2Fauth%2Fdrive.appdata"));
        assert!(google.contains("access_type=offline"));
        assert!(google.contains("prompt=consent"));
        assert!(!google.contains(":/oauth2redirect") || google.contains("%3A%2Foauth2redirect"));
        assert!(
            oauth_authorize_url("onedrive", "client", "http://127.0.0.1/oauth", &challenge)
                .unwrap()
                .contains("login.microsoftonline.com")
        );
        let dropbox = oauth_authorize_url(
            "dropbox",
            "l68dou7uv210geg",
            "app.keyvault.keyvault://oauth/callback",
            &challenge,
        )
        .unwrap();
        assert!(dropbox.starts_with("https://www.dropbox.com/oauth2/authorize?"));
        assert!(dropbox.contains("response_type=code"));
        assert!(dropbox.contains("client_id=l68dou7uv210geg"));
        assert!(dropbox.contains("redirect_uri=app.keyvault.keyvault%3A%2F%2Foauth%2Fcallback"));
        assert!(!dropbox.contains("oauth%2Fcallback%2F"));
        assert!(dropbox.contains("token_access_type=offline"));
        assert!(dropbox.contains("code_challenge_method=S256"));
    }

    struct RecordingHttp {
        body: std::cell::RefCell<Vec<u8>>,
    }

    impl HttpClient for RecordingHttp {
        fn send(&self, request: HttpRequest) -> Result<HttpResponse, Error> {
            *self.body.borrow_mut() = request.body;
            Ok(HttpResponse {
                status: 200,
                headers: Vec::new(),
                body: br#"{"access_token":"tok","refresh_token":"ref"}"#.to_vec(),
            })
        }
    }

    #[test]
    fn oauth_token_exchange_sends_the_same_redirect_uri() {
        let google_redirect =
            "com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v:/oauth2redirect";
        let google_http = RecordingHttp {
            body: std::cell::RefCell::new(Vec::new()),
        };
        exchange_oauth_code(
            &google_http,
            "gdrive",
            "753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v.apps.googleusercontent.com",
            google_redirect,
            "code",
            "verifier",
        )
        .unwrap();
        let google_body = String::from_utf8(google_http.body.borrow().clone()).unwrap();
        assert!(google_body.contains(
            "redirect_uri=com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v%3A%2Foauth2redirect"
        ));

        let dropbox_http = RecordingHttp {
            body: std::cell::RefCell::new(Vec::new()),
        };
        exchange_oauth_code(
            &dropbox_http,
            "dropbox",
            "l68dou7uv210geg",
            "app.keyvault.keyvault://oauth/callback",
            "code",
            "verifier",
        )
        .unwrap();
        let dropbox_body = String::from_utf8(dropbox_http.body.borrow().clone()).unwrap();
        assert!(
            dropbox_body.contains("redirect_uri=app.keyvault.keyvault%3A%2F%2Foauth%2Fcallback")
        );
        assert!(!dropbox_body.contains("oauth%2Fcallback%2F"));
    }

    #[test]
    fn passkey_tombstone_and_conflict_copy_survive_merge() {
        let live = sample_passkey("cred-1", 2, 20, false);
        let mut edited = live.clone();
        edited.user_name = "other".to_string();
        edited.modified_ms = 30;
        let merged = merge_passkeys(std::slice::from_ref(&live), &[edited]);
        assert!(merged.iter().any(|row| row.credential_id == "cred-1"));
        assert!(merged.iter().any(|row| row.conflict_copy));

        let mut deleted = live.clone();
        deleted.deleted = true;
        deleted.revision = 3;
        deleted.modified_ms = 40;
        deleted.private_key = PasskeySecret::new(Vec::new());
        let merged = merge_passkeys(&[live], &[deleted]);
        assert!(merged
            .iter()
            .any(|row| row.credential_id == "cred-1" && row.deleted));
    }

    fn sample_passkey(id: &str, revision: u64, modified_ms: i64, deleted: bool) -> PasskeyRecord {
        PasskeyRecord {
            credential_id: id.to_string(),
            rp_id: "example.com".to_string(),
            rp_name: "Example".to_string(),
            user_handle: "user".to_string(),
            user_name: "ada".to_string(),
            user_display_name: "Ada".to_string(),
            algorithm: "es256".to_string(),
            private_key: PasskeySecret::new(vec![1, 2, 3, 4]),
            sign_count: 1,
            discoverable: true,
            backup_eligible: true,
            backup_state: true,
            created_at: 1,
            last_used_at: None,
            linked_item_id: None,
            deleted,
            revision,
            modified_ms,
            conflict_copy: false,
            conflict_of: None,
        }
    }
}
