//! Import logins from other password managers. Parsing, duplicate
//! detection, and the preview stay here. Dart only shows the counts.

mod bitwarden;
mod enpass;
mod kcrypto;
mod keepass;
mod onepassword;
mod sqlcipher;
mod sqlite;
mod zip;

use zeroize::Zeroize;

use super::autofill;
use super::csv::{self, MAX_FIELD_CHARS};
use super::error::Error;
use super::vault::{blank_fields, Field, ItemDraft, VaultBody};

pub(crate) const MAX_FILE_BYTES: usize = 64 * 1024 * 1024;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum ImportSource {
    Chrome,
    Bitwarden,
    Enpass,
    OnePassword,
    KeePass,
}

impl ImportSource {
    pub(crate) fn parse(name: &str) -> Result<Self, Error> {
        match name {
            "chrome" => Ok(Self::Chrome),
            "bitwarden" => Ok(Self::Bitwarden),
            "enpass" => Ok(Self::Enpass),
            "onepassword" => Ok(Self::OnePassword),
            "keepass" => Ok(Self::KeePass),
            _ => Err(Error::InvalidInput),
        }
    }

    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Self::Chrome => "chrome",
            Self::Bitwarden => "bitwarden",
            Self::Enpass => "enpass",
            Self::OnePassword => "onepassword",
            Self::KeePass => "keepass",
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ImportInspect {
    pub(crate) encrypted: bool,
    pub(crate) needs_password: bool,
    pub(crate) supports_keyfile: bool,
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

pub(crate) fn inspect(source: ImportSource, bytes: &[u8]) -> Result<ImportInspect, Error> {
    if bytes.len() > MAX_FILE_BYTES {
        return Err(Error::TooLarge);
    }
    if bytes.is_empty() {
        return Err(Error::InvalidInput);
    }
    match source {
        ImportSource::Chrome => Ok(plain_inspect()),
        ImportSource::OnePassword => Ok(plain_inspect()),
        ImportSource::KeePass => {
            if keepass::is_kdbx(bytes) {
                Ok(ImportInspect {
                    encrypted: true,
                    needs_password: true,
                    supports_keyfile: true,
                })
            } else {
                Err(Error::InvalidInput)
            }
        }
        ImportSource::Enpass => {
            if enpass::looks_encrypted(bytes) {
                Ok(ImportInspect {
                    encrypted: true,
                    needs_password: true,
                    supports_keyfile: enpass::inspect_needs_keyfile(),
                })
            } else {
                Ok(plain_inspect())
            }
        }
        ImportSource::Bitwarden => {
            if let Ok(text) = std::str::from_utf8(bytes) {
                match bitwarden::encrypted_kind(text) {
                    Some(bitwarden::EncryptedKind::Password) => Ok(ImportInspect {
                        encrypted: true,
                        needs_password: true,
                        supports_keyfile: false,
                    }),
                    Some(bitwarden::EncryptedKind::Account) => {
                        Err(Error::BitwardenAccountEncrypted)
                    }
                    None => Ok(plain_inspect()),
                }
            } else {
                Err(Error::InvalidInput)
            }
        }
    }
}

fn plain_inspect() -> ImportInspect {
    ImportInspect {
        encrypted: false,
        needs_password: false,
        supports_keyfile: false,
    }
}

#[cfg_attr(not(test), allow(dead_code))]
pub(crate) fn parse_export(source: ImportSource, bytes: &[u8]) -> Result<ParsedImport, Error> {
    parse_with_secret(source, bytes, None, None)
}

pub(crate) fn parse_with_secret(
    source: ImportSource,
    bytes: &[u8],
    password: Option<&str>,
    keyfile: Option<&[u8]>,
) -> Result<ParsedImport, Error> {
    if bytes.len() > MAX_FILE_BYTES {
        return Err(Error::TooLarge);
    }
    match source {
        ImportSource::Chrome => {
            let text = utf8(bytes)?;
            parse_chrome(text)
        }
        ImportSource::Bitwarden => parse_bitwarden_bytes(bytes, password),
        ImportSource::Enpass => parse_enpass_bytes(bytes, password, keyfile),
        ImportSource::OnePassword => parse_onepassword_bytes(bytes),
        ImportSource::KeePass => {
            let password = password.ok_or(Error::NeedsPassword)?;
            keepass::parse(bytes, password, keyfile)
        }
    }
}

fn utf8(bytes: &[u8]) -> Result<&str, Error> {
    std::str::from_utf8(bytes).map_err(|_| Error::InvalidInput)
}

fn parse_bitwarden_bytes(bytes: &[u8], password: Option<&str>) -> Result<ParsedImport, Error> {
    let text = utf8(bytes)?;
    match bitwarden::encrypted_kind(text) {
        Some(bitwarden::EncryptedKind::Account) => Err(Error::BitwardenAccountEncrypted),
        Some(bitwarden::EncryptedKind::Password) => {
            let password = password.ok_or(Error::NeedsPassword)?;
            bitwarden::parse_encrypted(text, password)
        }
        None => parse_bitwarden(text),
    }
}

fn parse_enpass_bytes(
    bytes: &[u8],
    password: Option<&str>,
    keyfile: Option<&[u8]>,
) -> Result<ParsedImport, Error> {
    if enpass::looks_encrypted(bytes) {
        let password = password.ok_or(Error::NeedsPassword)?;
        return enpass::parse_encrypted(bytes, password, keyfile);
    }
    let text = utf8(bytes)?;
    enpass::parse_json(text)
}

fn parse_onepassword_bytes(bytes: &[u8]) -> Result<ParsedImport, Error> {
    if onepassword::looks_1pux(bytes) {
        return onepassword::parse_1pux(bytes);
    }
    let text = utf8(bytes)?;
    parse_onepassword(text)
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
                custom_icon: existing.custom_icon.clone(),
                custom_fields: existing.custom_fields.clone(),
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
    bitwarden::parse_plain_json(text)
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

pub(crate) fn push_login(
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
        custom_icon: None,
        custom_fields: Vec::new(),
    }
}

pub(crate) fn empty_parsed(source: ImportSource) -> ParsedImport {
    ParsedImport {
        source,
        logins: Vec::new(),
        skipped: 0,
        warnings: Vec::new(),
    }
}

pub(crate) fn json_str(value: &serde_json::Value, key: &str) -> String {
    match value.get(key) {
        Some(serde_json::Value::String(text)) => text.clone(),
        Some(serde_json::Value::Number(number)) => number.to_string(),
        _ => String::new(),
    }
}

pub(crate) fn first_nonempty(values: &[String]) -> String {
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
    fn encrypted_bitwarden_json_needs_password() {
        let json = r#"{"encrypted":true,"passwordProtected":true,"salt":"c2FsdA==","encKeyValidation_DO_NOT_EDIT":"2.abc|def|ghi","data":"2.abc|def|ghi"}"#;
        let err = parse_export(ImportSource::Bitwarden, json.as_bytes()).unwrap_err();
        assert_eq!(err, Error::NeedsPassword);
        let inspect = inspect(ImportSource::Bitwarden, json.as_bytes()).unwrap();
        assert!(inspect.encrypted);
        assert!(inspect.needs_password);
    }

    #[test]
    fn account_restricted_bitwarden_json_is_rejected() {
        let json = r#"{"encrypted":true,"encKeyValidation_DO_NOT_EDIT":"2.abc|def|ghi","data":"2.abc|def|ghi"}"#;
        let err = parse_export(ImportSource::Bitwarden, json.as_bytes()).unwrap_err();
        assert_eq!(err, Error::BitwardenAccountEncrypted);
        assert_eq!(err.token(), "bitwarden_account_encrypted");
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
        let _ = parse_export(ImportSource::KeePass, b"\x03\xd9\xa2\x9a");
        let _ = parse_with_secret(ImportSource::KeePass, b"nope", Some("pw"), None);
    }

    #[test]
    fn oversized_file_is_rejected() {
        let big = vec![b'a'; MAX_FILE_BYTES + 1];
        assert_eq!(
            parse_export(ImportSource::Chrome, &big).unwrap_err(),
            Error::TooLarge
        );
    }

    fn sample_keepass_xml() -> &'static str {
        r#"<?xml version="1.0" encoding="utf-8"?>
<KeePassFile><Root>
<Group><Name>Root</Name>
<Entry>
<String><Key>Title</Key><Value>Mail</Value></String>
<String><Key>UserName</Key><Value>ada</Value></String>
<String><Key>Password</Key><Value Protected="True">PROTECT(secret)</Value></String>
<String><Key>URL</Key><Value>https://mail.example</Value></String>
<String><Key>Notes</Key><Value>note</Value></String>
<String><Key>otp</Key><Value>otpauth://totp/Mail?secret=JBSWY3DPEHPK3PXP</Value></String>
</Entry>
<Group><Name>Recycle Bin</Name>
<Entry>
<String><Key>Title</Key><Value>Trash</Value></String>
<String><Key>UserName</Key><Value>old</Value></String>
<String><Key>Password</Key><Value Protected="True">PROTECT(gone)</Value></String>
</Entry>
</Group>
</Group>
</Root></KeePassFile>"#
    }

    #[test]
    fn keepass_kdbx31_and_v4_password_and_keyfile() {
        let xml = sample_keepass_xml();
        let v3 = keepass::write_kdbx(xml, "master-password", None, false, false, false);
        let parsed =
            parse_with_secret(ImportSource::KeePass, &v3, Some("master-password"), None).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "Mail");
        assert_eq!(parsed.logins[0].password, "secret");
        assert_eq!(
            parse_with_secret(ImportSource::KeePass, &v3, Some("wrong"), None).unwrap_err(),
            Error::WrongPassword
        );

        let keyfile = b"0123456789abcdef0123456789abcdef";
        let v4 = keepass::write_kdbx(xml, "master-password", Some(keyfile), true, true, true);
        let parsed = parse_with_secret(
            ImportSource::KeePass,
            &v4,
            Some("master-password"),
            Some(keyfile),
        )
        .unwrap();
        assert_eq!(parsed.logins[0].username, "ada");
        assert_eq!(
            parse_with_secret(ImportSource::KeePass, &v4, Some("master-password"), None)
                .unwrap_err(),
            Error::WrongPassword
        );
        let inspect = inspect(ImportSource::KeePass, &v4).unwrap();
        assert!(inspect.encrypted && inspect.supports_keyfile);
    }

