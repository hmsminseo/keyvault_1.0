//! Desktop native-messaging bridge.
//!
//! The unlocked vault stays in this process. `keyvault-nmh` talks to it over a
//! user-only IPC channel. A locked vault answers `{ "status": "locked" }` and
//! never returns a username, password, or one-time code.

use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::thread;
use std::time::Duration;

use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use subtle::ConstantTimeEq;

use crate::core::autofill::{self, SaveRequest};
use crate::core::format::now_ms;
use crate::core::session;
use crate::core::totp;
use crate::core::vault::ItemQuery;

const MAX_FRAME: u32 = 1024 * 1024;
const HOST_NAME: &str = "app.keyvault.nmh";

static IPC_STARTED: AtomicBool = AtomicBool::new(false);
static IPC_STOP: AtomicBool = AtomicBool::new(false);
static LOCK_REQUESTED: AtomicBool = AtomicBool::new(false);
static IPC_TOKEN: Mutex<String> = Mutex::new(String::new());

#[derive(Debug, Deserialize)]
struct BridgeRequest {
    #[serde(default)]
    token: String,
    #[serde(default)]
    action: String,
    #[serde(default)]
    origin: String,
    #[serde(default)]
    query: String,
    #[serde(default)]
    id: String,
    #[serde(default)]
    title: String,
    #[serde(default)]
    username: String,
    #[serde(default)]
    password: String,
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct IpcEndpoint {
    pub token: String,
    #[serde(default)]
    pub socket: String,
    #[serde(default)]
    pub port: u16,
}

/// Chrome, Edge, Brave, Chromium, and Firefox native-messaging frame.
pub fn write_native_frame(writer: &mut impl Write, payload: &[u8]) -> std::io::Result<()> {
    let len = u32::try_from(payload.len()).unwrap_or(u32::MAX);
    writer.write_all(&len.to_le_bytes())?;
    writer.write_all(payload)?;
    writer.flush()
}

pub fn read_native_frame(reader: &mut impl Read) -> std::io::Result<Vec<u8>> {
    let mut len_buf = [0u8; 4];
    reader.read_exact(&mut len_buf)?;
    let len = u32::from_le_bytes(len_buf);
    if len == 0 || len > MAX_FRAME {
        return Err(std::io::Error::new(
            std::io::ErrorKind::InvalidData,
            "native message length",
        ));
    }
    let mut payload = vec![0u8; len as usize];
    reader.read_exact(&mut payload)?;
    Ok(payload)
}

pub fn tokens_match(expected: &str, given: &str) -> bool {
    if expected.is_empty() || given.is_empty() || expected.len() != given.len() {
        return false;
    }
    expected.as_bytes().ct_eq(given.as_bytes()).into()
}

/// Strict origin match: same registrable domain (eTLD+1). Look-alike hosts fail.
pub fn origins_match(page_origin: &str, saved_url: &str) -> bool {
    let page_host = host_from_origin(page_origin);
    let saved_host = autofill::host_of(saved_url);
    match (
        autofill::registrable_domain(&page_host),
        autofill::registrable_domain(&saved_host),
    ) {
        (Some(page), Some(saved)) => page == saved,
        _ => false,
    }
}

pub fn host_from_origin(origin: &str) -> String {
    let trimmed = origin.trim();
    if trimmed.is_empty() {
        return String::new();
    }
    autofill::host_of(trimmed)
}

pub fn locked_response() -> Value {
    json!({ "status": "locked" })
}

pub fn runtime_dir() -> PathBuf {
    if let Ok(dir) = std::env::var("KEYVAULT_IPC_DIR") {
        return PathBuf::from(dir);
    }
    #[cfg(windows)]
    {
        let base = std::env::var("LOCALAPPDATA").unwrap_or_else(|_| ".".to_string());
        return PathBuf::from(base).join("Keyvault");
    }
    #[cfg(not(windows))]
    {
        if let Ok(dir) = std::env::var("XDG_RUNTIME_DIR") {
            return PathBuf::from(dir).join("keyvault");
        }
        let uid = unix_uid();
        std::env::temp_dir().join(format!("keyvault-{uid}"))
    }
}

#[cfg(unix)]
fn unix_uid() -> u32 {
    std::fs::read_to_string("/proc/self/status")
        .ok()
        .and_then(|text| {
            text.lines().find_map(|line| {
                line.strip_prefix("Uid:")
                    .and_then(|rest| rest.split_whitespace().next())
                    .and_then(|uid| uid.parse().ok())
            })
        })
        .unwrap_or(0)
}

#[cfg(not(unix))]
fn unix_uid() -> u32 {
    0
}

pub fn endpoint_path() -> PathBuf {
    runtime_dir().join("ipc.json")
}

pub fn pairing_path() -> PathBuf {
    runtime_dir().join("pairing.json")
}

pub fn prefs_path() -> PathBuf {
    runtime_dir().join("prefs.json")
}

fn pairing_enabled() -> bool {
    let Ok(bytes) = fs::read(pairing_path()) else {
        return true;
    };
    serde_json::from_slice::<Value>(&bytes)
        .ok()
        .and_then(|value| value.get("enabled").and_then(Value::as_bool))
        .unwrap_or(true)
}

fn auto_copy_totp() -> bool {
    let Ok(bytes) = fs::read(prefs_path()) else {
        return false;
    };
    serde_json::from_slice::<Value>(&bytes)
        .ok()
        .and_then(|value| value.get("auto_copy_totp").and_then(Value::as_bool))
        .unwrap_or(false)
}

fn write_private(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
        restrict_dir(parent)?;
    }
    fs::write(path, bytes)?;
    restrict_file(path)
}

