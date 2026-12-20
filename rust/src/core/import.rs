//! Import logins from other password managers. Parsing, duplicate
//! detection, and the preview stay here. Dart only shows the counts.

use zeroize::Zeroize;

use super::autofill;
use super::csv::{self, MAX_FIELD_CHARS};
use super::error::Error;
use super::vault::{blank_fields, Field, ItemDraft, VaultBody};

pub(crate) const MAX_FILE_BYTES: usize = 8 * 1024 * 1024;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum ImportSource {
    Chrome,
    Bitwarden,
    Enpass,
    OnePassword,
}

impl ImportSource {
    pub(crate) fn parse(name: &str) -> Result<Self, Error> {
        match name {
            "chrome" => Ok(Self::Chrome),
            "bitwarden" => Ok(Self::Bitwarden),
            "enpass" => Ok(Self::Enpass),
            "onepassword" => Ok(Self::OnePassword),
            _ => Err(Error::InvalidInput),
        }
    }

    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Self::Chrome => "chrome",
            Self::Bitwarden => "bitwarden",
            Self::Enpass => "enpass",
            Self::OnePassword => "onepassword",
        }
    }
}

#[derive(Clone)]
pub(crate) struct ImportLogin {
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) password: String,
    pub(crate) url: String,
    pub(crate) notes: String,
    pub(crate) totp: String,
}

