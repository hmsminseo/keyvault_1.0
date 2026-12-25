//! Smart list filters. All matching stays in the vault core.

use super::expiry;
use super::strength;
use super::vault::{Item, VaultBody};

pub(crate) fn matches(body: &VaultBody, item: &Item, filter: &str, now_ms: i64) -> bool {
    if item.deleted || item.conflict_copy {
        return false;
    }
    match filter {
        "weak" => is_weak(item),
        "reused" => is_reused(body, item),
        "expiring" => is_expiring(item, now_ms),
        "totp" | "2fa" | "has_2fa" => has_totp(item),
        "attachments" => !item.attachments.is_empty(),
        _ => true,
    }
}

pub(crate) fn is_weak(item: &Item) -> bool {
    if item.audit_excluded {
        return false;
    }
    secret_values(item)
        .into_iter()
        .any(|value| !value.is_empty() && strength::password_strength(value) <= 1)
}

pub(crate) fn is_reused(body: &VaultBody, item: &Item) -> bool {
    if item.audit_excluded {
        return false;
    }
    let mine = secret_values(item);
    if mine.iter().all(|value| value.is_empty()) {
        return false;
    }
    for other in body
        .items
        .iter()
        .filter(|other| !other.deleted && other.id != item.id)
    {
        if other.audit_excluded {
            continue;
        }
        let theirs = secret_values(other);
        if mine
            .iter()
            .any(|value| !value.is_empty() && theirs.contains(value))
        {
            return true;
        }
    }
    false
}

pub(crate) fn is_expiring(item: &Item, now_ms: i64) -> bool {
    if !matches_expiry_category(&item.category) {
        return false;
    }
    let Some(date) = item.expires_at.as_deref() else {
        return false;
    };
    expiry::is_soon(date, now_ms, 30)
}

pub(crate) fn has_totp(item: &Item) -> bool {
    if item
        .fields
        .iter()
        .any(|field| field.key == "totp" && !field.value.is_empty())
    {
        return true;
    }
    item.custom_fields
        .iter()
        .any(|field| field.kind == "totp" && !field.value.is_empty())
}

fn matches_expiry_category(category: &str) -> bool {
    matches!(category, "card" | "api" | "identity" | "note")
}

fn secret_values(item: &Item) -> Vec<&str> {
    let mut values = Vec::new();
    for field in &item.fields {
        if matches!(field.key.as_str(), "password" | "token" | "private_key")
            && !field.value.is_empty()
        {
            values.push(field.value.as_str());
        }
    }
    for field in &item.custom_fields {
        if field.kind == "hidden" && !field.value.is_empty() {
            values.push(field.value.as_str());
        }
    }
    values
}

pub(crate) fn expiry_badge(item: &Item, now_ms: i64) -> Option<&'static str> {
    if !matches!(item.category.as_str(), "card" | "api") {
        return None;
    }
    let date = item.expires_at.as_deref()?;
    match expiry::days_remaining(date, now_ms) {
        Ok(days) if days < 0 => Some("expired"),
        Ok(days) if days <= 30 => Some("soon"),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::vault::{CustomField, Field, ItemDraft, VaultBody};

    fn password_item(title: &str, password: &str) -> ItemDraft {
        ItemDraft {
            id: None,
            category: "password".to_string(),
            favorite: false,
            tags: Vec::new(),
            audit_excluded: false,
            fields: vec![
                Field {
                    key: "title".to_string(),
                    value: title.to_string(),
                    sensitive: false,
                },
                Field {
                    key: "password".to_string(),
                    value: password.to_string(),
                    sensitive: true,
                },
                Field {
                    key: "notes".to_string(),
                    value: String::new(),
                    sensitive: false,
                },
                Field {
                    key: "password_history".to_string(),
                    value: String::new(),
                    sensitive: true,
                },
            ],
            expires_at: None,
            travel_safe: false,
            custom_icon: None,
            custom_fields: Vec::new(),
        }
    }

    #[test]
    fn weak_reused_totp_expiring_and_attachments() {
        let mut body = VaultBody::empty("vault".to_string());
        let weak = body.upsert(password_item("Weak", "password"), 1).unwrap();
        let reused_a = body
            .upsert(password_item("A", "correct-horse-battery"), 2)
            .unwrap();
        let reused_b = body
            .upsert(password_item("B", "correct-horse-battery"), 3)
            .unwrap();
        let mut totp = password_item("Totp", "another-strong-password");
        totp.custom_fields.push(CustomField {
            id: "cf1".to_string(),
            label: "Backup".to_string(),
            kind: "totp".to_string(),
            value: "JBSWY3DPEHPK3PXP".to_string(),
        });
        let totp_id = body.upsert(totp, 4).unwrap();
        let mut api = ItemDraft {
            id: None,
            category: "api".to_string(),
            favorite: false,
            tags: Vec::new(),
            audit_excluded: false,
            fields: crate::core::vault::blank_fields("api").unwrap(),
            expires_at: Some("2026-12-01".to_string()),
            travel_safe: false,
            custom_icon: None,
            custom_fields: Vec::new(),
        };
        api.fields[0].value = "GitHub".to_string();
        let api_id = body.upsert(api, 5).unwrap();

        let now = 1_798_761_600_000; // 2026-12-23
        let weak_item = body.items.iter().find(|item| item.id == weak).unwrap();
        assert!(matches(&body, weak_item, "weak", now));
        let a = body.items.iter().find(|item| item.id == reused_a).unwrap();
        let b = body.items.iter().find(|item| item.id == reused_b).unwrap();
        assert!(matches(&body, a, "reused", now));
        assert!(matches(&body, b, "reused", now));
        let totp_item = body.items.iter().find(|item| item.id == totp_id).unwrap();
        assert!(matches(&body, totp_item, "totp", now));
        let api_item = body.items.iter().find(|item| item.id == api_id).unwrap();
        assert!(matches(&body, api_item, "expiring", now));
        assert_eq!(expiry_badge(api_item, now), Some("expired"));
        assert!(!matches(&body, api_item, "attachments", now));
    }
}