fn restrict_dir(path: &Path) -> std::io::Result<()> {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(path, fs::Permissions::from_mode(0o700))?;
    }
    let _ = path;
    Ok(())
}

fn restrict_file(path: &Path) -> std::io::Result<()> {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(path, fs::Permissions::from_mode(0o600))?;
    }
    let _ = path;
    Ok(())
}

fn random_token() -> String {
    let mut bytes = [0u8; 32];
    let _ = crate::core::crypto::fill_random(&mut bytes);
    base64::Engine::encode(&base64::engine::general_purpose::URL_SAFE_NO_PAD, bytes)
}

/// Start the IPC listener after a vault unlocks. No-op on Android and in tests
/// unless `KEYVAULT_IPC_DIR` is set.
pub fn on_session_opened() {
    if cfg!(target_os = "android") {
        return;
    }
    if cfg!(test) && std::env::var("KEYVAULT_IPC_DIR").is_err() {
        return;
    }
    ensure_ipc_started();
}

pub fn on_session_locked() {
    if session::active_session().is_none() {
        // Keep the listener so a later unlock can reuse the token. Secrets are
        // already wiped with the session.
    }
}

pub fn take_lock_request() -> bool {
    LOCK_REQUESTED.swap(false, Ordering::SeqCst)
}

pub fn ensure_ipc_started() {
    if IPC_STARTED.swap(true, Ordering::SeqCst) {
        return;
    }
    IPC_STOP.store(false, Ordering::SeqCst);
    let token = random_token();
    if let Ok(mut slot) = IPC_TOKEN.lock() {
        *slot = token.clone();
    }
    let dir = runtime_dir();
    let _ = fs::create_dir_all(&dir);
    let _ = restrict_dir(&dir);
    thread::Builder::new()
        .name("keyvault-ipc".into())
        .spawn(move || ipc_thread(token))
        .ok();
}

fn ipc_thread(token: String) {
    #[cfg(unix)]
    {
        ipc_unix(token);
    }
    #[cfg(not(unix))]
    {
        ipc_loopback(token);
    }
}