impl Drop for ImportLogin {
    fn drop(&mut self) {
        self.password.zeroize();
        self.totp.zeroize();
        self.notes.zeroize();
    }
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub(crate) struct ImportPreview {
    pub(crate) source: String,
    pub(crate) to_add: u32,
    pub(crate) duplicates: u32,
    pub(crate) skipped: u32,
    pub(crate) warnings: Vec<String>,
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub(crate) struct ImportResult {
    pub(crate) added: u32,
    pub(crate) updated: u32,
    pub(crate) skipped: u32,
}

pub(crate) struct ParsedImport {
    pub(crate) source: ImportSource,
    pub(crate) logins: Vec<ImportLogin>,
    pub(crate) skipped: u32,
    pub(crate) warnings: Vec<String>,
}

impl std::fmt::Debug for ParsedImport {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ParsedImport")
            .field("source", &self.source)
            .field("logins", &self.logins.len())
            .field("skipped", &self.skipped)
            .field("warnings", &self.warnings)
            .finish()
    }
}

pub(crate) fn parse_export(source: ImportSource, bytes: &[u8]) -> Result<ParsedImport, Error> {
    if bytes.len() > MAX_FILE_BYTES {
        return Err(Error::TooLarge);
    }
    let text = std::str::from_utf8(bytes).map_err(|_| Error::InvalidInput)?;
    match source {
        ImportSource::Chrome => parse_chrome(text),
        ImportSource::Bitwarden => parse_bitwarden(text),
        ImportSource::Enpass => parse_enpass(text),
        ImportSource::OnePassword => parse_onepassword(text),
    }
}

pub(crate) fn preview(body: &VaultBody, parsed: &ParsedImport) -> ImportPreview {
    let mut to_add = 0;
    let mut duplicates = 0;
    for login in &parsed.logins {
        if find_duplicate(body, login).is_some() {
            duplicates += 1;
        } else {
            to_add += 1;
        }
    }
    ImportPreview {
        source: parsed.source.as_str().to_string(),
        to_add,
        duplicates,
        skipped: parsed.skipped,
        warnings: parsed.warnings.clone(),
    }
}

pub(crate) fn commit(
    body: &mut VaultBody,
    parsed: &ParsedImport,
    update_duplicates: bool,
    now_ms: i64,
) -> Result<ImportResult, Error> {
    let mut result = ImportResult {
        skipped: parsed.skipped,
        ..ImportResult::default()
    };
    for login in &parsed.logins {
        if let Some(id) = find_duplicate(body, login) {
            if !update_duplicates {
                result.skipped += 1;
                continue;
            }
            let existing = body.get(&id)?;
            let mut draft = ItemDraft {
                id: Some(id),
                category: existing.category.clone(),
                favorite: existing.favorite,
                tags: existing.tags.clone(),
                audit_excluded: existing.audit_excluded,
                fields: existing.fields.clone(),
                expires_at: existing.expires_at.clone(),
                travel_safe: existing.travel_safe,
            };
            set_field(&mut draft.fields, "password", login.password.clone());
            if field_of(&draft.fields, "url").is_empty() && !login.url.is_empty() {
                set_field(&mut draft.fields, "url", login.url.clone());
            }
            if field_of(&draft.fields, "notes").is_empty() && !login.notes.is_empty() {
                set_field(&mut draft.fields, "notes", login.notes.clone());
            }
            if field_of(&draft.fields, "totp").is_empty() && !login.totp.is_empty() {
                set_field(&mut draft.fields, "totp", login.totp.clone());
            }
            body.upsert(draft, now_ms)?;
            result.updated += 1;
            continue;
        }
        body.upsert(draft_from_login(login), now_ms)?;
        result.added += 1;
    }
    Ok(result)
}

pub(crate) fn try_delete_export(path: &str) -> bool {
    let path = path.trim();
    if path.is_empty() || path.starts_with("content:") {
        return false;
    }
    std::fs::remove_file(path).is_ok()
}

fn parse_chrome(text: &str) -> Result<ParsedImport, Error> {
    parse_login_csv(
        ImportSource::Chrome,
        text,
        CsvColumns {
            titles: &["name", "title"],
            urls: &["url", "website", "origin"],
            users: &["username", "user"],
            passwords: &["password"],
            notes: &["note", "notes"],
            totps: &[],
        },
    )
}

fn parse_onepassword(text: &str) -> Result<ParsedImport, Error> {
    parse_login_csv(
        ImportSource::OnePassword,
        text,
        CsvColumns {
            titles: &["title", "name"],
            urls: &["url", "website", "urls"],
            users: &["username", "user"],
            passwords: &["password"],
            notes: &["notes", "note"],
            totps: &["otpauth", "totp", "one_time_password"],
        },
    )
}

fn parse_bitwarden(text: &str) -> Result<ParsedImport, Error> {
    let trimmed = text.trim_start();
    if trimmed.starts_with('{') {
        return parse_bitwarden_json(trimmed);
    }
    parse_login_csv(
        ImportSource::Bitwarden,
        text,
        CsvColumns {
            titles: &["name", "title"],
            urls: &["login_uri", "uri", "url"],
            users: &["login_username", "username"],
            passwords: &["login_password", "password"],
            notes: &["notes", "note"],
            totps: &["login_totp", "totp"],
        },
    )
}

fn parse_bitwarden_json(text: &str) -> Result<ParsedImport, Error> {
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    if value.get("encrypted").and_then(|flag| flag.as_bool()) == Some(true) {
        return Err(Error::EncryptedBitwarden);
    }
    if value.get("data").and_then(|data| data.as_str()).is_some() && value.get("items").is_none() {
        return Err(Error::EncryptedBitwarden);
    }
    let items = value
        .get("items")
        .and_then(|items| items.as_array())
        .ok_or(Error::InvalidInput)?;
    let mut parsed = empty_parsed(ImportSource::Bitwarden);
    for item in items {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        let kind = item.get("type").and_then(|kind| kind.as_u64()).unwrap_or(1);
        if kind != 1 {
            parsed.skipped += 1;
            continue;
        }
        let login = item.get("login");
        let title = json_str(item, "name");
        let username = login
            .map(|login| json_str(login, "username"))
            .unwrap_or_default();
        let password = login
            .map(|login| json_str(login, "password"))
            .unwrap_or_default();
        let totp = login
            .map(|login| json_str(login, "totp"))
            .unwrap_or_default();
        let url = login
            .and_then(|login| login.get("uris"))
            .and_then(|uris| uris.as_array())
            .and_then(|uris| uris.first())
            .map(|uri| json_str(uri, "uri"))
            .unwrap_or_default();
        let notes = json_str(item, "notes");
        push_login(&mut parsed, title, username, password, url, notes, totp);
    }
    Ok(parsed)
}

fn parse_enpass(text: &str) -> Result<ParsedImport, Error> {
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    let items = value
        .get("items")
        .and_then(|items| items.as_array())
        .ok_or(Error::InvalidInput)?;
    let mut parsed = empty_parsed(ImportSource::Enpass);
    for item in items {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        let category = json_str(item, "category").to_ascii_lowercase();
        let template = json_str(item, "template").to_ascii_lowercase();
        let looks_login = category.is_empty()
            || category.contains("login")
            || category.contains("password")
            || template.contains("login")
            || item.get("fields").is_some();
        if !looks_login {
            parsed.skipped += 1;
            continue;
        }
        let title = first_nonempty(&[json_str(item, "title"), json_str(item, "name")]);
        let mut username = String::new();
        let mut password = String::new();
        let mut url = String::new();
        let mut totp = String::new();
        if let Some(fields) = item.get("fields").and_then(|fields| fields.as_array()) {
            for field in fields {
                let kind = first_nonempty(&[
                    json_str(field, "type"),
                    json_str(field, "label"),
                    json_str(field, "name"),
                ])
                .to_ascii_lowercase();
                let value = json_str(field, "value");
                if username.is_empty()
                    && (kind.contains("user") || kind.contains("email") || kind == "login")
                {
                    username = value;
                } else if password.is_empty() && kind.contains("password") {
                    password = value;
                } else if url.is_empty() && (kind.contains("url") || kind.contains("website")) {
                    url = value;
                } else if totp.is_empty() && (kind.contains("totp") || kind.contains("otp")) {
                    totp = value;
                }
            }
        }
        if username.is_empty() {
            username = json_str(item, "username");
        }
        if password.is_empty() {
            password = json_str(item, "password");
        }
        if url.is_empty() {
            url = first_nonempty(&[json_str(item, "url"), json_str(item, "website")]);
        }
        let notes = first_nonempty(&[json_str(item, "note"), json_str(item, "notes")]);
        if password.is_empty() && username.is_empty() && url.is_empty() {
            parsed.skipped += 1;
            continue;
        }
        push_login(&mut parsed, title, username, password, url, notes, totp);
    }
    Ok(parsed)
}

struct CsvColumns<'a> {
    titles: &'a [&'a str],
    urls: &'a [&'a str],
    users: &'a [&'a str],
    passwords: &'a [&'a str],
    notes: &'a [&'a str],
    totps: &'a [&'a str],
}

