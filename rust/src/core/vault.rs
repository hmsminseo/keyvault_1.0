//! Merge-friendly vault body.
//!
//! Each login has a stable UUID, a revision counter, and a modified timestamp.
//! Deletes become tombstones so a later sync can tell a peer that the item is
//! gone. Merge rules, in order:
//!
//! 1. Items match on UUID.
//! 2. The higher revision wins.
//! 3. If the revision is equal, the later `modified_ms` wins.
//! 4. If those are also equal, the lexicographically greater canonical JSON
//!    wins, so two devices always compute the same result.
//! 5. A winning tombstone stays in the body. Lists hide it.
//! 6. Two bodies with different vault ids are not merged.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroize;

use super::error::Error;

pub(crate) const BODY_VERSION: u16 = 1;

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct VaultBody {
    pub(crate) v: u16,
    pub(crate) vault_id: String,
    pub(crate) items: Vec<Item>,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct Item {
    pub(crate) id: String,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
    pub(crate) deleted: bool,
    pub(crate) kind: String,
    pub(crate) login: Option<LoginData>,
}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct LoginData {
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) password: String,
    pub(crate) url: String,
    pub(crate) notes: String,
    pub(crate) totp: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct LoginDraft {
    pub(crate) id: Option<String>,
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) password: String,
    pub(crate) url: String,
    pub(crate) notes: String,
    pub(crate) totp: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ItemSummary {
    pub(crate) id: String,
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) url: String,
    pub(crate) has_totp: bool,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
}

#[derive(Clone, PartialEq, Eq)]
pub(crate) struct ItemDetail {
    pub(crate) id: String,
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) password: String,
    pub(crate) url: String,
    pub(crate) notes: String,
    pub(crate) totp: Option<String>,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
}

impl std::fmt::Debug for ItemDetail {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ItemDetail")
            .field("id", &self.id)
            .field("title", &self.title)
            .finish_non_exhaustive()
    }
}

pub(crate) fn wipe_secrets(body: &mut VaultBody) {
    for item in &mut body.items {
        if let Some(login) = &mut item.login {
            login.password.zeroize();
            login.notes.zeroize();
            if let Some(secret) = &mut login.totp {
                secret.zeroize();
            }
        }
    }
}

impl VaultBody {
    pub(crate) fn empty(vault_id: String) -> Self {
        Self {
            v: BODY_VERSION,
            vault_id,
            items: Vec::new(),
        }
    }

    pub(crate) fn upsert(&mut self, mut draft: LoginDraft, now_ms: i64) -> Result<String, Error> {
        let id = match draft.id.clone() {
            Some(id) if !id.is_empty() => id,
            _ => Uuid::new_v4().to_string(),
        };
        if let Some(existing) = self.items.iter_mut().find(|item| item.id == id) {
            existing.revision = existing.revision.saturating_add(1);
            existing.modified_ms = now_ms;
            existing.deleted = false;
            existing.kind = "login".to_string();
            existing.login = Some(login_from_draft(&draft));
            wipe_draft(&mut draft);
            return Ok(id);
        }
        self.items.push(Item {
            id: id.clone(),
            revision: 1,
            modified_ms: now_ms,
            deleted: false,
            kind: "login".to_string(),
            login: Some(login_from_draft(&draft)),
        });
        wipe_draft(&mut draft);
        Ok(id)
    }

    pub(crate) fn delete(&mut self, id: &str, now_ms: i64) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        item.deleted = true;
        item.login = None;
        Ok(())
    }

    pub(crate) fn list(&self, query: &str) -> Vec<ItemSummary> {
        let needle = query.trim().to_lowercase();
        let mut rows: Vec<ItemSummary> = self
            .items
            .iter()
            .filter(|item| !item.deleted && item.kind == "login")
            .filter(|item| needle.is_empty() || matches_query(item, &needle))
            .filter_map(summary_of)
            .collect();
        rows.sort_by(|a, b| {
            a.title
                .to_lowercase()
                .cmp(&b.title.to_lowercase())
                .then(a.id.cmp(&b.id))
        });
        rows
    }

    pub(crate) fn get(&self, id: &str) -> Result<ItemDetail, Error> {
        let item = self
            .items
            .iter()
            .find(|item| item.id == id && !item.deleted && item.kind == "login")
            .ok_or(Error::NotFound)?;
        detail_of(item).ok_or(Error::Damaged)
    }
}