#[cfg(unix)]
fn ipc_unix(token: String) {
    use std::os::unix::net::UnixListener;
    let socket = runtime_dir().join("ipc.sock");
    let _ = fs::remove_file(&socket);
    let listener = match UnixListener::bind(&socket) {
        Ok(listener) => listener,
        Err(_) => {
            IPC_STARTED.store(false, Ordering::SeqCst);
            return;
        }
    };
    let _ = restrict_file(&socket);
    let endpoint = IpcEndpoint {
        token: token.clone(),
        socket: socket.to_string_lossy().into_owned(),
        port: 0,
    };
    let _ = write_private(
        &endpoint_path(),
        serde_json::to_vec(&endpoint).unwrap_or_default().as_slice(),
    );
    let _ = listener.set_nonblocking(true);
    while !IPC_STOP.load(Ordering::SeqCst) {
        match listener.accept() {
            Ok((mut stream, _)) => {
                let _ = stream.set_nonblocking(false);
                let _ = stream.set_read_timeout(Some(Duration::from_secs(5)));
                let _ = stream.set_write_timeout(Some(Duration::from_secs(5)));
                if let Ok(payload) = read_native_frame(&mut stream) {
                    let reply = handle_ipc_payload(&payload, &token);
                    let _ = write_native_frame(&mut stream, reply.as_bytes());
                }
            }
            Err(error) if error.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(40));
            }
            Err(_) => thread::sleep(Duration::from_millis(40)),
        }
    }
}

#[cfg(not(unix))]
fn ipc_loopback(token: String) {
    use std::net::TcpListener;
    let listener = match TcpListener::bind("127.0.0.1:0") {
        Ok(listener) => listener,
        Err(_) => {
            IPC_STARTED.store(false, Ordering::SeqCst);
            return;
        }
    };
    let port = listener.local_addr().map(|addr| addr.port()).unwrap_or(0);
    let endpoint = IpcEndpoint {
        token: token.clone(),
        socket: String::new(),
        port,
    };
    let _ = write_private(
        &endpoint_path(),
        serde_json::to_vec(&endpoint).unwrap_or_default().as_slice(),
    );
    let _ = listener.set_nonblocking(true);
    while !IPC_STOP.load(Ordering::SeqCst) {
        match listener.accept() {
            Ok((mut stream, addr)) => {
                if !addr.ip().is_loopback() {
                    continue;
                }
                let _ = stream.set_nonblocking(false);
                let _ = stream.set_read_timeout(Some(Duration::from_secs(5)));
                if let Ok(payload) = read_native_frame(&mut stream) {
                    let reply = handle_ipc_payload(&payload, &token);
                    let _ = write_native_frame(&mut stream, reply.as_bytes());
                }
            }
            Err(error) if error.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(40));
            }
            Err(_) => thread::sleep(Duration::from_millis(40)),
        }
    }
}

pub fn handle_ipc_payload(payload: &[u8], expected_token: &str) -> String {
    let parsed: BridgeRequest = match serde_json::from_slice(payload) {
        Ok(value) => value,
        Err(_) => return json!({ "status": "error", "error": "invalid_json" }).to_string(),
    };
    if !tokens_match(expected_token, &parsed.token) {
        return json!({ "status": "error", "error": "unauthorized" }).to_string();
    }
    dispatch(&parsed).to_string()
}

fn dispatch(request: &BridgeRequest) -> Value {
    if !pairing_enabled() {
        return locked_response();
    }
    let session_id = session::active_session();
    match request.action.as_str() {
        "status" => match session_id {
            Some(id) => {
                let vault_name = session::session_path(id)
                    .ok()
                    .and_then(|path| crate::core::registry::active(&path).ok())
                    .map(|record| record.name)
                    .unwrap_or_else(|| "Personal".to_string());
                json!({
                    "status": "unlocked",
                    "auto_copy_totp": auto_copy_totp(),
                    "vault_name": vault_name,
                })
            }
            None => locked_response(),
        },
        "lock" => {
            if let Some(id) = session_id {
                session::lock_session(id);
                LOCK_REQUESTED.store(true, Ordering::SeqCst);
            }
            locked_response()
        }
        _ if session_id.is_none() => locked_response(),
        "match_origin" => match_origin(session_id.unwrap(), &request.origin),
        "search" => search_logins(session_id.unwrap(), &request.query),
        "fill" => fill_login(session_id.unwrap(), &request.id, &request.origin),
        "get_totp" => get_totp(session_id.unwrap(), &request.id, &request.origin),
        "save_or_update_login" => save_or_update(session_id.unwrap(), request),
        _ => json!({ "status": "error", "error": "unknown_action" }),
    }
}