fn parse_login_csv(
    source: ImportSource,
    text: &str,
    columns: CsvColumns<'_>,
) -> Result<ParsedImport, Error> {
    let rows = csv::parse(text)?;
    if rows.is_empty() {
        return Err(Error::InvalidInput);
    }
    let headers = csv::header_map(&rows[0]);
    if !headers
        .iter()
        .any(|header| columns.passwords.iter().any(|name| header == name))
    {
        return Err(Error::InvalidInput);
    }
    let mut parsed = empty_parsed(source);
    if source == ImportSource::Bitwarden {
        // CSV type column: keep logins, skip cards and notes.
    }
    for row in rows.iter().skip(1) {
        if parsed.logins.len() + parsed.skipped as usize >= csv::MAX_ROWS {
            return Err(Error::TooLarge);
        }
        if source == ImportSource::Bitwarden {
            let kind = csv::column(&headers, row, &["type"]).to_ascii_lowercase();
            if !kind.is_empty() && kind != "login" {
                parsed.skipped += 1;
                continue;
            }
        }
        if source == ImportSource::OnePassword {
            let kind = csv::column(&headers, row, &["type"]).to_ascii_lowercase();
            if !kind.is_empty() && kind != "login" && kind != "password" {
                parsed.skipped += 1;
                continue;
            }
        }
        push_login(
            &mut parsed,
            csv::column(&headers, row, columns.titles).to_string(),
            csv::column(&headers, row, columns.users).to_string(),
            csv::column(&headers, row, columns.passwords).to_string(),
            csv::column(&headers, row, columns.urls).to_string(),
            csv::column(&headers, row, columns.notes).to_string(),
            csv::column(&headers, row, columns.totps).to_string(),
        );
    }
    Ok(parsed)
}

fn push_login(
    parsed: &mut ParsedImport,
    title: String,
    username: String,
    password: String,
    url: String,
    notes: String,
    totp: String,
) {
    if too_long(&title)
        || too_long(&username)
        || too_long(&password)
        || too_long(&url)
        || too_long(&notes)
        || too_long(&totp)
    {
        parsed.skipped += 1;
        parsed.warnings.push("field_too_long".to_string());
        return;
    }
    let title = title.trim().to_string();
    let username = username.trim().to_string();
    let url = url.trim().to_string();
    if title.is_empty() && username.is_empty() && password.is_empty() && url.is_empty() {
        parsed.skipped += 1;
        return;
    }
    let title = if title.is_empty() {
        if !url.is_empty() {
            url.clone()
        } else if !username.is_empty() {
            username.clone()
        } else {
            parsed.skipped += 1;
            parsed.warnings.push("missing_title".to_string());
            return;
        }
    } else {
        title
    };
    parsed.logins.push(ImportLogin {
        title,
        username,
        password,
        url,
        notes: notes.trim().to_string(),
        totp: totp.trim().to_string(),
    });
}