#[allow(dead_code)] // Called by the Phase 2 sync boundary and by tests.
pub(crate) fn merge_bodies(local: &VaultBody, remote: &VaultBody) -> Result<VaultBody, Error> {
    if local.v != remote.v || local.vault_id != remote.vault_id {
        return Err(Error::VaultIdMismatch);
    }
    let mut chosen: BTreeMap<String, Item> = BTreeMap::new();
    for item in local.items.iter().chain(remote.items.iter()) {
        match chosen.get(&item.id) {
            None => {
                chosen.insert(item.id.clone(), item.clone());
            }
            Some(current) if prefer(item, current) => {
                chosen.insert(item.id.clone(), item.clone());
            }
            Some(_) => {}
        }
    }
    Ok(VaultBody {
        v: local.v,
        vault_id: local.vault_id.clone(),
        items: chosen.into_values().collect(),
    })
}

fn wipe_draft(draft: &mut LoginDraft) {
    draft.password.zeroize();
    draft.notes.zeroize();
    if let Some(secret) = &mut draft.totp {
        secret.zeroize();
    }
}

fn login_from_draft(draft: &LoginDraft) -> LoginData {
    LoginData {
        title: draft.title.clone(),
        username: draft.username.clone(),
        password: draft.password.clone(),
        url: draft.url.clone(),
        notes: draft.notes.clone(),
        totp: draft.totp.clone(),
    }
}

fn summary_of(item: &Item) -> Option<ItemSummary> {
    let login = item.login.as_ref()?;
    Some(ItemSummary {
        id: item.id.clone(),
        title: login.title.clone(),
        username: login.username.clone(),
        url: login.url.clone(),
        has_totp: login.totp.as_ref().is_some_and(|s| !s.is_empty()),
        revision: item.revision,
        modified_ms: item.modified_ms,
    })
}

fn detail_of(item: &Item) -> Option<ItemDetail> {
    let login = item.login.as_ref()?;
    Some(ItemDetail {
        id: item.id.clone(),
        title: login.title.clone(),
        username: login.username.clone(),
        password: login.password.clone(),
        url: login.url.clone(),
        notes: login.notes.clone(),
        totp: login.totp.clone(),
        revision: item.revision,
        modified_ms: item.modified_ms,
    })
}

fn matches_query(item: &Item, needle: &str) -> bool {
    let Some(login) = item.login.as_ref() else {
        return false;
    };
    let mut fields = vec![
        login.title.to_lowercase(),
        login.username.to_lowercase(),
        login.password.to_lowercase(),
        login.url.to_lowercase(),
        login.notes.to_lowercase(),
    ];
    if let Some(secret) = &login.totp {
        fields.push(secret.to_lowercase());
    }
    let found = fields.iter().any(|field| field.contains(needle));
    for field in &mut fields {
        field.zeroize();
    }
    found
}

fn prefer(candidate: &Item, current: &Item) -> bool {
    if candidate.revision != current.revision {
        return candidate.revision > current.revision;
    }
    if candidate.modified_ms != current.modified_ms {
        return candidate.modified_ms > current.modified_ms;
    }
    canonical_greater(candidate, current)
}