fn match_origin(session_id: u64, origin: &str) -> Value {
    let host = host_from_origin(origin);
    if host.is_empty() || autofill::registrable_domain(&host).is_none() {
        return json!({ "status": "ok", "logins": [] });
    }
    match session::lookup_autofill(session_id, "", "", &host) {
        Ok(hit) => {
            let mut logins = Vec::new();
            for (index, id) in hit.ids.iter().enumerate() {
                let item = session::get_item(session_id, id).ok();
                let url = item
                    .as_ref()
                    .map(|item| item.value("url").to_string())
                    .unwrap_or_default();
                if !url.is_empty() && !origins_match(origin, &url) {
                    continue;
                }
                logins.push(json!({
                    "id": id,
                    "title": hit.titles.get(index).cloned().unwrap_or_default(),
                    "username": hit.usernames.get(index).cloned().unwrap_or_default(),
                    "has_totp": item.as_ref().map(|item| !item.value("totp").is_empty()).unwrap_or(false),
                }));
            }
            json!({ "status": "ok", "logins": logins })
        }
        Err(_) => locked_response(),
    }
}

fn search_logins(session_id: u64, query: &str) -> Value {
    let rows = session::list_items(
        session_id,
        &ItemQuery {
            text: query.to_string(),
            favorites_only: false,
            category: Some("login".to_string()),
            tag: None,
            smart: None,
            now_ms: 0,
        },
    );
    match rows {
        Ok(rows) => {
            let logins: Vec<Value> = rows
                .into_iter()
                .map(|row| {
                    json!({
                        "id": row.id,
                        "title": row.title,
                        "username": row.subtitle,
                        "has_totp": row.has_totp,
                    })
                })
                .collect();
            json!({ "status": "ok", "logins": logins })
        }
        Err(_) => locked_response(),
    }
}

fn fill_login(session_id: u64, id: &str, origin: &str) -> Value {
    let Ok(item) = session::get_item(session_id, id) else {
        return json!({ "status": "error", "error": "not_found" });
    };
    if item.category != "login" {
        return json!({ "status": "error", "error": "not_found" });
    }
    if !origin.is_empty() && !origins_match(origin, item.value("url")) {
        return json!({ "status": "error", "error": "origin_mismatch" });
    }
    match session::autofill_secret(session_id, id) {
        Ok(secret) => json!({
            "status": "ok",
            "id": id,
            "username": secret.username,
            "password": secret.password,
            "has_totp": !item.value("totp").is_empty(),
            "auto_copy_totp": auto_copy_totp(),
        }),
        Err(_) => locked_response(),
    }
}

fn get_totp(session_id: u64, id: &str, origin: &str) -> Value {
    let Ok(item) = session::get_item(session_id, id) else {
        return json!({ "status": "error", "error": "not_found" });
    };
    if !origin.is_empty()
        && !item.value("url").is_empty()
        && !origins_match(origin, item.value("url"))
    {
        return json!({ "status": "error", "error": "origin_mismatch" });
    }
    let secret = item.value("totp");
    if secret.is_empty() {
        return json!({ "status": "error", "error": "no_totp" });
    }
    match totp::totp_code(secret, now_ms() / 1000) {
        Ok(code) => json!({
            "status": "ok",
            "code": code.code,
            "period": code.period,
            "seconds_remaining": code.seconds_remaining,
        }),
        Err(_) => json!({ "status": "error", "error": "totp_invalid" }),
    }
}

fn save_or_update(session_id: u64, request: &BridgeRequest) -> Value {
    let host = host_from_origin(&request.origin);
    if host.is_empty() || request.password.is_empty() {
        return json!({ "status": "error", "error": "invalid_input" });
    }
    let save = SaveRequest {
        package: String::new(),
        cert_sha256: String::new(),
        host: host.clone(),
        username: request.username.clone(),
    };
    let title = if request.title.trim().is_empty() {
        host
    } else {
        request.title.clone()
    };
    match session::commit_autofill_save(
        session_id,
        save,
        &title,
        request.password.clone(),
        now_ms(),
    ) {
        Ok(saved) => json!({
            "status": "ok",
            "id": saved.id,
            "updated": saved.updated,
        }),
        Err(_) => json!({ "status": "error", "error": "save_failed" }),
    }
}

