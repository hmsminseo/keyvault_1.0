//! Login duplicate detection and merge.
//!
//! Two live logins are duplicates when they share a normalized host (or
//! registrable domain) and a case-insensitive username.

use std::collections::BTreeMap;

use super::autofill;
use super::error::Error;
use super::history::{self, HISTORY_KEY};
use super::vault::{CustomField, Field, Item, VaultBody};

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct DuplicateGroup {
    pub(crate) key: String,
    pub(crate) host: String,
    pub(crate) username: String,
    pub(crate) ids: Vec<String>,
}

pub(crate) fn find_login_duplicates(body: &VaultBody) -> Vec<DuplicateGroup> {
    let mut buckets: BTreeMap<String, DuplicateGroup> = BTreeMap::new();
    for item in body.items.iter().filter(|item| is_live_login(item)) {
        let username = field(item, "username").trim().to_lowercase();
        if username.is_empty() {
            continue;
        }
        let host = normalized_host(field(item, "url"));
        if host.is_empty() {
            continue;
        }
        let key = format!("{host}\n{username}");
        buckets
            .entry(key.clone())
            .and_modify(|group| group.ids.push(item.id.clone()))
            .or_insert(DuplicateGroup {
                key,
                host,
                username,
                ids: vec![item.id.clone()],
            });
    }
    let mut groups: Vec<DuplicateGroup> = buckets
        .into_values()
        .filter(|group| group.ids.len() > 1)
        .collect();
    for group in &mut groups {
        group.ids.sort();
    }
    groups.sort_by(|a, b| a.host.cmp(&b.host).then(a.username.cmp(&b.username)));
    groups
}

pub(crate) fn merge_login_duplicates(
    body: &mut VaultBody,
    ids: &[String],
    now_ms: i64,
) -> Result<String, Error> {
    if ids.len() < 2 {
        return Err(Error::InvalidInput);
    }
    let mut items: Vec<Item> = Vec::new();
    for id in ids {
        let item = body
            .items
            .iter()
            .find(|item| item.id == *id && is_live_login(item))
            .ok_or(Error::NotFound)?
            .clone();
        items.push(item);
    }
    items.sort_by(|left, right| {
        completeness(right)
            .cmp(&completeness(left))
            .then(right.modified_ms.cmp(&left.modified_ms))
            .then(right.revision.cmp(&left.revision))
            .then(left.id.cmp(&right.id))
    });
    let keeper_id = items[0].id.clone();
    let mut merged = items[0].clone();
    for other in items.iter().skip(1) {
        absorb(&mut merged, other);
    }
    merged.revision = merged.revision.saturating_add(1);
    merged.modified_ms = now_ms;
    if let Some(slot) = body.items.iter_mut().find(|item| item.id == keeper_id) {
        *slot = merged;
    }
    for other in items.iter().skip(1) {
        body.delete(&other.id, now_ms)?;
    }
    Ok(keeper_id)
}

fn is_live_login(item: &Item) -> bool {
    !item.deleted && !item.conflict_copy && item.category == "login"
}

pub(crate) fn normalized_host(url: &str) -> String {
    let host = autofill::host_of(url);
    if host.is_empty() {
        return String::new();
    }
    autofill::registrable_domain(&host).unwrap_or(host)
}

fn field<'a>(item: &'a Item, key: &str) -> &'a str {
    item.fields
        .iter()
        .find(|field| field.key == key)
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

fn completeness(item: &Item) -> usize {
    let mut score = 0;
    for field in &item.fields {
        if field.key == HISTORY_KEY || field.key == "history" {
            continue;
        }
        if !field.value.trim().is_empty() {
            score += 1;
        }
    }
    score += item.custom_fields.len();
    score += item.tags.len();
    if item.favorite {
        score += 1;
    }
    score
}