    #[test]
    fn bitwarden_password_protected_pbkdf2_and_argon2() {
        let plain = r#"{"encrypted":false,"items":[{"type":1,"name":"Cafe","notes":"n","login":{"username":"mina","password":"pw","uris":[{"uri":"https://cafe.example"}]}}]}"#;
        let pbkdf = bitwarden::encrypt_export(plain, "export-password", false);
        let parsed = parse_with_secret(
            ImportSource::Bitwarden,
            pbkdf.as_bytes(),
            Some("export-password"),
            None,
        )
        .unwrap();
        assert_eq!(parsed.logins[0].title, "Cafe");
        assert_eq!(
            parse_with_secret(
                ImportSource::Bitwarden,
                pbkdf.as_bytes(),
                Some("nope"),
                None
            )
            .unwrap_err(),
            Error::WrongPassword
        );

        let argon = bitwarden::encrypt_export(plain, "export-password", true);
        let parsed = parse_with_secret(
            ImportSource::Bitwarden,
            argon.as_bytes(),
            Some("export-password"),
            None,
        )
        .unwrap();
        assert_eq!(parsed.logins[0].username, "mina");
    }

    #[test]
    fn onepassword_1pux_reads_active_logins() {
        let data = r#"{
          "accounts":[{"vaults":[{"items":[
            {"state":"active","overview":{"title":"Bank","url":"https://bank.example"},
             "details":{"loginFields":[{"designation":"username","value":"ada"},{"designation":"password","value":"secret"}],
             "notesPlain":"hello","sections":[{"fields":[{"title":"TOTP","value":{"totp":"otpauth://totp/Bank?secret=JBSWY3DPEHPK3PXP"}}]}]}},
            {"state":"archived","overview":{"title":"Old"},"details":{"loginFields":[{"designation":"password","value":"x"}]}}
          ]}]}]
        }"#;
        let archive = zip::write_stored(&[("export.data", data.as_bytes())]);
        let parsed = parse_export(ImportSource::OnePassword, &archive).unwrap();
        assert_eq!(parsed.logins.len(), 1);
        assert_eq!(parsed.logins[0].title, "Bank");
        assert_eq!(parsed.skipped, 1);
        assert!(parsed.logins[0].totp.contains("otpauth://"));
    }

    fn enpass_plain_db(page_size: usize) -> Vec<u8> {
        use sqlite::SqlValue;
        sqlite::write_simple_db(
            page_size,
            if page_size == 4096 { 80 } else { 48 },
            &[
                (
                    "item",
                    "CREATE TABLE item(uuid TEXT, title TEXT, note TEXT, favorite INTEGER, category TEXT, template TEXT, trashed INTEGER, deleted INTEGER, key BLOB)",
                    vec![vec![
                        SqlValue::Text("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                        SqlValue::Text("메일".into()),
                        SqlValue::Text("메모".into()),
                        SqlValue::Int(1),
                        SqlValue::Text("login".into()),
                        SqlValue::Text("login.default".into()),
                        SqlValue::Int(0),
                        SqlValue::Int(0),
                        SqlValue::Blob(Vec::new()),
                    ]],
                ),
                (
                    "itemfield",
                    "CREATE TABLE itemfield(item_uuid TEXT, type TEXT, label TEXT, value TEXT, deleted INTEGER, sensitive INTEGER)",
                    vec![
                        vec![
                            SqlValue::Text("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                            SqlValue::Text("username".into()),
                            SqlValue::Text("Username".into()),
                            SqlValue::Text("ada".into()),
                            SqlValue::Int(0),
                            SqlValue::Int(0),
                        ],
                        vec![
                            SqlValue::Text("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                            SqlValue::Text("password".into()),
                            SqlValue::Text("Password".into()),
                            SqlValue::Text("secret".into()),
                            SqlValue::Int(0),
                            SqlValue::Int(0),
                        ],
                        vec![
                            SqlValue::Text("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                            SqlValue::Text("url".into()),
                            SqlValue::Text("URL".into()),
                            SqlValue::Text("https://mail.example".into()),
                            SqlValue::Int(0),
                            SqlValue::Int(0),
                        ],
                    ],
                ),
            ],
        )
    }

    fn seal_enpass(
        plain: &[u8],
        password: &str,
        keyfile: Option<&[u8]>,
        rounds: u32,
        v4: bool,
    ) -> Vec<u8> {
        let salt = [0x11u8; 16];
        let mut db = plain.to_vec();
        db[..16].copy_from_slice(&salt);
        let mut secret = password.as_bytes().to_vec();
        if let Some(keyfile) = keyfile {
            if let Ok(text) = std::str::from_utf8(keyfile) {
                if let Some(start) = text.to_ascii_lowercase().find("<key>") {
                    let rest = &text[start + 5..];
                    if let Some(end) = rest.to_ascii_lowercase().find("</key>") {
                        secret.extend_from_slice(&kcrypto::hex_decode(rest[..end].trim()).unwrap());
                    }
                } else {
                    secret.extend_from_slice(keyfile);
                }
            } else {
                secret.extend_from_slice(keyfile);
            }
        }
        let mut derived = [0u8; 64];
        kcrypto::pbkdf2_sha512(&secret, &salt, rounds, &mut derived);
        let mut key = [0u8; 32];
        key.copy_from_slice(&derived[..32]);
        let profile = if v4 { sqlcipher::V4 } else { sqlcipher::V3 };
        sqlcipher::encrypt_raw(&db, &key, salt, profile)
    }

    #[test]
    fn enpass_sqlcipher_backup_and_raw_vault() {
        let v3_plain = enpass_plain_db(1024);
        let v3 = seal_enpass(&v3_plain, "enpass-master", None, 100_000, false);
        let parsed =
            parse_with_secret(ImportSource::Enpass, &v3, Some("enpass-master"), None).unwrap();
        assert_eq!(parsed.logins[0].title, "메일");
        assert_eq!(parsed.logins[0].password, "secret");
        assert_eq!(
            parse_with_secret(ImportSource::Enpass, &v3, Some("wrong"), None).unwrap_err(),
            Error::WrongPassword
        );

        let key_xml = br#"<?xml version="1.0"?><Keyfile><key>00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff</key></Keyfile>"#;
        let v4_plain = enpass_plain_db(4096);
        let v4 = seal_enpass(&v4_plain, "enpass-master", Some(key_xml), 320_000, true);
        let vault_json = br#"{"kdf_iter":320000}"#;
        let backup = zip::write_stored(&[("vault.enpassdb", &v4), ("vault.json", vault_json)]);
        let parsed = parse_with_secret(
            ImportSource::Enpass,
            &backup,
            Some("enpass-master"),
            Some(key_xml),
        )
        .unwrap();
        assert_eq!(parsed.logins[0].username, "ada");
        let inspect = inspect(ImportSource::Enpass, &backup).unwrap();
        assert!(inspect.encrypted && inspect.supports_keyfile);
    }

    #[test]
    fn real_sqlcipher_v3_enpassbackup_decrypts() {
        let backup = include_bytes!("fixtures/real-enpass-v3.enpassbackup");
        let parsed = parse_with_secret(
            ImportSource::Enpass,
            backup,
            Some("enpass-real-master"),
            None,
        )
        .unwrap();
        assert_eq!(parsed.logins.len(), 30);
        let first = parsed
            .logins
            .iter()
            .find(|login| login.title == "Item 0")
            .unwrap();
        assert_eq!(first.username, "user0");
        assert_eq!(first.password, "secret0");
        assert!(parsed.logins.iter().any(|login| login.title == "Item 29"));
        assert_eq!(
            parse_with_secret(ImportSource::Enpass, backup, Some("wrong"), None).unwrap_err(),
            Error::WrongPassword
        );
    }

    #[test]
    fn real_sqlcipher_multipage_v3_and_v4_import() {
        let v3 = include_bytes!("fixtures/real-enpass-v3-multipage.enpassbackup");
        let parsed =
            parse_with_secret(ImportSource::Enpass, v3, Some("enpass-multi-master"), None).unwrap();
        assert_eq!(parsed.logins.len(), 50);
        assert_eq!(
            parsed
                .logins
                .iter()
                .filter(|login| login.password.starts_with("secret"))
                .count(),
            50
        );
        assert!(parsed.logins.iter().any(|login| login.notes.len() > 1800));

        let v4 = include_bytes!("fixtures/real-enpass-v4-multipage.enpassbackup");
        let parsed =
            parse_with_secret(ImportSource::Enpass, v4, Some("enpass-multi-master"), None).unwrap();
        assert_eq!(parsed.logins.len(), 80);
        assert!(parsed.logins.iter().any(|login| login.notes.len() > 5000));
        assert_eq!(
            parse_with_secret(ImportSource::Enpass, v4, Some("wrong"), None).unwrap_err(),
            Error::WrongPassword
        );
    }

    #[test]
    fn enpass_backup_zip64_macos_multivault_and_sync_header() {
        let plain = enpass_plain_db(1024);
        let sealed = seal_enpass(&plain, "enpass-master", None, 100_000, false);
        let vault_json = br#"{"kdf_iter":100000}"#;

        let zip64 = zip::write_zip64_stored(&[
            ("vaults/primary/", b""),
            ("__MACOSX/vaults/primary/._vault.enpassdb", b"junk"),
            ("vaults/primary/vault.enpassdb", &sealed),
            ("vaults/primary/vault.json", vault_json),
        ]);
        let parsed =
            parse_with_secret(ImportSource::Enpass, &zip64, Some("enpass-master"), None).unwrap();
        assert_eq!(parsed.logins[0].username, "ada");

        let missing_json = zip::write_stored(&[("vaults/primary/vault.enpassdb", &sealed)]);
        let parsed = parse_with_secret(
            ImportSource::Enpass,
            &missing_json,
            Some("enpass-master"),
            None,
        )
        .unwrap();
        assert_eq!(parsed.logins[0].password, "secret");

        let plain_zip = zip::write_stored(&[("vault.enpassdb", &plain)]);
        let parsed =
            parse_with_secret(ImportSource::Enpass, &plain_zip, Some("unused"), None).unwrap();
        assert_eq!(parsed.logins[0].title, "메일");

        let second_plain = sqlite::write_simple_db(
            1024,
            48,
            &[
                (
                    "item",
                    "CREATE TABLE item(uuid TEXT, title TEXT, note TEXT, category TEXT, trashed INTEGER, deleted INTEGER, key BLOB)",
                    vec![vec![
                        sqlite::SqlValue::Text("bbbbbbbb-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                        sqlite::SqlValue::Text("Work".into()),
                        sqlite::SqlValue::Text("".into()),
                        sqlite::SqlValue::Text("login".into()),
                        sqlite::SqlValue::Int(0),
                        sqlite::SqlValue::Int(0),
                        sqlite::SqlValue::Blob(Vec::new()),
                    ]],
                ),
                (
                    "itemfield",
                    "CREATE TABLE itemfield(item_uuid TEXT, type TEXT, label TEXT, value TEXT, deleted INTEGER, sensitive INTEGER)",
                    vec![vec![
                        sqlite::SqlValue::Text("bbbbbbbb-bbbb-cccc-dddd-eeeeeeeeeeee".into()),
                        sqlite::SqlValue::Text("password".into()),
                        sqlite::SqlValue::Text("Password".into()),
                        sqlite::SqlValue::Text("work-secret".into()),
                        sqlite::SqlValue::Int(0),
                        sqlite::SqlValue::Int(0),
                    ]],
                ),
            ],
        );
        let second = seal_enpass(&second_plain, "enpass-master", None, 100_000, false);
        let multi = zip::write_stored(&[
            ("vaults/primary/vault.enpassdb", &sealed),
            ("vaults/primary/vault.json", vault_json),
            ("vaults/work/vault.enpassdb", &second),
            ("vaults/work/vault.json", vault_json),
        ]);
        let parsed =
            parse_with_secret(ImportSource::Enpass, &multi, Some("enpass-master"), None).unwrap();
        assert_eq!(parsed.logins.len(), 2);
        assert!(parsed
            .logins
            .iter()
            .any(|login| login.password == "work-secret"));

        let mut sync = vec![0u8; 1024];
        sync[..vault_json.len()].copy_from_slice(vault_json);
        sync.extend_from_slice(&sealed);
        let sync_zip = zip::write_stored(&[("Vaults/primary/vault.enpassdbsync", &sync)]);
        let parsed =
            parse_with_secret(ImportSource::Enpass, &sync_zip, Some("enpass-master"), None)
                .unwrap();
        assert_eq!(parsed.logins[0].username, "ada");

        let empty = zip::write_stored(&[("readme.txt", b"no vault")]);
        assert_eq!(
            parse_with_secret(ImportSource::Enpass, &empty, Some("enpass-master"), None)
                .unwrap_err(),
            Error::InvalidInputStage("enpass_zip_no_db")
        );
    }

    #[test]
    fn real_sqlcipher_large_v3_and_v4_import() {
        let v3 = include_bytes!("fixtures/real-enpass-v3-large.enpassbackup");
        let parsed =
            parse_with_secret(ImportSource::Enpass, v3, Some("enpass-large-master"), None).unwrap();
        assert_eq!(parsed.logins.len(), 150);
        assert!(parsed.logins.iter().any(|login| login.notes.len() > 4000));
        assert_eq!(
            parsed
                .logins
                .iter()
                .filter(|login| login.password.starts_with("password"))
                .count(),
            150
        );

        let v4 = include_bytes!("fixtures/real-enpass-v4-large.enpassbackup");
        let parsed =
            parse_with_secret(ImportSource::Enpass, v4, Some("enpass-large-master"), None).unwrap();
        assert_eq!(parsed.logins.len(), 150);
        assert!(parsed.logins.iter().any(|login| login.notes.len() > 4000));
        assert_eq!(
            parse_with_secret(ImportSource::Enpass, v4, Some("wrong"), None).unwrap_err(),
            Error::WrongPassword
        );
    }

    #[test]
    fn enpass_json_strips_utf8_bom() {
        let json = "\u{feff}{\"items\":[{\"title\":\"A\",\"category\":\"login\",\"username\":\"u\",\"password\":\"p\",\"url\":\"https://a.example\"}]}";
        let parsed = parse_export(ImportSource::Enpass, json.as_bytes()).unwrap();
        assert_eq!(parsed.logins[0].title, "A");
    }
}
