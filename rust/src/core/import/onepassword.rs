//! 1Password CSV and .1pux archives.

use super::super::csv;
use super::super::error::Error;
use super::zip;
use super::{
    empty_parsed, first_nonempty, json_str, push_extra, push_login_tagged, ImportSource,
    ParsedImport,
};

pub(crate) fn looks_1pux(bytes: &[u8]) -> bool {
    zip::is_zip(bytes) && zip::has_entry(bytes, "export.data")
}

pub(crate) fn parse_1pux(bytes: &[u8]) -> Result<ParsedImport, Error> {
    let data = zip::read_entry(bytes, "export.data")?.ok_or(Error::InvalidInput)?;
    let text = std::str::from_utf8(&data).map_err(|_| Error::InvalidInput)?;
    parse_export_data(text)
}

fn parse_export_data(text: &str) -> Result<ParsedImport, Error> {
    let value: serde_json::Value = serde_json::from_str(text).map_err(|_| Error::InvalidInput)?;
    let accounts = value
        .get("accounts")
        .and_then(|v| v.as_array())
        .ok_or(Error::InvalidInput)?;
    let mut parsed = empty_parsed(ImportSource::OnePassword);
    for account in accounts {
        let vaults = account
            .get("vaults")
            .and_then(|v| v.as_array())
            .cloned()
            .unwrap_or_default();
        for vault in vaults {
            let items = vault
                .get("items")
                .and_then(|v| v.as_array())
                .cloned()
                .unwrap_or_default();
            let vault_name = vault
                .get("attrs")
                .map(|attrs| json_str(attrs, "name"))
                .unwrap_or_default();
            for item in items {
                if parsed.logins.len() + parsed.extras.len() + parsed.skipped as usize
                    >= csv::MAX_ROWS
                {
                    return Err(Error::TooLarge);
                }
                let state = json_str(&item, "state").to_ascii_lowercase();
                if state == "archived" || state == "trashed" {
                    parsed.skipped += 1;
                    continue;
                }
                let overview = item.get("overview");
                let details = item.get("details");
                let title = overview
                    .map(|overview| json_str(overview, "title"))
                    .unwrap_or_default();
                let mut tags = Vec::new();
                if !vault_name.is_empty() {
                    tags.push(vault_name.clone());
                }
                if let Some(item_tags) = overview
                    .and_then(|overview| overview.get("tags"))
                    .and_then(|tags| tags.as_array())
                {
                    for tag in item_tags {
                        if let Some(name) = tag.as_str() {
                            if !name.is_empty() {
                                tags.push(name.to_string());
                            }
                        }
                    }
                }
                let category = json_str(&item, "categoryUuid");
                let notes = details
                    .map(|details| json_str(details, "notesPlain"))
                    .unwrap_or_default();
                match category.as_str() {
                    "002" => {
                        push_extra(
                            &mut parsed,
                            "card",
                            title,
                            card_fields(details, &notes),
                            tags,
                        );
                        continue;
                    }
                    "003" => {
                        push_extra(
                            &mut parsed,
                            "note",
                            title,
                            vec![("body".to_string(), notes)],
                            tags,
                        );
                        continue;
                    }
                    "004" => {
                        push_extra(
                            &mut parsed,
                            "identity",
                            title,
                            identity_fields(details, &notes),
                            tags,
                        );
                        continue;
                    }
                    _ => {}
                }
                let mut url = overview
                    .map(|overview| json_str(overview, "url"))
                    .unwrap_or_default();
                if url.is_empty() {
                    if let Some(urls) = overview
                        .and_then(|overview| overview.get("urls"))
                        .and_then(|urls| urls.as_array())
                    {
                        if let Some(first) = urls.first() {
                            url = first_nonempty(&[json_str(first, "url"), json_str(first, "u")]);
                        }
                    }
                }
                let mut username = String::new();
                let mut password = String::new();
                if let Some(fields) = details
                    .and_then(|details| details.get("loginFields"))
                    .and_then(|fields| fields.as_array())
                {
                    for field in fields {
                        let designation = json_str(field, "designation").to_ascii_lowercase();
                        let value = json_str(field, "value");
                        if designation == "username" && username.is_empty() {
                            username = value;
                        } else if designation == "password" && password.is_empty() {
                            password = value;
                        }
                    }
                }
                if password.is_empty() {
                    password = details
                        .map(|details| json_str(details, "password"))
                        .unwrap_or_default();
                }
                let mut totp = String::new();
                if let Some(sections) = details
                    .and_then(|details| details.get("sections"))
                    .and_then(|sections| sections.as_array())
                {
                    for section in sections {
                        let Some(fields) =
                            section.get("fields").and_then(|fields| fields.as_array())
                        else {
                            continue;
                        };
                        for field in fields {
                            if totp.is_empty() {
                                totp = totp_from_field(field);
                            }
                        }
                    }
                }
                if password.is_empty() && username.is_empty() && url.is_empty() {
                    parsed.skipped += 1;
                    continue;
                }
                push_login_tagged(
                    &mut parsed,
                    title,
                    username,
                    password,
                    url,
                    notes,
                    totp,
                    tags,
                );
            }
        }
    }
    Ok(parsed)
}