fn find_duplicate(body: &VaultBody, login: &ImportLogin) -> Option<String> {
    let domain = login_domain(&login.url);
    let username = login.username.trim().to_lowercase();
    body.list("")
        .into_iter()
        .find(|row| {
            if row.category != "login" {
                return false;
            }
            let Ok(item) = body.get(&row.id) else {
                return false;
            };
            let saved_user = item.value("username").trim().to_lowercase();
            if saved_user != username {
                return false;
            }
            let saved_domain = login_domain(item.value("url"));
            match (&domain, &saved_domain) {
                (Some(left), Some(right)) => left == right,
                (None, None) => item.value("title").eq_ignore_ascii_case(&login.title),
                _ => false,
            }
        })
        .map(|row| row.id)
}

fn login_domain(url: &str) -> Option<String> {
    let trimmed = url.trim();
    if trimmed.is_empty() {
        return None;
    }
    let host = trimmed
        .trim_start_matches("https://")
        .trim_start_matches("http://")
        .split('/')
        .next()
        .unwrap_or("")
        .split(':')
        .next()
        .unwrap_or("");
    autofill::registrable_domain(host)
}

fn draft_from_login(login: &ImportLogin) -> ItemDraft {
    let mut fields = blank_fields("login").unwrap_or_default();
    set_field(&mut fields, "title", login.title.clone());
    set_field(&mut fields, "username", login.username.clone());
    set_field(&mut fields, "password", login.password.clone());
    set_field(&mut fields, "url", login.url.clone());
    set_field(&mut fields, "notes", login.notes.clone());
    set_field(&mut fields, "totp", login.totp.clone());
    ItemDraft {
        id: None,
        category: "login".to_string(),
        favorite: false,
        tags: Vec::new(),
        audit_excluded: false,
        fields,
        expires_at: None,
        travel_safe: false,
    }
}

fn empty_parsed(source: ImportSource) -> ParsedImport {
    ParsedImport {
        source,
        logins: Vec::new(),
        skipped: 0,
        warnings: Vec::new(),
    }
}

fn json_str(value: &serde_json::Value, key: &str) -> String {
    match value.get(key) {
        Some(serde_json::Value::String(text)) => text.clone(),
        Some(serde_json::Value::Number(number)) => number.to_string(),
        _ => String::new(),
    }
}

fn first_nonempty(values: &[String]) -> String {
    values
        .iter()
        .find(|value| !value.trim().is_empty())
        .cloned()
        .unwrap_or_default()
}

fn too_long(value: &str) -> bool {
    value.chars().count() > MAX_FIELD_CHARS
}

fn field_of<'a>(fields: &'a [Field], key: &str) -> &'a str {
    fields
        .iter()
        .find(|field| field.key == key)
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