fn canonical_greater(candidate: &Item, current: &Item) -> bool {
    let mut left = serde_json::to_vec(candidate).unwrap_or_default();
    let mut right = serde_json::to_vec(current).unwrap_or_default();
    let result = left > right;
    left.zeroize();
    right.zeroize();
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    fn draft(title: &str) -> LoginDraft {
        LoginDraft {
            id: None,
            title: title.to_string(),
            username: "ada@example.com".to_string(),
            password: "secret-value".to_string(),
            url: "https://example.com".to_string(),
            notes: "note".to_string(),
            totp: None,
        }
    }

    #[test]
    fn upsert_bumps_revision_and_delete_leaves_a_tombstone() {
        let mut body = VaultBody::empty("vault".to_string());
        let id = body.upsert(draft("Bank"), 1_000).unwrap();
        assert_eq!(body.get(&id).unwrap().revision, 1);
        body.upsert(
            LoginDraft {
                id: Some(id.clone()),
                title: "Bank".to_string(),
                username: "ada@example.com".to_string(),
                password: "new-secret".to_string(),
                url: "https://example.com".to_string(),
                notes: String::new(),
                totp: Some("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ".to_string()),
            },
            2_000,
        )
        .unwrap();
        assert_eq!(body.get(&id).unwrap().revision, 2);
        assert_eq!(body.get(&id).unwrap().password, "new-secret");
        body.delete(&id, 3_000).unwrap();
        assert!(matches!(body.get(&id), Err(Error::NotFound)));
        assert!(body.list("").is_empty());
        let tomb = body.items.iter().find(|item| item.id == id).unwrap();
        assert!(tomb.deleted);
        assert_eq!(tomb.revision, 3);
        assert!(tomb.login.is_none());
    }

    #[test]
    fn search_matches_password_title_and_notes_not_deleted_items() {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(draft("Bank"), 1).unwrap();
        let other = body
            .upsert(
                LoginDraft {
                    id: None,
                    title: "Mail".to_string(),
                    username: "ada@example.com".to_string(),
                    password: "hunter2-unique".to_string(),
                    url: "https://mail.example".to_string(),
                    notes: "vacation house".to_string(),
                    totp: Some("SECRETKEY".to_string()),
                },
                1,
            )
            .unwrap();
        assert_eq!(body.list("hunter2").len(), 1);
        assert_eq!(body.list("vacation").len(), 1);
        assert_eq!(body.list("SECRETKEY").len(), 1);
        assert_eq!(body.list("bank").len(), 1);
        body.delete(&other, 2).unwrap();
        assert!(body.list("hunter2").is_empty());
    }

    #[test]
    fn merge_prefers_revision_then_time_then_canonical_bytes() {
        let mut local = VaultBody::empty("same".to_string());
        let mut remote = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Local"), 10).unwrap();
        remote
            .upsert(
                LoginDraft {
                    id: Some(id.clone()),
                    ..draft("Remote")
                },
                10,
            )
            .unwrap();
        remote.items[0].revision = 2;
        let merged = merge_bodies(&local, &remote).unwrap();
        assert_eq!(merged.items.len(), 1);
        assert_eq!(merged.items[0].login.as_ref().unwrap().title, "Remote");

        local.items[0].revision = 2;
        local.items[0].modified_ms = 50;
        remote.items[0].modified_ms = 40;
        let merged = merge_bodies(&local, &remote).unwrap();
        assert_eq!(merged.items[0].login.as_ref().unwrap().title, "Local");

        local.items[0].modified_ms = 40;
        let merged = merge_bodies(&local, &remote).unwrap();
        let again = merge_bodies(&remote, &local).unwrap();
        assert_eq!(
            merged.items[0].login.as_ref().unwrap().title,
            again.items[0].login.as_ref().unwrap().title
        );
    }

    #[test]
    fn merge_keeps_the_winning_tombstone_and_rejects_other_vaults() {
        let mut local = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Bank"), 1).unwrap();
        let mut remote = local.clone();
        remote.delete(&id, 5).unwrap();
        let merged = merge_bodies(&local, &remote).unwrap();
        assert!(merged.items[0].deleted);
        assert!(merged.list("").is_empty());

        remote.vault_id = "other".to_string();
        assert!(matches!(
            merge_bodies(&local, &remote),
            Err(Error::VaultIdMismatch)
        ));
    }
}