/// Native-messaging host loop. Reads frames from stdin and writes replies to stdout.
pub fn run_native_host() {
    let stdin = std::io::stdin();
    let stdout = std::io::stdout();
    let mut reader = stdin.lock();
    let mut writer = stdout.lock();
    while let Ok(payload) = read_native_frame(&mut reader) {
        let reply = forward_to_desktop(&payload);
        if write_native_frame(&mut writer, reply.as_bytes()).is_err() {
            break;
        }
    }
}

fn forward_to_desktop(payload: &[u8]) -> String {
    let mut request: Value = serde_json::from_slice(payload).unwrap_or_else(|_| json!({}));
    let endpoint = match read_endpoint() {
        Some(endpoint) => endpoint,
        None => return locked_response().to_string(),
    };
    if let Some(object) = request.as_object_mut() {
        object.insert("token".into(), Value::String(endpoint.token.clone()));
    }
    let bytes = serde_json::to_vec(&request).unwrap_or_else(|_| b"{}".to_vec());
    match ipc_roundtrip(&endpoint, &bytes) {
        Ok(reply) => String::from_utf8(reply).unwrap_or_else(|_| locked_response().to_string()),
        Err(_) => locked_response().to_string(),
    }
}

fn read_endpoint() -> Option<IpcEndpoint> {
    let bytes = fs::read(endpoint_path()).ok()?;
    serde_json::from_slice(&bytes).ok()
}

fn ipc_roundtrip(endpoint: &IpcEndpoint, payload: &[u8]) -> std::io::Result<Vec<u8>> {
    #[cfg(unix)]
    {
        use std::os::unix::net::UnixStream;
        let mut stream = UnixStream::connect(&endpoint.socket)?;
        stream.set_read_timeout(Some(Duration::from_secs(5)))?;
        stream.set_write_timeout(Some(Duration::from_secs(5)))?;
        write_native_frame(&mut stream, payload)?;
        read_native_frame(&mut stream)
    }
    #[cfg(not(unix))]
    {
        use std::net::TcpStream;
        let mut stream = TcpStream::connect(("127.0.0.1", endpoint.port))?;
        stream.set_read_timeout(Some(Duration::from_secs(5)))?;
        stream.set_write_timeout(Some(Duration::from_secs(5)))?;
        write_native_frame(&mut stream, payload)?;
        read_native_frame(&mut stream)
    }
}

pub fn host_name() -> &'static str {
    HOST_NAME
}

/// Paths for Native Messaging host manifests on this OS.
pub fn native_manifest_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    #[cfg(target_os = "linux")]
    {
        if let Some(home) = home_dir() {
            dirs.push(home.join(".config/google-chrome/NativeMessagingHosts"));
            dirs.push(home.join(".config/chromium/NativeMessagingHosts"));
            dirs.push(home.join(".config/microsoft-edge/NativeMessagingHosts"));
            dirs.push(home.join(".config/BraveSoftware/Brave-Browser/NativeMessagingHosts"));
            dirs.push(home.join(".mozilla/native-messaging-hosts"));
        }
    }
    #[cfg(target_os = "macos")]
    {
        if let Some(home) = home_dir() {
            dirs.push(home.join("Library/Application Support/Google/Chrome/NativeMessagingHosts"));
            dirs.push(home.join("Library/Application Support/Chromium/NativeMessagingHosts"));
            dirs.push(home.join("Library/Application Support/Microsoft Edge/NativeMessagingHosts"));
            dirs.push(home.join(
                "Library/Application Support/BraveSoftware/Brave-Browser/NativeMessagingHosts",
            ));
            dirs.push(home.join("Library/Application Support/Mozilla/NativeMessagingHosts"));
        }
    }
    #[cfg(windows)]
    {
        if let Some(home) = home_dir() {
            dirs.push(home.join("AppData/Local/Keyvault/NativeMessagingHosts"));
        }
    }
    dirs
}

fn home_dir() -> Option<PathBuf> {
    std::env::var_os("HOME")
        .or_else(|| std::env::var_os("USERPROFILE"))
        .map(PathBuf::from)
}

