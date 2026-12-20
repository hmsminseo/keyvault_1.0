//! Previous passwords kept on a login or a password item.
//!
//! The field value is JSON: `[{"replaced_ms":0,"password":"..."}]`. Newest
//! first. At most five entries. A missing or empty field is an empty list.
//! Sharing never includes this field.

use serde::{Deserialize, Serialize};
use zeroize::Zeroize;

use super::error::Error;
use super::vault::Field;

pub(crate) const HISTORY_KEY: &str = "password_history";
pub(crate) const HISTORY_CAP: usize = 5;

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
pub(crate) struct HistoryEntry {
    pub(crate) replaced_ms: i64,
    pub(crate) password: String,
}

impl Drop for HistoryEntry {
    fn drop(&mut self) {
        self.password.zeroize();
    }
}

pub(crate) fn parse(raw: &str) -> Vec<HistoryEntry> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Vec::new();
    }
    let Ok(mut entries) = serde_json::from_str::<Vec<HistoryEntry>>(trimmed) else {
        return Vec::new();
    };
    normalize(&mut entries);
    entries
}

pub(crate) fn encode(entries: &[HistoryEntry]) -> String {
    if entries.is_empty() {
        return String::new();
    }
    serde_json::to_string(entries).unwrap_or_default()
}

pub(crate) fn field_value(fields: &[Field]) -> &str {
    fields
        .iter()
        .find(|field| field.key == HISTORY_KEY)
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

pub(crate) fn set_history(fields: &mut [Field], entries: &[HistoryEntry]) {
    if let Some(field) = fields.iter_mut().find(|field| field.key == HISTORY_KEY) {
        field.value.zeroize();
        field.value = encode(entries);
        field.sensitive = true;
    }
}

/// Push [previous] when the password actually changed. Unchanged passwords
/// leave the list alone. Empty previous passwords are not stored.
pub(crate) fn record_change(
    previous_password: &str,
    previous_history: &str,
    next_password: &str,
    now_ms: i64,
) -> Vec<HistoryEntry> {
    let mut entries = parse(previous_history);
    if previous_password.is_empty() || previous_password == next_password {
        return entries;
    }
    entries.insert(
        0,
        HistoryEntry {
            replaced_ms: now_ms,
            password: previous_password.to_string(),
        },
    );
    cap(&mut entries);
    entries
}

/// Union two lists by timestamp, newest first, then cap at five.
pub(crate) fn union(left: &str, right: &str) -> Vec<HistoryEntry> {
    let mut entries = parse(left);
    for entry in parse(right) {
        if entries
            .iter()
            .any(|own| own.replaced_ms == entry.replaced_ms && own.password == entry.password)
        {
            continue;
        }
        entries.push(entry);
    }
    normalize(&mut entries);
    entries
}

pub(crate) fn restore_at(
    current_password: &str,
    history: &str,
    index: usize,
    now_ms: i64,
) -> Result<(String, Vec<HistoryEntry>), Error> {
    let mut entries = parse(history);
    if index >= entries.len() {
        return Err(Error::NotFound);
    }
    let restored = entries.remove(index).password.clone();
    if !current_password.is_empty() && current_password != restored {
        entries.insert(
            0,
            HistoryEntry {
                replaced_ms: now_ms,
                password: current_password.to_string(),
            },
        );
    }
    cap(&mut entries);
    Ok((restored, entries))
}

fn normalize(entries: &mut Vec<HistoryEntry>) {
    entries.retain(|entry| !entry.password.is_empty());
    entries.sort_by(|left, right| {
        right
            .replaced_ms
            .cmp(&left.replaced_ms)
            .then(left.password.cmp(&right.password))
    });
    entries.dedup_by(|left, right| {
        left.replaced_ms == right.replaced_ms && left.password == right.password
    });
    cap(entries);
}

fn cap(entries: &mut Vec<HistoryEntry>) {
    if entries.len() > HISTORY_CAP {
        entries.truncate(HISTORY_CAP);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn unchanged_password_does_not_grow_history() {
        let kept = record_change("same", "", "same", 10);
        assert!(kept.is_empty());
        let kept = record_change("", "", "new", 10);
        assert!(kept.is_empty());
    }

    #[test]
    fn a_change_stores_the_previous_password_and_caps_at_five() {
        let mut history = String::new();
        let mut current = "p0".to_string();
        for step in 1..=7 {
            let next = format!("p{step}");
            let entries = record_change(&current, &history, &next, step * 1_000);
            history = encode(&entries);
            current = next;
        }
        let entries = parse(&history);
        assert_eq!(entries.len(), 5);
        assert_eq!(entries[0].password, "p6");
        assert_eq!(entries[0].replaced_ms, 7_000);
        assert_eq!(entries[4].password, "p2");
        assert_eq!(entries[4].replaced_ms, 3_000);
        for pair in entries.windows(2) {
            assert!(pair[0].replaced_ms >= pair[1].replaced_ms);
        }
    }

    #[test]
    fn union_keeps_the_newest_five_from_both_sides() {
        let left = encode(&[
            HistoryEntry {
                replaced_ms: 50,
                password: "local-new".to_string(),
            },
            HistoryEntry {
                replaced_ms: 10,
                password: "local-old".to_string(),
            },
        ]);
        let right = encode(&[
            HistoryEntry {
                replaced_ms: 40,
                password: "remote-new".to_string(),
            },
            HistoryEntry {
                replaced_ms: 30,
                password: "remote-mid".to_string(),
            },
            HistoryEntry {
                replaced_ms: 20,
                password: "remote-old".to_string(),
            },
            HistoryEntry {
                replaced_ms: 5,
                password: "remote-oldest".to_string(),
            },
        ]);
        let merged = union(&left, &right);
        assert_eq!(merged.len(), 5);
        assert_eq!(merged[0].password, "local-new");
        assert_eq!(merged[4].password, "local-old");
        assert!(!merged.iter().any(|entry| entry.password == "remote-oldest"));
    }

    #[test]
    fn restore_puts_the_current_password_into_history() {
        let history = encode(&[
            HistoryEntry {
                replaced_ms: 20,
                password: "older".to_string(),
            },
            HistoryEntry {
                replaced_ms: 10,
                password: "oldest".to_string(),
            },
        ]);
        let (restored, entries) = restore_at("current", &history, 0, 30).unwrap();
        assert_eq!(restored, "older");
        assert_eq!(entries[0].password, "current");
        assert_eq!(entries[0].replaced_ms, 30);
        assert_eq!(entries[1].password, "oldest");
        assert!(restore_at("current", &history, 9, 30).is_err());
    }

    #[test]
    fn damaged_json_is_treated_as_empty() {
        assert!(parse("{not json").is_empty());
        assert!(parse("").is_empty());
    }
}