fn set_field(fields: &mut [Field], key: &str, value: String) {
    if let Some(field) = fields.iter_mut().find(|field| field.key == key) {
        field.value = value;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::history::{self, HISTORY_KEY};
    use crate::core::vault::login_draft;

    fn vault_with(title: &str, username: &str, password: &str, url: &str) -> VaultBody {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(login_draft(title, username, password, url, "", None), 1)
            .unwrap();
        body
    }

    #[test]
    fn chrome_csv_reads_korean_and_quoted_commas() {
        let csv =
            "name,url,username,password\n\"은행, 서울\",https://bank.example,한글사용자,비밀값\n";
        let parsed = parse_export(ImportSource::Chrome, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "은행, 서울");
        assert_eq!(parsed.logins[0].username, "한글사용자");
        assert_eq!(parsed.logins[0].password, "비밀값");
    }

    #[test]
    fn chrome_malformed_row_is_skipped() {
        let csv = "name,url,username,password\n\" \",\" \",\" \",\" \"\nMail,https://mail.example,ada,secret\n";
        let parsed = parse_export(ImportSource::Chrome, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.skipped, 1);
        let long = "x".repeat(MAX_FIELD_CHARS + 1);
        let huge = format!("name,url,username,password\n{long},https://skip.example,ada,secret\n");
        assert_eq!(
            parse_export(ImportSource::Chrome, huge.as_bytes()).unwrap_err(),
            Error::TooLarge
        );
    }

    #[test]
    fn bitwarden_csv_and_plain_json() {
        let csv = "folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp\n,,login,Mail,, ,0,https://mail.example,ada,secret,\n,,note,Scratch,,,,,\n";
        let parsed = parse_export(ImportSource::Bitwarden, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.skipped, 1);
        assert_eq!(parsed.logins[0].username, "ada");

        let json = r#"{
            "encrypted": false,
            "items": [
              {"type":1,"name":"Cafe","notes":"한글","login":{"username":"mina","password":"pw","uris":[{"uri":"https://cafe.example"}]}},
              {"type":2,"name":"Visa"}
            ]
        }"#;
        let parsed = parse_export(ImportSource::Bitwarden, json.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "Cafe");
        assert_eq!(parsed.logins[0].notes, "한글");
        assert_eq!(parsed.skipped, 1);
    }

    #[test]
    fn encrypted_bitwarden_json_is_rejected() {
        let json = r#"{"encrypted":true,"passwordProtected":true,"data":"2.abc|def|ghi"}"#;
        let err = parse_export(ImportSource::Bitwarden, json.as_bytes()).unwrap_err();
        assert_eq!(err, Error::EncryptedBitwarden);
        assert_eq!(err.token(), "encrypted_bitwarden");
    }

    #[test]
    fn enpass_json_reads_fields() {
        let json = r#"{
          "items":[
            {"title":"메일","category":"login","fields":[
              {"type":"username","value":"ada"},
              {"type":"password","value":"secret"},
              {"type":"url","value":"https://mail.example"}
            ],"note":"메모"},
            {"title":"Card","category":"creditcard","fields":[{"type":"ccNumber","value":"4111"}]}
          ]
        }"#;
        let parsed = parse_export(ImportSource::Enpass, json.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "메일");
        assert_eq!(parsed.logins[0].notes, "메모");
        assert_eq!(parsed.skipped, 1);
    }

    #[test]
    fn onepassword_csv_reads_login_rows() {
        let csv = "Title,Url,Username,Password,Notes,OTPAuth\nBank,https://bank.example,ada,secret,note,\n";
        let parsed = parse_export(ImportSource::OnePassword, csv.as_bytes()).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "Bank");
        assert_eq!(parsed.logins[0].url, "https://bank.example");
    }

    #[test]
    fn preview_counts_duplicates_by_domain_and_username() {
        let body = vault_with("Bank", "ada", "old", "https://bank.example/login");
        let csv = "name,url,username,password\nBank,https://www.bank.example,ada,new\nMail,https://mail.example,ada,other\n";
        let parsed = parse_export(ImportSource::Chrome, csv.as_bytes()).unwrap();
        let preview = preview(&body, &parsed);
        assert_eq!(preview.to_add, 1);
        assert_eq!(preview.duplicates, 1);
    }

    #[test]
    fn commit_updates_or_skips_duplicates_and_records_history() {
        let mut body = vault_with("Bank", "ada", "old-secret", "https://bank.example");
        let csv = "name,url,username,password\nBank,https://bank.example,ada,new-secret\n";
        let parsed = parse_export(ImportSource::Chrome, csv.as_bytes()).unwrap();
        let skipped = commit(&mut body, &parsed, false, 50).unwrap();
        assert_eq!(skipped.skipped, 1);
        assert_eq!(body.list("")[0].id, body.list("")[0].id);
        assert_eq!(
            body.get(&body.list("")[0].id).unwrap().value("password"),
            "old-secret"
        );

        let updated = commit(&mut body, &parsed, true, 60).unwrap();
        assert_eq!(updated.updated, 1);
        let item = body.get(&body.list("")[0].id).unwrap();
        assert_eq!(item.value("password"), "new-secret");
        let history = history::parse(item.value(HISTORY_KEY));
        assert_eq!(history.len(), 1);
        assert_eq!(history[0].password, "old-secret");
    }

    #[test]
    fn garbage_does_not_panic() {
        let _ = parse_export(ImportSource::Chrome, b"\xff\xfe");
        let _ = parse_export(ImportSource::Bitwarden, b"{");
        let _ = parse_export(ImportSource::Enpass, b"[]");
        let _ = parse_export(ImportSource::OnePassword, b"not,csv,really");
    }

    #[test]
    fn oversized_file_is_rejected() {
        let big = vec![b'a'; MAX_FILE_BYTES + 1];
        assert_eq!(
            parse_export(ImportSource::Chrome, &big).unwrap_err(),
            Error::TooLarge
        );
    }
}