pub fn chrome_manifest(nmh_path: &str, extension_ids: &[String]) -> Value {
    json!({
        "name": HOST_NAME,
        "description": "Keyvault desktop native messaging host",
        "path": nmh_path,
        "type": "stdio",
        "allowed_origins": extension_ids.iter().map(|id| format!("chrome-extension://{id}/")).collect::<Vec<_>>(),
    })
}

pub fn firefox_manifest(nmh_path: &str) -> Value {
    json!({
        "name": HOST_NAME,
        "description": "Keyvault desktop native messaging host",
        "path": nmh_path,
        "type": "stdio",
        "allowed_extensions": ["keyvault@keyvault"],
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::crypto::KdfParams;
    use crate::core::session;
    use crate::core::testutil::Scratch;
    use crate::core::vault::{Field, ItemDraft};
    use secrecy::SecretString;
    use std::io::Cursor;

    #[test]
    fn native_framing_round_trip() {
        let payload = br#"{"action":"status"}"#;
        let mut buf = Vec::new();
        write_native_frame(&mut buf, payload).unwrap();
        assert_eq!(&buf[..4], &(payload.len() as u32).to_le_bytes());
        let mut cursor = Cursor::new(buf);
        let read = read_native_frame(&mut cursor).unwrap();
        assert_eq!(read, payload);
    }

    #[test]
    fn native_framing_rejects_oversize() {
        let mut buf = (MAX_FRAME + 1).to_le_bytes().to_vec();
        buf.extend_from_slice(&[0u8; 8]);
        let mut cursor = Cursor::new(buf);
        assert!(read_native_frame(&mut cursor).is_err());
    }

    #[test]
    fn origin_matching_uses_registrable_domain_and_rejects_lookalikes() {
        assert!(origins_match(
            "https://login.example.com/path",
            "https://example.com"
        ));
        assert!(origins_match(
            "https://shop.example.co.uk",
            "https://www.example.co.uk/login"
        ));
        assert!(!origins_match(
            "https://example.com.evil.test",
            "https://example.com"
        ));
        assert!(!origins_match(
            "https://evil-example.com",
            "https://example.com"
        ));
        assert!(!origins_match("https://example.org", "https://example.com"));
    }

    #[test]
    fn ipc_auth_token_is_required() {
        let denied = handle_ipc_payload(
            br#"{"token":"nope","action":"status"}"#,
            "expected-token-value-32bytes!!",
        );
        let value: Value = serde_json::from_str(&denied).unwrap();
        assert_eq!(value["status"], "error");
        assert_eq!(value["error"], "unauthorized");
        assert!(tokens_match("abc", "abc"));
        assert!(!tokens_match("abc", "abd"));
        assert!(!tokens_match("abc", "ab"));
    }

    static TEST_IPC_LOCK: Mutex<()> = Mutex::new(());

    #[test]
    fn locked_vault_returns_no_secrets() {
        let _guard = TEST_IPC_LOCK
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        let dir = std::env::temp_dir().join(format!("kv-ipc-{}", std::process::id()));
        let _ = fs::create_dir_all(&dir);
        std::env::set_var("KEYVAULT_IPC_DIR", &dir);
        while let Some(id) = session::active_session() {
            session::lock_session(id);
        }
        let token = "session-token-for-locked-vault-test";
        let reply = handle_ipc_payload(
            format!(
                r#"{{"token":"{token}","action":"match_origin","origin":"https://example.com"}}"#
            )
            .as_bytes(),
            token,
        );
        let value: Value = serde_json::from_str(&reply).unwrap();
        assert_eq!(value["status"], "locked");
        assert!(value.get("logins").is_none());
        assert!(value.get("password").is_none());
        let fill = handle_ipc_payload(
            format!(
                r#"{{"token":"{token}","action":"fill","id":"x","origin":"https://example.com"}}"#
            )
            .as_bytes(),
            token,
        );
        let fill_value: Value = serde_json::from_str(&fill).unwrap();
        assert_eq!(fill_value["status"], "locked");
        assert!(fill_value.get("password").is_none());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn unlocked_match_origin_and_fill_stay_on_etld() {
        let scratch = Scratch::new();
        let path = scratch.vault();
        let id = session::create_with_kdf(
            &path,
            SecretString::from("correct horse battery staple".to_string()),
            KdfParams::fast_for_tests().unwrap(),
            1_000,
        )
        .unwrap();
        session::save_item(
            id,
            ItemDraft {
                id: None,
                category: "login".into(),
                favorite: false,
                tags: vec![],
                audit_excluded: false,
                expires_at: None,
                travel_safe: false,
                custom_icon: None,
                custom_fields: Vec::new(),
                fields: vec![
                    Field {
                        key: "title".into(),
                        value: "Example".into(),
                        sensitive: false,
                    },
                    Field {
                        key: "username".into(),
                        value: "ada".into(),
                        sensitive: false,
                    },
                    Field {
                        key: "password".into(),
                        value: "secret-password".into(),
                        sensitive: true,
                    },
                    Field {
                        key: "url".into(),
                        value: "https://login.example.com".into(),
                        sensitive: false,
                    },
                    Field {
                        key: "totp".into(),
                        value: "JBSWY3DPEHPK3PXP".into(),
                        sensitive: true,
                    },
                ],
            },
            2_000,
        )
        .unwrap();
        let token = "session-token-for-unlocked-vault-test";
        let matched = handle_ipc_payload(
            format!(
                r#"{{"token":"{token}","action":"match_origin","origin":"https://www.example.com/login"}}"#
            )
            .as_bytes(),
            token,
        );
        let value: Value = serde_json::from_str(&matched).unwrap();
        assert_eq!(value["status"], "ok");
        assert_eq!(value["logins"][0]["username"], "ada");
        assert!(value["logins"][0].get("password").is_none());
        let item_id = value["logins"][0]["id"].as_str().unwrap().to_string();
        let phish = handle_ipc_payload(
            format!(
                r#"{{"token":"{token}","action":"match_origin","origin":"https://example.com.evil.test"}}"#
            )
            .as_bytes(),
            token,
        );
        let phish_value: Value = serde_json::from_str(&phish).unwrap();
        assert_eq!(phish_value["logins"].as_array().unwrap().len(), 0);
        let filled = handle_ipc_payload(
            format!(
                r#"{{"token":"{token}","action":"fill","id":"{item_id}","origin":"https://example.com"}}"#
            )
            .as_bytes(),
            token,
        );
        let fill_value: Value = serde_json::from_str(&filled).unwrap();
        assert_eq!(fill_value["password"], "secret-password");
        session::lock_session(id);
    }

    #[test]
    fn ipc_round_trip_over_user_socket() {
        let _guard = TEST_IPC_LOCK
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        let dir =
            std::env::temp_dir().join(format!("kv-ipc-rt-{}-{}", std::process::id(), now_ms()));
        let _ = fs::create_dir_all(&dir);
        std::env::set_var("KEYVAULT_IPC_DIR", &dir);
        IPC_STOP.store(true, Ordering::SeqCst);
        thread::sleep(Duration::from_millis(60));
        IPC_STARTED.store(false, Ordering::SeqCst);
        IPC_STOP.store(false, Ordering::SeqCst);
        ensure_ipc_started();
        let mut endpoint = None;
        for _ in 0..50 {
            if let Some(found) = read_endpoint() {
                endpoint = Some(found);
                break;
            }
            thread::sleep(Duration::from_millis(20));
        }
        let endpoint = endpoint.expect("endpoint");
        let payload = format!(r#"{{"token":"{}","action":"status"}}"#, endpoint.token);
        let reply = ipc_roundtrip(&endpoint, payload.as_bytes()).unwrap();
        let value: Value = serde_json::from_slice(&reply).unwrap();
        assert!(value["status"] == "locked" || value["status"] == "unlocked");
        let bad = r#"{"token":"wrong-token","action":"status"}"#.to_string();
        let denied = ipc_roundtrip(&endpoint, bad.as_bytes()).unwrap();
        let denied_value: Value = serde_json::from_slice(&denied).unwrap();
        assert_eq!(denied_value["error"], "unauthorized");
        IPC_STOP.store(true, Ordering::SeqCst);
        let _ = fs::remove_dir_all(&dir);
    }
}