fn section_value(details: Option<&serde_json::Value>, names: &[&str]) -> String {
    let Some(sections) = details
        .and_then(|details| details.get("sections"))
        .and_then(|sections| sections.as_array())
    else {
        return String::new();
    };
    for section in sections {
        let Some(fields) = section.get("fields").and_then(|fields| fields.as_array()) else {
            continue;
        };
        for field in fields {
            let id = json_str(field, "id").to_ascii_lowercase();
            let title = json_str(field, "title").to_ascii_lowercase();
            let designation = json_str(field, "designation").to_ascii_lowercase();
            if names
                .iter()
                .any(|name| id.contains(name) || title.contains(name) || designation.contains(name))
            {
                let value = field_text(field);
                if !value.is_empty() {
                    return value;
                }
            }
        }
    }
    String::new()
}

fn field_text(field: &serde_json::Value) -> String {
    if let Some(value) = field.get("value") {
        if let Some(text) = value.as_str() {
            return text.to_string();
        }
        if let Some(text) = value.get("string").and_then(|v| v.as_str()) {
            return text.to_string();
        }
        if let Some(text) = value.get("concealed").and_then(|v| v.as_str()) {
            return text.to_string();
        }
        if let Some(text) = value.get("creditCardNumber").and_then(|v| v.as_str()) {
            return text.to_string();
        }
        if let Some(month) = value.get("month").and_then(|v| v.as_u64()) {
            let year = value.get("year").and_then(|v| v.as_u64()).unwrap_or(0);
            return format!("{month:02}/{year}");
        }
    }
    json_str(field, "value")
}

fn card_fields(details: Option<&serde_json::Value>, notes: &str) -> Vec<(String, String)> {
    vec![
        (
            "holder".to_string(),
            section_value(details, &["cardholder", "holder"]),
        ),
        (
            "number".to_string(),
            section_value(details, &["ccnum", "number", "card number"]),
        ),
        (
            "expiry".to_string(),
            section_value(details, &["expiry", "expiration"]),
        ),
        (
            "cvv".to_string(),
            section_value(details, &["cvv", "cvc", "security"]),
        ),
        ("notes".to_string(), notes.to_string()),
    ]
}

fn identity_fields(details: Option<&serde_json::Value>, notes: &str) -> Vec<(String, String)> {
    vec![
        (
            "first_name".to_string(),
            section_value(details, &["firstname", "first name"]),
        ),
        (
            "last_name".to_string(),
            section_value(details, &["lastname", "last name"]),
        ),
        ("email".to_string(), section_value(details, &["email"])),
        (
            "phone".to_string(),
            section_value(details, &["phone", "mobile"]),
        ),
        ("address".to_string(), section_value(details, &["address"])),
        (
            "id_number".to_string(),
            section_value(details, &["id", "passport", "ssn"]),
        ),
        ("notes".to_string(), notes.to_string()),
    ]
}

fn totp_from_field(field: &serde_json::Value) -> String {
    if let Some(value) = field.get("value") {
        if let Some(totp) = value.get("totp").and_then(|v| v.as_str()) {
            return totp.to_string();
        }
        if let Some(text) = value.as_str() {
            if text.starts_with("otpauth://") {
                return text.to_string();
            }
        }
    }
    let id = json_str(field, "id").to_ascii_lowercase();
    let title = json_str(field, "title").to_ascii_lowercase();
    if id.contains("totp") || title.contains("totp") || title.contains("one-time") {
        if let Some(value) = field.get("value") {
            if let Some(text) = value.as_str() {
                return text.to_string();
            }
            if let Some(text) = value.get("string").and_then(|v| v.as_str()) {
                return text.to_string();
            }
        }
        return json_str(field, "value");
    }
    String::new()
}