fn absorb(keeper: &mut Item, other: &Item) {
    for field in &other.fields {
        if field.key == HISTORY_KEY || field.key == "history" {
            continue;
        }
        if field.key == "notes" {
            merge_notes(&mut keeper.fields, &field.value);
            continue;
        }
        fill_empty(&mut keeper.fields, field);
    }
    let history = history::union(
        history::field_value(&keeper.fields),
        history::field_value(&other.fields),
    );
    history::set_history(&mut keeper.fields, &history);
    for tag in &other.tags {
        if !keeper.tags.iter().any(|own| own == tag) {
            keeper.tags.push(tag.clone());
        }
    }
    keeper.favorite = keeper.favorite || other.favorite;
    if keeper.expires_at.is_none() {
        keeper.expires_at = other.expires_at.clone();
    }
    keeper.travel_safe = keeper.travel_safe || other.travel_safe;
    if keeper.custom_icon.is_none() {
        keeper.custom_icon = other.custom_icon.clone();
    }
    merge_custom_fields(&mut keeper.custom_fields, &other.custom_fields);
}

fn fill_empty(fields: &mut [Field], incoming: &Field) {
    if incoming.value.trim().is_empty() {
        return;
    }
    if let Some(existing) = fields.iter_mut().find(|field| field.key == incoming.key) {
        if existing.value.trim().is_empty() {
            existing.value = incoming.value.clone();
        }
    }
}

fn merge_notes(fields: &mut [Field], incoming: &str) {
    let extra = incoming.trim();
    if extra.is_empty() {
        return;
    }
    if let Some(notes) = fields.iter_mut().find(|field| field.key == "notes") {
        let current = notes.value.trim();
        if current.is_empty() {
            notes.value = extra.to_string();
        } else if current != extra && !current.contains(extra) {
            notes.value = format!("{current}\n\n{extra}");
        }
    }
}

fn merge_custom_fields(keeper: &mut Vec<CustomField>, incoming: &[CustomField]) {
    for field in incoming {
        if let Some(existing) = keeper
            .iter_mut()
            .find(|own| own.label.eq_ignore_ascii_case(&field.label) && own.kind == field.kind)
        {
            if existing.value.trim().is_empty() && !field.value.trim().is_empty() {
                existing.value = field.value.clone();
            }
        } else {
            keeper.push(field.clone());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::vault::login_draft;

    #[test]
    fn groups_same_host_and_username_ignoring_case() {
        let mut body = VaultBody::empty("vault".into());
        body.upsert(
            login_draft(
                "Bank",
                "Ada",
                "one",
                "https://www.example.com/login",
                "",
                None,
            ),
            1,
        )
        .unwrap();
        body.upsert(
            login_draft("Bank 2", "ada", "two", "https://example.com", "", None),
            2,
        )
        .unwrap();
        body.upsert(
            login_draft("Other", "ada", "three", "https://other.test", "", None),
            3,
        )
        .unwrap();
        let groups = find_login_duplicates(&body);
        assert_eq!(groups.len(), 1);
        assert_eq!(groups[0].ids.len(), 2);
        assert_eq!(groups[0].username, "ada");
        assert_eq!(groups[0].host, "example.com");
    }

    #[test]
    fn merge_keeps_complete_fields_and_trashes_the_copy() {
        let mut body = VaultBody::empty("vault".into());
        let first = body
            .upsert(
                login_draft("Bank", "ada", "one", "https://example.com", "", None),
                10,
            )
            .unwrap();
        let mut richer = login_draft(
            "Bank",
            "ada",
            "two",
            "https://example.com",
            "from second",
            Some("JBSWY3DPEHPK3PXP"),
        );
        richer.tags = vec!["work".into()];
        let second = body.upsert(richer, 20).unwrap();
        let kept = merge_login_duplicates(&mut body, &[first.clone(), second.clone()], 30).unwrap();
        let live = body.get(&kept).unwrap();
        assert_eq!(live.value("password"), "two");
        assert_eq!(live.value("notes"), "from second");
        assert_eq!(live.value("totp"), "JBSWY3DPEHPK3PXP");
        assert!(live.tags.iter().any(|tag| tag == "work"));
        assert!(body.list("").iter().all(|row| row.id == kept));
        let trashed = body.items.iter().find(|item| item.id != kept).unwrap();
        assert!(trashed.deleted);
        assert!(trashed.deleted_at.is_some());
        assert_eq!(body.list_trash(30).len(), 1);
    }
}
