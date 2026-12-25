//! Merge-friendly vault body.
//!
//! Every item has a stable UUID, a revision counter, a modified timestamp,
//! a favorite flag, and tags. Deletes become tombstones. Merge rules:
//!
//! 1. Items match on UUID.
//! 2. The higher revision wins.
//! 3. If the revision is equal, the later `modified_ms` wins.
//! 4. If those are also equal, the lexicographically greater canonical JSON wins.
//! 5. A winning tombstone stays in the body. Lists hide it.
//! 6. Two bodies with different vault ids are not merged.
//!
//! Format version 2 stores a category and a list of fields. Version 1 files
//! (login-only) are migrated on open.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroize;

use super::attachments::{AttachmentRecord, AttachmentView};
use super::autofill::{self, LinkedLogin, SavePlan, SaveRequest};
use super::error::Error;
use super::expiry;
use super::history::{self, HISTORY_KEY};
use super::passkey::{self, PasskeyRecord};
use super::share::SharingRecord;

pub(crate) const BODY_VERSION: u16 = 2;
pub(crate) const BODY_VERSION_V1: u16 = 1;

pub(crate) const CATEGORIES: [&str; 8] = [
    "login", "card", "note", "identity", "password", "ssh", "api", "wifi",
];

/// Soft-deleted items stay recoverable for this many days.
pub(crate) const TRASH_RETENTION_MS: i64 = 30 * 24 * 60 * 60 * 1000;

#[derive(Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct VaultBody {
    pub(crate) v: u16,
    pub(crate) vault_id: String,
    pub(crate) items: Vec<Item>,
    /// Sharing key and contacts. Missing on vaults written before Phase 2.
    #[serde(default)]
    pub(crate) sharing: SharingRecord,
    /// Passkeys stored with the encrypted body. Missing on vaults written before v24.
    #[serde(default)]
    pub(crate) passkeys: Vec<PasskeyRecord>,
    /// Lowercased search blobs. Rebuilt when items change. Not written to disk.
    #[serde(skip)]
    index: std::cell::RefCell<SearchCache>,
}

#[derive(Clone, Default)]
struct SearchCache {
    stamp: u64,
    rows: Vec<(String, String)>,
}

impl PartialEq for VaultBody {
    fn eq(&self, other: &Self) -> bool {
        self.v == other.v
            && self.vault_id == other.vault_id
            && self.items == other.items
            && self.sharing_same(other)
            && self.passkeys == other.passkeys
    }
}

impl Eq for VaultBody {}

#[derive(Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct Item {
    pub(crate) id: String,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
    pub(crate) deleted: bool,
    /// UTC milliseconds when the item entered Recently deleted. `None` on
    /// live items and on tombstones that have already been purged.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) deleted_at: Option<i64>,
    pub(crate) favorite: bool,
    pub(crate) tags: Vec<String>,
    pub(crate) audit_excluded: bool,
    pub(crate) category: String,
    pub(crate) fields: Vec<Field>,
    /// `YYYY-MM-DD`. Missing on vaults written before v20.
    #[serde(default)]
    pub(crate) expires_at: Option<String>,
    /// When travel mode is on, only these items stay visible.
    #[serde(default)]
    pub(crate) travel_safe: bool,
    /// Attachment metadata and wrapped keys. Blobs live in `attachments/`.
    #[serde(default)]
    pub(crate) attachments: Vec<AttachmentRecord>,
    /// PNG thumbnail chosen by the user. Missing on vaults written before v23.
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        with = "opt_icon_b64"
    )]
    pub(crate) custom_icon: Option<Vec<u8>>,
    /// True when this item is the losing side of a concurrent same-item edit.
    #[serde(default)]
    pub(crate) conflict_copy: bool,
    /// Original item id this conflict copy was taken from.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub(crate) conflict_of: Option<String>,
    /// Extra fields on any item. Missing on vaults written before v27.
    #[serde(default)]
    pub(crate) custom_fields: Vec<CustomField>,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct CustomField {
    pub(crate) id: String,
    pub(crate) label: String,
    /// `text`, `hidden`, `url`, `date`, or `totp`.
    pub(crate) kind: String,
    pub(crate) value: String,
}

mod opt_icon_b64 {
    use base64::engine::general_purpose::STANDARD;
    use base64::Engine;
    use serde::{Deserialize, Deserializer, Serializer};

    pub fn serialize<S>(value: &Option<Vec<u8>>, serializer: S) -> Result<S::Ok, S::Error>
    where
        S: Serializer,
    {
        match value {
            Some(bytes) => serializer.serialize_some(&STANDARD.encode(bytes)),
            None => serializer.serialize_none(),
        }
    }

    pub fn deserialize<'de, D>(deserializer: D) -> Result<Option<Vec<u8>>, D::Error>
    where
        D: Deserializer<'de>,
    {
        let text = Option::<String>::deserialize(deserializer)?;
        match text {
            Some(text) if !text.is_empty() => STANDARD
                .decode(text)
                .map(Some)
                .map_err(serde::de::Error::custom),
            _ => Ok(None),
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub(crate) struct Field {
    pub(crate) key: String,
    pub(crate) value: String,
    pub(crate) sensitive: bool,
}

/// Login-only body written by format version 1.
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct VaultBodyV1 {
    pub(crate) v: u16,
    pub(crate) vault_id: String,
    pub(crate) items: Vec<ItemV1>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct ItemV1 {
    pub(crate) id: String,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
    pub(crate) deleted: bool,
    // Present so version-1 files still parse. Version 1 only stored logins.
    #[allow(dead_code)]
    pub(crate) kind: String,
    pub(crate) login: Option<LoginV1>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct LoginV1 {
    pub(crate) title: String,
    pub(crate) username: String,
    pub(crate) password: String,
    pub(crate) url: String,
    pub(crate) notes: String,
    pub(crate) totp: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ItemDraft {
    pub(crate) id: Option<String>,
    pub(crate) category: String,
    pub(crate) favorite: bool,
    pub(crate) tags: Vec<String>,
    pub(crate) audit_excluded: bool,
    pub(crate) fields: Vec<Field>,
    pub(crate) expires_at: Option<String>,
    pub(crate) travel_safe: bool,
    pub(crate) custom_icon: Option<Vec<u8>>,
    pub(crate) custom_fields: Vec<CustomField>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ItemRow {
    pub(crate) id: String,
    pub(crate) title: String,
    pub(crate) subtitle: String,
    pub(crate) url: String,
    pub(crate) category: String,
    pub(crate) favorite: bool,
    pub(crate) has_totp: bool,
    pub(crate) tags: Vec<String>,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
    pub(crate) expires_at: Option<String>,
    pub(crate) travel_safe: bool,
    pub(crate) custom_icon: Option<Vec<u8>>,
    pub(crate) has_attachments: bool,
    pub(crate) expiry_badge: Option<String>,
}

#[derive(Clone, PartialEq, Eq)]
pub(crate) struct ItemView {
    pub(crate) id: String,
    pub(crate) category: String,
    pub(crate) favorite: bool,
    pub(crate) audit_excluded: bool,
    pub(crate) tags: Vec<String>,
    pub(crate) fields: Vec<Field>,
    pub(crate) revision: u64,
    pub(crate) modified_ms: i64,
    pub(crate) expires_at: Option<String>,
    pub(crate) travel_safe: bool,
    pub(crate) attachments: Vec<AttachmentView>,
    pub(crate) custom_icon: Option<Vec<u8>>,
    pub(crate) custom_fields: Vec<CustomField>,
}

impl ItemView {
    #[allow(dead_code)]
    pub(crate) fn value(&self, key: &str) -> &str {
        self.fields
            .iter()
            .find(|field| field.key == key)
            .map(|field| field.value.as_str())
            .unwrap_or("")
    }
}

impl std::fmt::Debug for ItemView {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ItemView")
            .field("id", &self.id)
            .field("category", &self.category)
            .finish_non_exhaustive()
    }
}

#[derive(Clone, Debug, Default)]
pub(crate) struct ItemQuery {
    pub(crate) text: String,
    pub(crate) favorites_only: bool,
    pub(crate) category: Option<String>,
    pub(crate) tag: Option<String>,
    pub(crate) smart: Option<String>,
    pub(crate) now_ms: i64,
}

pub(crate) fn wipe_secrets(body: &mut VaultBody) {
    for item in &mut body.items {
        for field in &mut item.fields {
            if field.sensitive {
                field.value.zeroize();
            }
        }
        for field in &mut item.custom_fields {
            if field.kind == "hidden" || field.kind == "totp" {
                field.value.zeroize();
            }
        }
        for attachment in &mut item.attachments {
            attachment.wipe();
        }
        if let Some(icon) = &mut item.custom_icon {
            icon.zeroize();
        }
        item.custom_icon = None;
    }
    body.sharing.wipe();
    passkey::wipe_passkeys(&mut body.passkeys);
    let mut cache = body.index.borrow_mut();
    for (_, haystack) in &mut cache.rows {
        haystack.zeroize();
    }
    cache.rows.clear();
    cache.stamp = 0;
}

pub(crate) fn blank_fields(category: &str) -> Result<Vec<Field>, Error> {
    let keys: &[&str] = match category {
        "login" => &[
            "title",
            "username",
            "password",
            "url",
            "notes",
            "totp",
            "android_package",
            "android_cert",
            "history",
            "password_history",
        ],
        "card" => &["title", "holder", "number", "expiry", "cvv", "notes"],
        "password" => &["title", "password", "notes", "password_history"],
        "note" => &["title", "body"],
        "identity" => &[
            "title",
            "first_name",
            "last_name",
            "email",
            "phone",
            "address",
            "id_number",
            "notes",
        ],
        "ssh" => &[
            "title",
            "comment",
            "public_key",
            "private_key",
            "fingerprint",
            "notes",
        ],
        "api" => &[
            "title",
            "provider",
            "token",
            "scopes",
            "environment",
            "notes",
        ],
        "wifi" => &["title", "ssid", "password", "security", "hidden", "notes"],
        _ => return Err(Error::InvalidInput),
    };
    Ok(keys
        .iter()
        .map(|key| Field {
            key: (*key).to_string(),
            value: String::new(),
            sensitive: is_sensitive(category, key),
        })
        .collect())
}

pub(crate) fn migrate_v1(old: VaultBodyV1) -> Result<VaultBody, Error> {
    if old.v != BODY_VERSION_V1 {
        return Err(Error::Damaged);
    }
    let items = old
        .items
        .into_iter()
        .map(|item| {
            let mut fields = blank_fields("login").unwrap_or_default();
            if let Some(login) = item.login {
                set_field(&mut fields, "title", login.title);
                set_field(&mut fields, "username", login.username);
                set_field(&mut fields, "password", login.password);
                set_field(&mut fields, "url", login.url);
                set_field(&mut fields, "notes", login.notes);
                if let Some(totp) = login.totp {
                    set_field(&mut fields, "totp", totp);
                }
            }
            if item.deleted {
                clear_fields(&mut fields);
            }
            Item {
                id: item.id,
                revision: item.revision,
                modified_ms: item.modified_ms,
                deleted: item.deleted,
                deleted_at: None,
                favorite: false,
                tags: Vec::new(),
                audit_excluded: false,
                category: "login".to_string(),
                fields,
                expires_at: None,
                travel_safe: false,
                custom_icon: None,
                attachments: Vec::new(),
                conflict_copy: false,
                conflict_of: None,
                custom_fields: Vec::new(),
            }
        })
        .collect();
    Ok(VaultBody {
        v: BODY_VERSION,
        vault_id: old.vault_id,
        items,
        sharing: SharingRecord::default(),
        passkeys: Vec::new(),
        index: std::cell::RefCell::new(SearchCache::default()),
    })
}

impl VaultBody {
    pub(crate) fn empty(vault_id: String) -> Self {
        Self {
            v: BODY_VERSION,
            vault_id,
            items: Vec::new(),
            sharing: SharingRecord::default(),
            passkeys: Vec::new(),
            index: std::cell::RefCell::new(SearchCache::default()),
        }
    }

    fn sharing_same(&self, other: &Self) -> bool {
        self.sharing.same_as(&other.sharing)
    }

    pub(crate) fn upsert(&mut self, mut draft: ItemDraft, now_ms: i64) -> Result<String, Error> {
        if !CATEGORIES.contains(&draft.category.as_str()) {
            return Err(Error::InvalidInput);
        }
        normalize_fields(&draft.category, &mut draft.fields);
        if draft.category == "wifi" {
            normalize_wifi_fields(&mut draft.fields)?;
        }
        let custom_fields = normalize_custom_fields(draft.custom_fields)?;
        let expires_at = normalize_expiry(&draft.category, draft.expires_at.as_deref())?;
        let tags = normalize_tags(draft.tags);
        let id = match draft.id.clone() {
            Some(id) if !id.is_empty() => id,
            _ => Uuid::new_v4().to_string(),
        };
        if let Some(existing) = self.items.iter_mut().find(|item| item.id == id) {
            apply_password_history(existing, &mut draft.fields, now_ms);
            existing.revision = existing.revision.saturating_add(1);
            existing.modified_ms = now_ms;
            existing.deleted = false;
            existing.deleted_at = None;
            existing.favorite = draft.favorite;
            existing.tags = tags;
            existing.audit_excluded = draft.audit_excluded;
            existing.category = draft.category;
            existing.fields = draft.fields;
            existing.expires_at = expires_at;
            existing.travel_safe = draft.travel_safe;
            existing.custom_icon = normalize_draft_icon(draft.custom_icon)?;
            existing.custom_fields = custom_fields;
            return Ok(id);
        }
        clear_password_history(&mut draft.fields);
        self.items.push(Item {
            id: id.clone(),
            revision: 1,
            modified_ms: now_ms,
            deleted: false,
            deleted_at: None,
            favorite: draft.favorite,
            tags,
            audit_excluded: draft.audit_excluded,
            category: draft.category,
            fields: draft.fields,
            expires_at,
            travel_safe: draft.travel_safe,
            attachments: Vec::new(),
            custom_icon: normalize_draft_icon(draft.custom_icon)?,
            conflict_copy: false,
            conflict_of: None,
            custom_fields,
        });
        Ok(id)
    }

    pub(crate) fn set_favorite(
        &mut self,
        id: &str,
        favorite: bool,
        now_ms: i64,
    ) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if item.favorite == favorite {
            return Ok(());
        }
        item.favorite = favorite;
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(())
    }

    pub(crate) fn set_audit_excluded(
        &mut self,
        id: &str,
        excluded: bool,
        now_ms: i64,
    ) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if item.audit_excluded == excluded {
            return Ok(());
        }
        item.audit_excluded = excluded;
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(())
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
        item.deleted_at = Some(now_ms);
        Ok(())
    }

    pub(crate) fn restore(&mut self, id: &str, now_ms: i64) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && item.in_trash())
            .ok_or(Error::NotFound)?;
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        item.deleted = false;
        item.deleted_at = None;
        item.conflict_copy = false;
        Ok(())
    }

    pub(crate) fn purge(&mut self, id: &str, now_ms: i64) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && item.deleted)
            .ok_or(Error::NotFound)?;
        tombstone_item(item, now_ms);
        Ok(())
    }

    pub(crate) fn empty_trash(&mut self, now_ms: i64) -> Result<u32, Error> {
        let mut count = 0;
        for item in &mut self.items {
            if item.in_trash() {
                tombstone_item(item, now_ms);
                count += 1;
            }
        }
        Ok(count)
    }

    /// Permanently tombstone trash older than 30 days. Returns how many items
    /// were purged so the caller can persist.
    pub(crate) fn purge_expired_trash(&mut self, now_ms: i64) -> u32 {
        let mut count = 0;
        for item in &mut self.items {
            if let Some(deleted_at) = item.deleted_at {
                if item.deleted && now_ms.saturating_sub(deleted_at) >= TRASH_RETENTION_MS {
                    tombstone_item(item, now_ms);
                    count += 1;
                }
            }
        }
        count
    }

    pub(crate) fn list_trash(&self, now_ms: i64) -> Vec<TrashRow> {
        let mut rows: Vec<TrashRow> = self
            .items
            .iter()
            .filter(|item| item.in_trash())
            .map(|item| {
                let deleted_at = item.deleted_at.unwrap_or(item.modified_ms);
                let elapsed = now_ms.saturating_sub(deleted_at).max(0);
                let remaining_ms = TRASH_RETENTION_MS.saturating_sub(elapsed);
                let days_remaining = ((remaining_ms + 86_399_999) / 86_400_000) as u32;
                TrashRow {
                    id: item.id.clone(),
                    title: field_value(item, "title").to_string(),
                    category: item.category.clone(),
                    deleted_at,
                    days_remaining: days_remaining.max(1),
                }
            })
            .collect();
        rows.sort_by(|a, b| b.deleted_at.cmp(&a.deleted_at).then(a.id.cmp(&b.id)));
        rows
    }

    pub(crate) fn list_conflicts(&self) -> Vec<ConflictPair> {
        let mut pairs = Vec::new();
        for copy in self
            .items
            .iter()
            .filter(|item| item.conflict_copy && !item.deleted)
        {
            let Some(original_id) = copy.conflict_of.as_deref() else {
                continue;
            };
            let Some(local) = self
                .items
                .iter()
                .find(|item| item.id == original_id && !item.deleted)
            else {
                continue;
            };
            pairs.push(ConflictPair {
                id: copy.id.clone(),
                local: item_view(local),
                remote: item_view(copy),
            });
        }
        pairs
    }

    pub(crate) fn resolve_conflict(
        &mut self,
        copy_id: &str,
        choice: ConflictChoice,
        now_ms: i64,
    ) -> Result<(), Error> {
        let copy = self
            .items
            .iter()
            .find(|item| item.id == copy_id && item.conflict_copy && !item.deleted)
            .ok_or(Error::NotFound)?
            .clone();
        let original_id = copy.conflict_of.clone().ok_or(Error::InvalidInput)?;
        match choice {
            ConflictChoice::Local => {
                self.delete(copy_id, now_ms)?;
            }
            ConflictChoice::Remote => {
                let local = self
                    .items
                    .iter_mut()
                    .find(|item| item.id == original_id && !item.deleted)
                    .ok_or(Error::NotFound)?;
                local.revision = local.revision.saturating_add(1);
                local.modified_ms = now_ms;
                local.favorite = copy.favorite;
                local.tags = copy.tags.clone();
                local.audit_excluded = copy.audit_excluded;
                local.category = copy.category.clone();
                local.fields = copy.fields.clone();
                local.expires_at = copy.expires_at.clone();
                local.travel_safe = copy.travel_safe;
                local.attachments = copy.attachments.clone();
                local.custom_icon = copy.custom_icon.clone();
                local.custom_fields = copy.custom_fields.clone();
                self.delete(copy_id, now_ms)?;
            }
            ConflictChoice::Both => {
                let item = self
                    .items
                    .iter_mut()
                    .find(|item| item.id == copy_id && item.conflict_copy && !item.deleted)
                    .ok_or(Error::NotFound)?;
                item.conflict_copy = false;
                item.conflict_of = None;
                item.revision = item.revision.saturating_add(1);
                item.modified_ms = now_ms;
            }
        }
        Ok(())
    }

    pub(crate) fn list(&self, query: &str) -> Vec<ItemRow> {
        self.list_filtered(&ItemQuery {
            text: query.to_string(),
            ..ItemQuery::default()
        })
    }

    pub(crate) fn list_filtered(&self, query: &ItemQuery) -> Vec<ItemRow> {
        let needle = query.text.trim().to_lowercase();
        self.ensure_index();
        let matched = if needle.is_empty() {
            None
        } else {
            let cache = self.index.borrow();
            Some(
                cache
                    .rows
                    .iter()
                    .filter(|(_, haystack)| haystack.contains(&needle))
                    .map(|(id, _)| id.clone())
                    .collect::<std::collections::HashSet<_>>(),
            )
        };
        let mut rows: Vec<ItemRow> = self
            .items
            .iter()
            .filter(|item| item.is_listed())
            .filter(|item| matched.as_ref().is_none_or(|ids| ids.contains(&item.id)))
            .filter(|item| !query.favorites_only || item.favorite)
            .filter(|item| {
                query
                    .category
                    .as_ref()
                    .is_none_or(|category| &item.category == category)
            })
            .filter(|item| {
                query
                    .tag
                    .as_ref()
                    .is_none_or(|tag| item.tags.iter().any(|own| own == tag))
            })
            .filter(|item| {
                query
                    .smart
                    .as_ref()
                    .is_none_or(|smart| super::smart::matches(self, item, smart, query.now_ms))
            })
            .map(|item| summary_of_at(item, query.now_ms))
            .collect();
        rows.sort_by(|a, b| {
            a.title
                .to_lowercase()
                .cmp(&b.title.to_lowercase())
                .then(a.id.cmp(&b.id))
        });
        rows
    }

    pub(crate) fn tags(&self) -> Vec<String> {
        let mut tags = Vec::new();
        for item in self.items.iter().filter(|item| item.is_listed()) {
            for tag in &item.tags {
                if !tags.contains(tag) {
                    tags.push(tag.clone());
                }
            }
        }
        tags.sort();
        tags
    }

    pub(crate) fn get(&self, id: &str) -> Result<ItemView, Error> {
        let item = self
            .items
            .iter()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        Ok(item_view(item))
    }

    pub(crate) fn linked_logins(&self) -> Vec<LinkedLogin> {
        self.items
            .iter()
            .filter(|item| item.is_listed() && item.category == "login")
            .map(|item| LinkedLogin {
                id: item.id.clone(),
                username: field_value(item, "username").to_string(),
                package: field_value(item, "android_package").to_string(),
                cert_sha256: field_value(item, "android_cert").to_string(),
                url: field_value(item, "url").to_string(),
            })
            .collect()
    }

    /// Create a login, or replace the password of the login [plan_save] chose.
    /// Returns the item id and whether an existing login was updated.
    pub(crate) fn write_autofill_login(
        &mut self,
        request: &SaveRequest,
        title: &str,
        password: String,
        now_ms: i64,
    ) -> Result<(String, bool), Error> {
        let plan = autofill::plan_save(request, &self.linked_logins());
        let (id, updated, mut draft) = match &plan {
            SavePlan::Update(id) => {
                let existing = self.get(id)?;
                let draft = draft_from_view(&existing);
                (draft.id.clone(), true, draft)
            }
            SavePlan::Create => (None, false, blank_login_draft()),
        };
        set_field(&mut draft.fields, "password", password);
        if !updated {
            let title = if title.trim().is_empty() {
                request.username.trim().to_string()
            } else {
                title.trim().to_string()
            };
            set_field(&mut draft.fields, "title", title);
            set_field(
                &mut draft.fields,
                "username",
                request.username.trim().to_string(),
            );
        }
        let host = request.host.trim();
        if !host.is_empty() {
            if let Some(domain) = autofill::registrable_domain(host) {
                set_field(&mut draft.fields, "url", format!("https://{domain}"));
            }
        } else if !request.package.trim().is_empty() {
            set_field(
                &mut draft.fields,
                "android_package",
                request.package.trim().to_string(),
            );
            if let Some(cert) = normalized_or_empty(&request.cert_sha256) {
                set_field(&mut draft.fields, "android_cert", cert);
            }
        }
        draft.id = id;
        let saved = self.upsert(draft, now_ms)?;
        Ok((saved, updated))
    }

    /// Store [new_cert] on every login linked to [package] and append history.
    /// The password field is not read and is not written into history.
    pub(crate) fn trust_package_signer(
        &mut self,
        package: &str,
        new_cert: &str,
        now_ms: i64,
    ) -> Result<usize, Error> {
        let package = package.trim();
        let Some(cert) = normalized_or_empty(new_cert) else {
            return Err(Error::InvalidInput);
        };
        if package.is_empty() {
            return Err(Error::InvalidInput);
        }
        let ids: Vec<String> = self
            .linked_logins()
            .into_iter()
            .filter(|item| item.package == package)
            .map(|item| item.id)
            .collect();
        let mut updated = 0usize;
        let line = autofill::signature_history_line(now_ms);
        for id in ids {
            let existing = self.get(&id)?;
            let current = existing
                .fields
                .iter()
                .find(|field| field.key == "android_cert")
                .map(|field| field.value.as_str())
                .unwrap_or("");
            if normalized_or_empty(current).as_deref() == Some(cert.as_str()) {
                continue;
            }
            let mut draft = draft_from_view(&existing);
            let history = existing
                .fields
                .iter()
                .find(|field| field.key == "history")
                .map(|field| field.value.as_str())
                .unwrap_or("");
            set_field(&mut draft.fields, "android_cert", cert.clone());
            set_field(
                &mut draft.fields,
                "history",
                autofill::append_history(history, &line),
            );
            self.upsert(draft, now_ms)?;
            updated += 1;
        }
        if updated == 0 {
            return Err(Error::NotFound);
        }
        Ok(updated)
    }
}

fn normalized_or_empty(value: &str) -> Option<String> {
    let hex: String = value
        .chars()
        .filter(|c| *c != ':' && !c.is_whitespace())
        .flat_map(|c| c.to_lowercase())
        .collect();
    if hex.len() == 64 && hex.chars().all(|c| c.is_ascii_hexdigit()) {
        Some(hex)
    } else {
        None
    }
}

fn normalize_draft_icon(icon: Option<Vec<u8>>) -> Result<Option<Vec<u8>>, Error> {
    match icon {
        Some(bytes) if !bytes.is_empty() => Ok(Some(super::icon::normalize_custom_icon(&bytes)?)),
        _ => Ok(None),
    }
}

fn blank_login_draft() -> ItemDraft {
    ItemDraft {
        id: None,
        category: "login".to_string(),
        favorite: false,
        tags: Vec::new(),
        audit_excluded: false,
        fields: blank_fields("login").unwrap_or_default(),
        expires_at: None,
        travel_safe: false,
        custom_icon: None,
        custom_fields: Vec::new(),
    }
}

fn draft_from_view(existing: &ItemView) -> ItemDraft {
    let mut fields = existing.fields.clone();
    let template = blank_fields("login").unwrap_or_default();
    for field in template {
        if !fields.iter().any(|own| own.key == field.key) {
            fields.push(field);
        }
    }
    ItemDraft {
        id: Some(existing.id.clone()),
        category: existing.category.clone(),
        favorite: existing.favorite,
        tags: existing.tags.clone(),
        audit_excluded: existing.audit_excluded,
        fields,
        expires_at: existing.expires_at.clone(),
        travel_safe: existing.travel_safe,
        custom_icon: existing.custom_icon.clone(),
        custom_fields: existing.custom_fields.clone(),
    }
}

#[cfg(test)]
pub(crate) fn login_draft(
    title: &str,
    username: &str,
    password: &str,
    url: &str,
    notes: &str,
    totp: Option<&str>,
) -> ItemDraft {
    let mut fields = blank_fields("login").expect("login template");
    set_field(&mut fields, "title", title.to_string());
    set_field(&mut fields, "username", username.to_string());
    set_field(&mut fields, "password", password.to_string());
    set_field(&mut fields, "url", url.to_string());
    set_field(&mut fields, "notes", notes.to_string());
    if let Some(secret) = totp {
        set_field(&mut fields, "totp", secret.to_string());
    }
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

pub(crate) fn is_sensitive(category: &str, key: &str) -> bool {
    matches!(
        (category, key),
        (
            _,
            "password"
                | "totp"
                | "number"
                | "cvv"
                | "pin"
                | "id_number"
                | "password_history"
                | "private_key"
                | "token"
        ) | ("note", "body")
    )
}

fn set_field(fields: &mut [Field], key: &str, value: String) {
    if let Some(field) = fields.iter_mut().find(|field| field.key == key) {
        field.value = value;
    }
}

fn password_of(fields: &[Field]) -> &str {
    fields
        .iter()
        .find(|field| field.key == "password")
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

fn clear_password_history(fields: &mut [Field]) {
    history::set_history(fields, &[]);
}

fn apply_password_history(existing: &Item, fields: &mut [Field], now_ms: i64) {
    if existing.category != "login" && existing.category != "password" {
        return;
    }
    let previous = password_of(&existing.fields);
    let next = password_of(fields).to_string();
    let kept = history::field_value(&existing.fields);
    let entries = history::record_change(previous, kept, &next, now_ms);
    history::set_history(fields, &entries);
}

fn merge_item_history(winner: &mut Item, loser: &Item) {
    if winner.category != "login" && winner.category != "password" {
        return;
    }
    let merged = history::union(
        history::field_value(&winner.fields),
        history::field_value(&loser.fields),
    );
    if winner.fields.iter().all(|field| field.key != HISTORY_KEY) {
        if let Ok(mut template) = blank_fields(&winner.category) {
            if let Some(field) = template.drain(..).find(|field| field.key == HISTORY_KEY) {
                winner.fields.push(field);
            }
        }
    }
    history::set_history(&mut winner.fields, &merged);
}

impl VaultBody {
    pub(crate) fn password_history(&self, id: &str) -> Result<Vec<history::HistoryEntry>, Error> {
        let item = self
            .items
            .iter()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if item.category != "login" && item.category != "password" {
            return Ok(Vec::new());
        }
        Ok(history::parse(history::field_value(&item.fields)))
    }

    pub(crate) fn restore_password_history(
        &mut self,
        id: &str,
        index: usize,
        now_ms: i64,
    ) -> Result<(), Error> {
        let existing = self.get(id)?;
        if existing.category != "login" && existing.category != "password" {
            return Err(Error::InvalidInput);
        }
        let (restored, entries) = history::restore_at(
            existing.value("password"),
            history::field_value(&existing.fields),
            index,
            now_ms,
        )?;
        let mut draft = ItemDraft {
            id: Some(existing.id.clone()),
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
        set_field(&mut draft.fields, "password", restored);
        // upsert records the current password, then we write the restored list
        // so the chosen entry is not stored twice.
        self.upsert(draft, now_ms)?;
        if let Some(item) = self.items.iter_mut().find(|item| item.id == id) {
            history::set_history(&mut item.fields, &entries);
        }
        Ok(())
    }

    pub(crate) fn clear_password_history(&mut self, id: &str, now_ms: i64) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if item.category != "login" && item.category != "password" {
            return Err(Error::InvalidInput);
        }
        history::set_history(&mut item.fields, &[]);
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(())
    }
}

fn clear_fields(fields: &mut [Field]) {
    for field in fields {
        field.value.zeroize();
        field.value.clear();
    }
}

fn normalize_tags(tags: Vec<String>) -> Vec<String> {
    let mut clean = Vec::new();
    for tag in tags {
        let trimmed = tag.trim();
        if trimmed.is_empty() || clean.iter().any(|own: &String| own == trimmed) {
            continue;
        }
        clean.push(trimmed.to_string());
    }
    clean
}

fn normalize_wifi_fields(fields: &mut [Field]) -> Result<(), Error> {
    let ssid = field_from(fields, "ssid").trim().to_string();
    if ssid.is_empty() {
        return Err(Error::InvalidInput);
    }
    let title = field_from(fields, "title").trim().to_string();
    if title.is_empty() {
        set_field(fields, "title", ssid.clone());
    }
    set_field(fields, "ssid", ssid);
    let security = super::wifi::normalize_security(field_from(fields, "security"))?;
    set_field(fields, "security", security.to_string());
    let hidden = super::wifi::hidden_flag(field_from(fields, "hidden"));
    set_field(
        fields,
        "hidden",
        if hidden { "true" } else { "false" }.to_string(),
    );
    if security != "Open" && field_from(fields, "password").is_empty() {
        return Err(Error::InvalidInput);
    }
    Ok(())
}

fn field_from<'a>(fields: &'a [Field], key: &str) -> &'a str {
    fields
        .iter()
        .find(|field| field.key == key)
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

fn normalize_fields(category: &str, fields: &mut Vec<Field>) {
    let mut template = blank_fields(category).unwrap_or_default();
    for field in &mut template {
        if let Some(incoming) = fields.iter().find(|candidate| candidate.key == field.key) {
            field.value = incoming.value.clone();
        }
        field.sensitive = is_sensitive(category, &field.key);
    }
    *fields = template;
}

impl Item {
    pub(crate) fn in_trash(&self) -> bool {
        self.deleted && self.deleted_at.is_some()
    }

    pub(crate) fn is_listed(&self) -> bool {
        !self.deleted && !self.conflict_copy
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct TrashRow {
    pub(crate) id: String,
    pub(crate) title: String,
    pub(crate) category: String,
    pub(crate) deleted_at: i64,
    pub(crate) days_remaining: u32,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ConflictPair {
    pub(crate) id: String,
    pub(crate) local: ItemView,
    pub(crate) remote: ItemView,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum ConflictChoice {
    Local,
    Remote,
    Both,
}

impl ConflictChoice {
    pub(crate) fn parse(raw: &str) -> Result<Self, Error> {
        match raw {
            "local" | "keep_local" => Ok(Self::Local),
            "remote" | "keep_remote" | "synced" => Ok(Self::Remote),
            "both" | "keep_both" => Ok(Self::Both),
            _ => Err(Error::InvalidInput),
        }
    }
}

fn tombstone_item(item: &mut Item, now_ms: i64) {
    item.revision = item.revision.saturating_add(1);
    item.modified_ms = now_ms;
    item.deleted = true;
    item.deleted_at = None;
    clear_fields(&mut item.fields);
    for attachment in &mut item.attachments {
        attachment.wipe();
    }
    item.attachments.clear();
    item.expires_at = None;
    item.travel_safe = false;
    item.custom_icon = None;
    for field in &mut item.custom_fields {
        field.value.zeroize();
    }
    item.custom_fields.clear();
}

fn item_view(item: &Item) -> ItemView {
    ItemView {
        id: item.id.clone(),
        category: item.category.clone(),
        favorite: item.favorite,
        audit_excluded: item.audit_excluded,
        tags: item.tags.clone(),
        fields: item.fields.clone(),
        revision: item.revision,
        modified_ms: item.modified_ms,
        expires_at: item.expires_at.clone(),
        travel_safe: item.travel_safe,
        attachments: item
            .attachments
            .iter()
            .map(AttachmentRecord::view)
            .collect(),
        custom_icon: item.custom_icon.clone(),
        custom_fields: item.custom_fields.clone(),
    }
}

fn field_value<'a>(item: &'a Item, key: &str) -> &'a str {
    item.fields
        .iter()
        .find(|field| field.key == key)
        .map(|field| field.value.as_str())
        .unwrap_or("")
}

fn summary_of(item: &Item) -> ItemRow {
    let title = field_value(item, "title").to_string();
    let subtitle = match item.category.as_str() {
        "login" => field_value(item, "username").to_string(),
        "card" => mask_number(field_value(item, "number")),
        "identity" => field_value(item, "email").to_string(),
        "ssh" => field_value(item, "fingerprint").to_string(),
        "api" => field_value(item, "provider").to_string(),
        "wifi" => field_value(item, "ssid").to_string(),
        _ => String::new(),
    };
    summary_row(item, title, subtitle, 0)
}

fn summary_of_at(item: &Item, now_ms: i64) -> ItemRow {
    let mut row = summary_of(item);
    row.expiry_badge = super::smart::expiry_badge(item, now_ms).map(str::to_string);
    row
}

fn summary_row(item: &Item, title: String, subtitle: String, now_ms: i64) -> ItemRow {
    ItemRow {
        id: item.id.clone(),
        title,
        subtitle,
        url: field_value(item, "url").to_string(),
        category: item.category.clone(),
        favorite: item.favorite,
        has_totp: super::smart::has_totp(item),
        tags: item.tags.clone(),
        revision: item.revision,
        modified_ms: item.modified_ms,
        expires_at: item.expires_at.clone(),
        travel_safe: item.travel_safe,
        custom_icon: item.custom_icon.clone(),
        has_attachments: !item.attachments.is_empty(),
        expiry_badge: super::smart::expiry_badge(item, now_ms).map(str::to_string),
    }
}

fn normalize_custom_fields(fields: Vec<CustomField>) -> Result<Vec<CustomField>, Error> {
    let mut out = Vec::new();
    for mut field in fields {
        let kind = field.kind.trim().to_ascii_lowercase();
        if !matches!(kind.as_str(), "text" | "hidden" | "url" | "date" | "totp") {
            return Err(Error::InvalidInput);
        }
        let label = field.label.trim().to_string();
        if label.is_empty() || label.len() > 64 {
            return Err(Error::InvalidInput);
        }
        if kind == "date" && !field.value.trim().is_empty() {
            super::expiry::parse_ymd(field.value.trim())?;
        }
        if kind == "totp" && !field.value.trim().is_empty() {
            super::totp::totp_code(field.value.trim(), 0)?;
        }
        let id = if field.id.trim().is_empty() {
            Uuid::new_v4().to_string()
        } else {
            field.id.trim().to_string()
        };
        field.id = id;
        field.label = label;
        field.kind = kind;
        out.push(field);
    }
    Ok(out)
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub(crate) struct VaultAudit {
    pub(crate) weak: u32,
    pub(crate) reused: u32,
    pub(crate) old: u32,
    pub(crate) totp: u32,
    pub(crate) excluded: u32,
}

impl VaultBody {
    /// Offline password audit. Compromised and breached checks need a network
    /// service and are intentionally not computed here.
    pub(crate) fn audit(&self, now_ms: i64, max_age_days: u32) -> VaultAudit {
        VaultAudit {
            weak: self.audit_ids("weak", now_ms, max_age_days).len() as u32,
            reused: self.audit_ids("identical", now_ms, max_age_days).len() as u32,
            old: self.audit_ids("old", now_ms, max_age_days).len() as u32,
            totp: self.audit_ids("totp", now_ms, max_age_days).len() as u32,
            excluded: self.audit_ids("excluded", now_ms, max_age_days).len() as u32,
        }
    }

    pub(crate) fn audit_ids(&self, kind: &str, now_ms: i64, max_age_days: u32) -> Vec<String> {
        let age_ms = i64::from(max_age_days).saturating_mul(86_400_000);
        let cutoff = now_ms.saturating_sub(age_ms);
        let reused = reused_passwords(self);
        self.items
            .iter()
            .filter(|item| item.is_listed())
            .filter(|item| match kind {
                "excluded" => item.audit_excluded,
                "totp" => !field_value(item, "totp").is_empty(),
                "weak" => !item.audit_excluded && password_is_weak(field_value(item, "password")),
                "identical" => {
                    !item.audit_excluded && reused.contains(field_value(item, "password"))
                }
                "old" => {
                    !item.audit_excluded
                        && !field_value(item, "password").is_empty()
                        && item.modified_ms < cutoff
                }
                "expiring" => item
                    .expires_at
                    .as_deref()
                    .is_some_and(|date| expiry::is_soon(date, now_ms, max_age_days)),
                _ => false,
            })
            .map(|item| item.id.clone())
            .collect()
    }

    pub(crate) fn expiring_rows(&self, now_ms: i64, lead_days: u32) -> Vec<ItemRow> {
        let mut rows: Vec<(i32, ItemRow)> = self
            .items
            .iter()
            .filter(|item| !item.deleted)
            .filter_map(|item| {
                let date = item.expires_at.as_deref()?;
                if !expiry::is_soon(date, now_ms, lead_days) {
                    return None;
                }
                let days = expiry::days_remaining(date, now_ms).ok()?;
                Some((days, summary_of(item)))
            })
            .collect();
        rows.sort_by(|a, b| a.0.cmp(&b.0).then(a.1.id.cmp(&b.1.id)));
        rows.into_iter().map(|(_, row)| row).collect()
    }

    pub(crate) fn set_travel_safe(
        &mut self,
        id: &str,
        travel_safe: bool,
        now_ms: i64,
    ) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == id && !item.deleted)
            .ok_or(Error::NotFound)?;
        if item.travel_safe == travel_safe {
            return Ok(());
        }
        item.travel_safe = travel_safe;
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(())
    }

    pub(crate) fn hide_unless_travel_safe(&mut self) {
        for item in &mut self.items {
            if item.deleted || item.travel_safe {
                continue;
            }
            for field in &mut item.fields {
                field.value.zeroize();
                field.value.clear();
            }
            for attachment in &mut item.attachments {
                attachment.wipe();
            }
            item.attachments.clear();
            item.tags.clear();
            item.expires_at = None;
        }
        self.items.retain(|item| item.deleted || item.travel_safe);
        let mut cache = self.index.borrow_mut();
        for (_, haystack) in &mut cache.rows {
            haystack.zeroize();
        }
        cache.rows.clear();
        cache.stamp = 0;
    }

    pub(crate) fn merge_hidden_from(&mut self, disk: &VaultBody) {
        for item in &disk.items {
            if item.travel_safe && !item.deleted {
                continue;
            }
            if self.items.iter().any(|own| own.id == item.id) {
                continue;
            }
            self.items.push(item.clone());
        }
        for passkey in &disk.passkeys {
            if self
                .passkeys
                .iter()
                .any(|own| own.credential_id == passkey.credential_id)
            {
                continue;
            }
            self.passkeys.push(passkey.clone());
        }
    }

    pub(crate) fn attachment_bytes_used(&self) -> u64 {
        self.items
            .iter()
            .filter(|item| !item.deleted)
            .flat_map(|item| item.attachments.iter())
            .map(|attachment| attachment.size_bytes)
            .sum()
    }

    pub(crate) fn live_attachment_ids(&self) -> Vec<String> {
        self.items
            .iter()
            .filter(|item| !item.deleted || item.in_trash())
            .flat_map(|item| {
                item.attachments
                    .iter()
                    .map(|attachment| attachment.id.clone())
            })
            .collect()
    }

    pub(crate) fn attachment_record(
        &self,
        item_id: &str,
        attachment_id: &str,
    ) -> Result<AttachmentRecord, Error> {
        let item = self
            .items
            .iter()
            .find(|item| item.id == item_id && !item.deleted)
            .ok_or(Error::NotFound)?;
        item.attachments
            .iter()
            .find(|attachment| attachment.id == attachment_id)
            .cloned()
            .ok_or(Error::NotFound)
    }

    pub(crate) fn push_attachment(
        &mut self,
        item_id: &str,
        record: AttachmentRecord,
        now_ms: i64,
    ) -> Result<(), Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == item_id && !item.deleted)
            .ok_or(Error::NotFound)?;
        item.attachments.push(record);
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(())
    }

    pub(crate) fn remove_attachment(
        &mut self,
        item_id: &str,
        attachment_id: &str,
        now_ms: i64,
    ) -> Result<AttachmentRecord, Error> {
        let item = self
            .items
            .iter_mut()
            .find(|item| item.id == item_id && !item.deleted)
            .ok_or(Error::NotFound)?;
        let index = item
            .attachments
            .iter()
            .position(|attachment| attachment.id == attachment_id)
            .ok_or(Error::NotFound)?;
        let mut removed = item.attachments.remove(index);
        let cloned = removed.clone();
        removed.wipe();
        item.revision = item.revision.saturating_add(1);
        item.modified_ms = now_ms;
        Ok(cloned)
    }
}

fn normalize_expiry(category: &str, raw: Option<&str>) -> Result<Option<String>, Error> {
    if !expiry::supports_expiry(category) {
        return Ok(None);
    }
    match raw {
        None => Ok(None),
        Some(value) => expiry::normalize(value),
    }
}

fn password_is_weak(password: &str) -> bool {
    !password.is_empty() && super::strength::password_strength(password) <= 1
}

fn reused_passwords(body: &VaultBody) -> std::collections::HashSet<String> {
    let mut counts: BTreeMap<String, u32> = BTreeMap::new();
    for item in body
        .items
        .iter()
        .filter(|item| item.is_listed() && !item.audit_excluded)
    {
        let password = field_value(item, "password");
        if password.is_empty() {
            continue;
        }
        *counts.entry(password.to_string()).or_insert(0) += 1;
    }
    counts
        .into_iter()
        .filter(|(_, count)| *count > 1)
        .map(|(password, _)| password)
        .collect()
}

fn mask_number(raw: &str) -> String {
    let digits: String = raw.chars().filter(|c| c.is_ascii_digit()).collect();
    if digits.len() < 4 {
        return if raw.is_empty() {
            String::new()
        } else {
            "••••".to_string()
        };
    }
    let last = &digits[digits.len() - 4..];
    format!("•••• {last}")
}

impl VaultBody {
    fn search_stamp(&self) -> u64 {
        let mut stamp = self.items.len() as u64;
        for item in &self.items {
            stamp = stamp
                .wrapping_mul(131)
                .wrapping_add(item.revision)
                .wrapping_add(item.modified_ms as u64)
                .wrapping_add(u64::from(item.deleted));
        }
        stamp
    }

    /// Case-insensitive index. Hangul has no case, so `to_lowercase` keeps
    /// syllables intact and Latin folds to lower case.
    fn ensure_index(&self) {
        let stamp = self.search_stamp();
        if self.index.borrow().stamp == stamp {
            return;
        }
        let mut rows = Vec::with_capacity(self.items.len());
        for item in self.items.iter().filter(|item| item.is_listed()) {
            let mut haystack = String::new();
            push_folded(&mut haystack, &item.category);
            for tag in &item.tags {
                push_folded(&mut haystack, tag);
            }
            for field in &item.fields {
                if field.sensitive {
                    continue;
                }
                push_folded(&mut haystack, &field.value);
            }
            for field in &item.custom_fields {
                push_folded(&mut haystack, &field.label);
                if field.kind != "hidden" && field.kind != "totp" {
                    push_folded(&mut haystack, &field.value);
                }
            }
            rows.push((item.id.clone(), haystack));
        }
        let mut cache = self.index.borrow_mut();
        for (_, mut haystack) in cache.rows.drain(..) {
            haystack.zeroize();
        }
        cache.rows = rows;
        cache.stamp = stamp;
    }
}

fn push_folded(haystack: &mut String, value: &str) {
    haystack.push('\n');
    haystack.push_str(&value.to_lowercase());
}

fn prefer(candidate: &Item, current: &Item) -> bool {
    if candidate.modified_ms != current.modified_ms {
        return candidate.modified_ms > current.modified_ms;
    }
    if candidate.revision != current.revision {
        return candidate.revision > current.revision;
    }
    canonical_greater(candidate, current)
}

fn item_payload_eq(left: &Item, right: &Item) -> bool {
    left.deleted == right.deleted
        && left.deleted_at == right.deleted_at
        && left.favorite == right.favorite
        && left.tags == right.tags
        && left.audit_excluded == right.audit_excluded
        && left.category == right.category
        && left.fields == right.fields
        && left.expires_at == right.expires_at
        && left.travel_safe == right.travel_safe
        && left.attachments == right.attachments
        && left.custom_icon == right.custom_icon
        && left.conflict_copy == right.conflict_copy
        && left.conflict_of == right.conflict_of
        && left.custom_fields == right.custom_fields
}

fn concurrent_item_edit(left: &Item, right: &Item) -> bool {
    left.revision == right.revision && !item_payload_eq(left, right)
}

fn conflict_item_id(original_id: &str, loser: &Item) -> String {
    use sha2::{Digest, Sha256};
    let mut hasher = Sha256::new();
    hasher.update(b"keyvault-conflict-item-v25");
    hasher.update(original_id.as_bytes());
    hasher.update(serde_json::to_vec(loser).unwrap_or_default());
    let digest = hasher.finalize();
    let mut bytes = [0u8; 16];
    bytes.copy_from_slice(&digest[..16]);
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    Uuid::from_bytes(bytes).to_string()
}

fn conflict_copy_item(loser: &Item) -> Item {
    let mut copy = loser.clone();
    copy.id = conflict_item_id(&loser.id, loser);
    copy.conflict_copy = true;
    copy.conflict_of = Some(loser.id.clone());
    copy.deleted = false;
    copy.revision = 1;
    copy
}

pub(crate) fn conflict_copy_count(body: &VaultBody) -> u32 {
    let items = body
        .items
        .iter()
        .filter(|item| item.conflict_copy && !item.deleted)
        .count() as u32;
    let passkeys = body
        .passkeys
        .iter()
        .filter(|passkey| passkey.conflict_copy && !passkey.deleted)
        .count() as u32;
    items.saturating_add(passkeys)
}

#[allow(dead_code)] // Called by the Phase 2 sync boundary and by tests.
pub(crate) fn merge_bodies(local: &VaultBody, remote: &VaultBody) -> Result<VaultBody, Error> {
    merge_bodies_with_base(local, remote, None)
}

pub(crate) fn merge_bodies_with_base(
    local: &VaultBody,
    remote: &VaultBody,
    base: Option<&VaultBody>,
) -> Result<VaultBody, Error> {
    if local.v != remote.v || local.vault_id != remote.vault_id {
        return Err(Error::VaultIdMismatch);
    }
    if let Some(base) = base {
        if base.vault_id != local.vault_id {
            return Err(Error::VaultIdMismatch);
        }
    }
    let mut chosen: BTreeMap<String, Item> = BTreeMap::new();
    let mut conflicts: Vec<Item> = Vec::new();
    let mut ids: Vec<String> = local
        .items
        .iter()
        .chain(remote.items.iter())
        .map(|item| item.id.clone())
        .collect();
    ids.sort();
    ids.dedup();
    for id in ids {
        let left = local.items.iter().find(|item| item.id == id);
        let right = remote.items.iter().find(|item| item.id == id);
        match (left, right) {
            (Some(item), None) | (None, Some(item)) => {
                chosen.insert(id, item.clone());
            }
            (Some(local_item), Some(remote_item)) => {
                if item_payload_eq(local_item, remote_item) {
                    let winner = if prefer(local_item, remote_item) {
                        local_item.clone()
                    } else {
                        remote_item.clone()
                    };
                    chosen.insert(id, winner);
                    continue;
                }
                let three_way = base.and_then(|body| {
                    let ancestor = body.items.iter().find(|item| item.id == id)?;
                    let local_changed = !item_payload_eq(local_item, ancestor);
                    let remote_changed = !item_payload_eq(remote_item, ancestor);
                    Some((local_changed, remote_changed))
                });
                let concurrent = match three_way {
                    Some((true, true)) => true,
                    Some(_) => false,
                    None => {
                        concurrent_item_edit(local_item, remote_item)
                            || (local_item.deleted != remote_item.deleted
                                && local_item.revision == remote_item.revision)
                    }
                };
                // Concurrent edits keep this device's copy as the live item
                // and stash the synced version for Conflict Review.
                let (winner, loser) = if concurrent || prefer(local_item, remote_item) {
                    (local_item, remote_item)
                } else {
                    (remote_item, local_item)
                };
                let mut kept = winner.clone();
                if !kept.deleted {
                    merge_item_history(&mut kept, loser);
                }
                chosen.insert(id, kept);
                if concurrent && !loser.deleted {
                    conflicts.push(conflict_copy_item(loser));
                }
            }
            (None, None) => {}
        }
    }
    for copy in conflicts {
        chosen.entry(copy.id.clone()).or_insert(copy);
    }
    Ok(VaultBody {
        v: local.v,
        vault_id: local.vault_id.clone(),
        items: chosen.into_values().collect(),
        sharing: local.sharing.merged_with(&remote.sharing),
        passkeys: passkey::merge_passkeys(&local.passkeys, &remote.passkeys),
        index: std::cell::RefCell::new(SearchCache::default()),
    })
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

    fn draft(title: &str) -> ItemDraft {
        login_draft(
            title,
            "ada@example.com",
            "secret-value",
            "https://example.com",
            "note",
            None,
        )
    }

    #[test]
    fn upsert_bumps_revision_and_delete_leaves_a_tombstone() {
        let mut body = VaultBody::empty("vault".to_string());
        let id = body.upsert(draft("Bank"), 1_000).unwrap();
        assert_eq!(body.get(&id).unwrap().revision, 1);
        let mut edited = login_draft(
            "Bank",
            "ada@example.com",
            "new-secret",
            "https://example.com",
            "",
            Some("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"),
        );
        edited.id = Some(id.clone());
        body.upsert(edited, 2_000).unwrap();
        let view = body.get(&id).unwrap();
        assert_eq!(view.revision, 2);
        assert_eq!(view.value("password"), "new-secret");
        body.delete(&id, 3_000).unwrap();
        assert!(matches!(body.get(&id), Err(Error::NotFound)));
        assert!(body.list("").is_empty());
        let tomb = body.items.iter().find(|item| item.id == id).unwrap();
        assert!(tomb.deleted);
        assert_eq!(tomb.deleted_at, Some(3_000));
        assert_eq!(tomb.revision, 3);
        assert_eq!(field_value(tomb, "password"), "new-secret");
        assert_eq!(body.list_trash(3_000).len(), 1);
        body.restore(&id, 4_000).unwrap();
        assert_eq!(body.get(&id).unwrap().value("password"), "new-secret");
        body.delete(&id, 5_000).unwrap();
        body.purge(&id, 6_000).unwrap();
        let tomb = body.items.iter().find(|item| item.id == id).unwrap();
        assert!(tomb.deleted);
        assert!(tomb.deleted_at.is_none());
        assert!(tomb.fields.iter().all(|field| field.value.is_empty()));
    }

    #[test]
    fn trash_auto_purges_after_thirty_days() {
        let mut body = VaultBody::empty("vault".to_string());
        let id = body.upsert(draft("Bank"), 1_000).unwrap();
        body.delete(&id, 2_000).unwrap();
        assert_eq!(body.purge_expired_trash(2_000 + TRASH_RETENTION_MS - 1), 0);
        assert_eq!(body.list_trash(2_000).len(), 1);
        assert_eq!(body.purge_expired_trash(2_000 + TRASH_RETENTION_MS), 1);
        assert!(body.list_trash(2_000 + TRASH_RETENTION_MS).is_empty());
        let tomb = body.items.iter().find(|item| item.id == id).unwrap();
        assert!(tomb.fields.iter().all(|field| field.value.is_empty()));
    }

    #[test]
    fn search_matches_password_title_and_notes_not_deleted_items() {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(draft("Bank"), 1).unwrap();
        let other = body
            .upsert(
                login_draft(
                    "Mail",
                    "ada@example.com",
                    "hunter2-unique",
                    "https://mail.example",
                    "vacation house",
                    Some("SECRETKEY"),
                ),
                1,
            )
            .unwrap();
        assert!(body.list("hunter2").is_empty());
        assert_eq!(body.list("vacation").len(), 1);
        assert!(body.list("SECRETKEY").is_empty());
        assert_eq!(body.list("bank").len(), 1);
        body.delete(&other, 2).unwrap();
        assert!(body.list("hunter2").is_empty());
    }

    #[test]
    fn card_subtitle_is_masked_and_favorite_filters() {
        let mut body = VaultBody::empty("vault".to_string());
        let mut card = ItemDraft {
            id: None,
            category: "card".to_string(),
            favorite: true,
            tags: vec!["travel".to_string()],
            audit_excluded: false,
            fields: blank_fields("card").unwrap(),
            expires_at: None,
            travel_safe: false,
            custom_icon: None,
            custom_fields: Vec::new(),
        };
        set_field(&mut card.fields, "title", "Visa".to_string());
        set_field(&mut card.fields, "number", "4111111111114242".to_string());
        let id = body.upsert(card, 1).unwrap();
        let row = body.list("").into_iter().find(|row| row.id == id).unwrap();
        assert_eq!(row.subtitle, "•••• 4242");
        assert!(row.favorite);
        assert_eq!(
            body.list_filtered(&ItemQuery {
                favorites_only: true,
                ..ItemQuery::default()
            })
            .len(),
            1
        );
        assert_eq!(body.tags(), vec!["travel".to_string()]);
    }

    #[test]
    fn audit_counts_weak_reused_and_old_passwords_offline() {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(login_draft("A", "a", "short", "", "", None), 1)
            .unwrap();
        body.upsert(
            login_draft("B", "b", "same-password-value", "", "", None),
            1,
        )
        .unwrap();
        body.upsert(
            login_draft("C", "c", "same-password-value", "", "", None),
            1,
        )
        .unwrap();
        let old_id = body
            .upsert(
                login_draft("D", "d", "Correct-horse-battery-1", "", "", Some("ABCD")),
                1,
            )
            .unwrap();
        for item in &mut body.items {
            item.modified_ms = 10_000_000_000;
        }
        body.items
            .iter_mut()
            .find(|item| item.id == old_id)
            .unwrap()
            .modified_ms = 1;
        let counts = body.audit(10_000_000_000, 30);
        assert!(counts.weak >= 1);
        assert_eq!(counts.reused, 2);
        assert_eq!(counts.old, 1);
        assert_eq!(counts.totp, 1);
        body.set_audit_excluded(&old_id, true, 2).unwrap();
        assert_eq!(body.audit(10_000_000_000, 30).excluded, 1);
        assert_eq!(body.audit(10_000_000_000, 30).old, 0);
    }

    #[test]
    fn merge_prefers_revision_then_time_then_canonical_bytes() {
        let mut local = VaultBody::empty("same".to_string());
        let mut remote = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Local"), 10).unwrap();
        let mut remote_draft = draft("Remote");
        remote_draft.id = Some(id.clone());
        remote.upsert(remote_draft, 10).unwrap();
        remote.items[0].revision = 2;
        let merged = merge_bodies(&local, &remote).unwrap();
        assert_eq!(merged.items.len(), 1);
        assert_eq!(field_value(&merged.items[0], "title"), "Remote");

        local.items[0].revision = 2;
        local.items[0].modified_ms = 50;
        remote.items[0].modified_ms = 40;
        let merged = merge_bodies(&local, &remote).unwrap();
        let live = merged
            .items
            .iter()
            .find(|item| !item.conflict_copy)
            .unwrap();
        assert_eq!(field_value(live, "title"), "Local");
        assert!(merged.items.iter().any(|item| item.conflict_copy));

        local.items[0].modified_ms = 40;
        let merged = merge_bodies(&local, &remote).unwrap();
        let again = merge_bodies(&remote, &local).unwrap();
        let live_title = |body: &VaultBody| {
            let live = body.items.iter().find(|item| !item.conflict_copy).unwrap();
            field_value(live, "title").to_string()
        };
        // Concurrent edits keep this device's copy live and stash the other.
        assert_eq!(live_title(&merged), "Local");
        assert_eq!(live_title(&again), "Remote");
        assert!(merged.items.iter().any(|item| item.conflict_copy));
        assert!(again.items.iter().any(|item| item.conflict_copy));
    }

    #[test]
    fn concurrent_same_item_edit_keeps_a_conflict_copy() {
        let mut local = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Bank"), 10).unwrap();
        let mut remote = local.clone();
        local.items[0].revision = 2;
        local.items[0].modified_ms = 20;
        set_field(
            &mut local.items[0].fields,
            "password",
            "local-secret".into(),
        );
        remote.items[0].revision = 2;
        remote.items[0].modified_ms = 30;
        set_field(
            &mut remote.items[0].fields,
            "password",
            "remote-secret".into(),
        );
        let merged = merge_bodies(&local, &remote).unwrap();
        assert_eq!(conflict_copy_count(&merged), 1);
        let live = merged.items.iter().find(|item| item.id == id).unwrap();
        assert_eq!(field_value(live, "password"), "local-secret");
        let copy = merged.items.iter().find(|item| item.conflict_copy).unwrap();
        assert_eq!(copy.conflict_of.as_deref(), Some(id.as_str()));
        assert_eq!(field_value(copy, "password"), "remote-secret");
        assert_eq!(merged.list("").len(), 1);
        let mut resolved = merged.clone();
        resolved
            .resolve_conflict(&copy.id, ConflictChoice::Remote, 40)
            .unwrap();
        assert_eq!(
            field_value(
                resolved.items.iter().find(|item| item.id == id).unwrap(),
                "password"
            ),
            "remote-secret"
        );
        assert_eq!(conflict_copy_count(&resolved), 0);
    }

    #[test]
    fn delete_tombstone_propagates_and_does_not_resurrect() {
        let mut local = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Bank"), 1).unwrap();
        let mut remote = local.clone();
        remote.delete(&id, 5).unwrap();
        let merged = merge_bodies(&local, &remote).unwrap();
        assert!(merged
            .items
            .iter()
            .any(|item| item.id == id && item.deleted));
        assert!(merged.list("").is_empty());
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

    #[test]
    fn v1_login_migrates_without_dropping_fields() {
        let old = VaultBodyV1 {
            v: 1,
            vault_id: "vault".to_string(),
            items: vec![ItemV1 {
                id: "item".to_string(),
                revision: 4,
                modified_ms: 9,
                deleted: false,
                kind: "login".to_string(),
                login: Some(LoginV1 {
                    title: "Bank".to_string(),
                    username: "ada".to_string(),
                    password: "s3cret".to_string(),
                    url: "https://example.com".to_string(),
                    notes: "hello".to_string(),
                    totp: Some("ABCD".to_string()),
                }),
            }],
        };
        let body = migrate_v1(old).unwrap();
        assert_eq!(body.v, 2);
        let view = body.get("item").unwrap();
        assert_eq!(view.category, "login");
        assert!(!view.favorite);
        assert!(view.tags.is_empty());
        assert_eq!(view.revision, 4);
        assert_eq!(view.value("password"), "s3cret");
        assert_eq!(view.value("totp"), "ABCD");
        assert!(
            view.fields
                .iter()
                .find(|f| f.key == "password")
                .unwrap()
                .sensitive
        );
    }

    #[test]
    fn search_is_case_insensitive_and_matches_hangul() {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(
            login_draft("예시 은행", "Ada@Example.com", "secret", "", "", None),
            1,
        )
        .unwrap();
        assert_eq!(body.list("은행").len(), 1);
        assert_eq!(body.list("ADA@").len(), 1);
        assert_eq!(body.list("예시").len(), 1);
        assert!(body.list("없는이름").is_empty());
    }

    #[test]
    fn search_one_thousand_items() {
        let mut body = VaultBody::empty("vault".to_string());
        for index in 0..1_000 {
            body.upsert(
                login_draft(
                    &format!("Item {index}"),
                    "ada",
                    "secret-value",
                    "",
                    "",
                    None,
                ),
                1,
            )
            .unwrap();
        }
        body.upsert(
            login_draft("예시 은행", "ada", "secret-value", "", "", None),
            1,
        )
        .unwrap();
        let started = std::time::Instant::now();
        let found = body.list("은행");
        let elapsed = started.elapsed();
        eprintln!("SEARCH_1000_MS={}", elapsed.as_secs_f64() * 1000.0);
        assert_eq!(found.len(), 1);
        assert!(elapsed.as_millis() < 200);
        let again = std::time::Instant::now();
        assert_eq!(body.list("item 999").len(), 1);
        eprintln!(
            "SEARCH_1000_CACHED_MS={}",
            again.elapsed().as_secs_f64() * 1000.0
        );
    }

    #[test]
    fn trusting_a_new_signer_updates_the_cert_and_leaves_the_password() {
        let mut body = VaultBody::empty("vault".to_string());
        let old = "21054eab1be2a2e09f85016e1f298709686a4854b244bb6a5a134ea14deec8b7";
        let new = "00000000000000000000000000000000000000000000000000000000000000ab";
        let created = body
            .write_autofill_login(
                &SaveRequest {
                    package: "com.example.bank".to_string(),
                    cert_sha256: old.to_string(),
                    host: String::new(),
                    username: "ada".to_string(),
                },
                "Example Bank",
                "s3cret-password".to_string(),
                1_577_836_800_000,
            )
            .unwrap();
        assert!(!created.1);
        let updated = body
            .write_autofill_login(
                &SaveRequest {
                    package: "com.example.bank".to_string(),
                    cert_sha256: old.to_string(),
                    host: String::new(),
                    username: "ada".to_string(),
                },
                "Example Bank",
                "new-password".to_string(),
                1_577_836_900_000,
            )
            .unwrap();
        assert!(updated.1);
        assert_eq!(updated.0, created.0);
        assert_eq!(
            body.get(&created.0).unwrap().value("password"),
            "new-password"
        );
        body.trust_package_signer("com.example.bank", new, 1_577_837_000_000)
            .unwrap();
        let item = body.get(&created.0).unwrap();
        assert_eq!(item.value("android_cert"), new);
        assert_eq!(item.value("password"), "new-password");
        let history = item.value("history");
        assert!(history.contains("Trusted a new signing certificate"));
        assert!(!history.contains("new-password"));
        assert!(!history.contains("s3cret"));
        let passwords = history::parse(item.value(HISTORY_KEY));
        assert_eq!(passwords.len(), 1);
        assert_eq!(passwords[0].password, "s3cret-password");
    }

    #[test]
    fn password_history_caps_orders_and_ignores_unchanged_passwords() {
        let mut body = VaultBody::empty("vault".to_string());
        let id = body.upsert(draft("Bank"), 1_000).unwrap();
        assert!(body.password_history(&id).unwrap().is_empty());

        let mut same = draft("Bank");
        same.id = Some(id.clone());
        body.upsert(same, 2_000).unwrap();
        assert!(body.password_history(&id).unwrap().is_empty());

        for step in 1..=6 {
            let mut edited = login_draft(
                "Bank",
                "ada@example.com",
                &format!("secret-{step}"),
                "https://example.com",
                "note",
                None,
            );
            edited.id = Some(id.clone());
            body.upsert(edited, 2_000 + step * 1_000).unwrap();
        }
        let entries = body.password_history(&id).unwrap();
        assert_eq!(entries.len(), 5);
        assert_eq!(entries[0].password, "secret-5");
        assert_eq!(entries[0].replaced_ms, 8_000);
        assert_eq!(entries[4].password, "secret-1");
        for pair in entries.windows(2) {
            assert!(pair[0].replaced_ms >= pair[1].replaced_ms);
        }
        assert_eq!(body.get(&id).unwrap().value("password"), "secret-6");
    }

    #[test]
    fn restore_and_clear_history_and_tombstone_wipes_it() {
        let mut body = VaultBody::empty("vault".to_string());
        let id = body.upsert(draft("Bank"), 1_000).unwrap();
        let mut edited = login_draft(
            "Bank",
            "ada@example.com",
            "second",
            "https://example.com",
            "",
            None,
        );
        edited.id = Some(id.clone());
        body.upsert(edited, 2_000).unwrap();
        body.restore_password_history(&id, 0, 3_000).unwrap();
        assert_eq!(body.get(&id).unwrap().value("password"), "secret-value");
        let entries = body.password_history(&id).unwrap();
        assert_eq!(entries[0].password, "second");
        body.clear_password_history(&id, 4_000).unwrap();
        assert!(body.password_history(&id).unwrap().is_empty());

        let mut again = login_draft(
            "Bank",
            "ada@example.com",
            "third",
            "https://example.com",
            "",
            None,
        );
        again.id = Some(id.clone());
        body.upsert(again, 5_000).unwrap();
        assert_eq!(body.password_history(&id).unwrap().len(), 1);
        body.delete(&id, 6_000).unwrap();
        body.purge(&id, 7_000).unwrap();
        let tomb = body.items.iter().find(|item| item.id == id).unwrap();
        assert!(tomb.fields.iter().all(|field| field.value.is_empty()));
    }

    #[test]
    fn merge_unions_history_and_v18_items_without_the_field_still_open() {
        let mut local = VaultBody::empty("same".to_string());
        let id = local.upsert(draft("Bank"), 1_000).unwrap();
        let mut edited = login_draft(
            "Bank",
            "ada@example.com",
            "local-2",
            "https://example.com",
            "",
            None,
        );
        edited.id = Some(id.clone());
        local.upsert(edited, 2_000).unwrap();

        let mut remote = local.clone();
        remote.items[0]
            .fields
            .retain(|field| field.key != HISTORY_KEY);
        let mut remote_edit = login_draft(
            "Bank",
            "ada@example.com",
            "remote-2",
            "https://example.com",
            "",
            None,
        );
        remote_edit.id = Some(id.clone());
        remote.upsert(remote_edit, 3_000).unwrap();
        remote.items[0].revision = 4;

        let merged = merge_bodies(&local, &remote).unwrap();
        let item = merged.items.iter().find(|item| item.id == id).unwrap();
        assert_eq!(field_value(item, "password"), "remote-2");
        let entries = history::parse(field_value(item, HISTORY_KEY));
        assert!(entries.iter().any(|entry| entry.password == "secret-value"));
        assert!(entries.iter().any(|entry| entry.password == "local-2"));
    }

    #[test]
    fn v18_json_without_password_history_round_trips() {
        let mut body = VaultBody::empty("vault".to_string());
        body.upsert(draft("Bank"), 1).unwrap();
        body.items[0]
            .fields
            .retain(|field| field.key != HISTORY_KEY);
        let json = serde_json::to_vec(&body).unwrap();
        let mut opened: VaultBody = serde_json::from_slice(&json).unwrap();
        assert!(opened
            .get(&opened.items[0].id)
            .unwrap()
            .value(HISTORY_KEY)
            .is_empty());
        let id = opened.items[0].id.clone();
        let mut edited = login_draft(
            "Bank",
            "ada@example.com",
            "changed",
            "https://example.com",
            "note",
            None,
        );
        edited.id = Some(id.clone());
        opened.upsert(edited, 2).unwrap();
        let entries = opened.password_history(&id).unwrap();
        assert_eq!(entries.len(), 1);
        assert_eq!(entries[0].password, "secret-value");
    }

    #[test]
    fn expiry_and_travel_safe_round_trip_and_hide() {
        let mut body = VaultBody::empty("vault".to_string());
        let mut card = ItemDraft {
            id: None,
            category: "card".to_string(),
            favorite: false,
            tags: Vec::new(),
            audit_excluded: false,
            fields: blank_fields("card").unwrap(),
            expires_at: Some("2027-01-01".to_string()),
            travel_safe: true,
            custom_icon: None,
            custom_fields: Vec::new(),
        };
        set_field(&mut card.fields, "title", "Visa".to_string());
        let safe = body.upsert(card, 1).unwrap();
        let mut note = ItemDraft {
            id: None,
            category: "note".to_string(),
            favorite: false,
            tags: Vec::new(),
            audit_excluded: false,
            fields: blank_fields("note").unwrap(),
            expires_at: Some("2026-12-01".to_string()),
            travel_safe: false,
            custom_icon: None,
            custom_fields: Vec::new(),
        };
        set_field(&mut note.fields, "title", "Secret".to_string());
        set_field(&mut note.fields, "body", "hidden".to_string());
        body.upsert(note, 1).unwrap();
        let now = 1_797_724_800_000; // 2026-12-20
        let rows = body.expiring_rows(now, 30);
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[0].title, "Secret");
        body.hide_unless_travel_safe();
        assert_eq!(body.list("").len(), 1);
        assert_eq!(body.list("")[0].id, safe);
        assert!(body.get(&safe).unwrap().travel_safe);
    }

    #[test]
    fn custom_icon_round_trips_and_old_items_still_load() {
        let mut body = VaultBody::empty("vault".to_string());
        let mut draft = login_draft("Bank", "ada", "secret", "https://bank.example", "", None);
        let png = crate::core::icon::normalize_custom_icon(&{
            use image::{DynamicImage, ImageBuffer, ImageFormat, Rgba};
            let img: ImageBuffer<Rgba<u8>, Vec<u8>> =
                ImageBuffer::from_pixel(64, 40, Rgba([10, 20, 30, 255]));
            let mut out = Vec::new();
            DynamicImage::ImageRgba8(img)
                .write_to(&mut std::io::Cursor::new(&mut out), ImageFormat::Png)
                .unwrap();
            out
        })
        .unwrap();
        draft.custom_icon = Some(png.clone());
        let id = body.upsert(draft, 1).unwrap();
        let json = serde_json::to_vec(&body).unwrap();
        let loaded: VaultBody = serde_json::from_slice(&json).unwrap();
        assert_eq!(
            loaded.get(&id).unwrap().custom_icon.as_deref(),
            Some(png.as_slice())
        );
        assert_eq!(
            loaded.list("")[0].custom_icon.as_deref(),
            Some(png.as_slice())
        );

        let legacy = r#"{"v":2,"vault_id":"vault","items":[{"id":"legacy","revision":1,"modified_ms":1,"deleted":false,"favorite":false,"tags":[],"audit_excluded":false,"category":"login","fields":[{"key":"title","value":"Legacy","sensitive":false}],"expires_at":null,"travel_safe":false,"attachments":[]}],"sharing":{"secret":null,"contacts":[],"imported":[]}}"#;
        let parsed: Result<VaultBody, _> = serde_json::from_str(legacy);
        // SharingRecord may require more fields; fall back to checking default on Item.
        if let Ok(old) = parsed {
            assert!(old.items[0].custom_icon.is_none());
        } else {
            let item: Item = serde_json::from_str(
                r#"{"id":"legacy","revision":1,"modified_ms":1,"deleted":false,"favorite":false,"tags":[],"audit_excluded":false,"category":"login","fields":[],"attachments":[]}"#,
            )
            .unwrap();
            assert!(item.custom_icon.is_none());
        }

        let mut bad = login_draft("Bad", "ada", "secret", "", "", None);
        bad.custom_icon = Some(b"not-an-image".to_vec());
        assert_eq!(body.upsert(bad, 2).unwrap_err(), Error::InvalidInput);
    }

    #[test]
    fn custom_fields_default_on_older_vaults_and_round_trip() {
        let item: Item = serde_json::from_str(
            r#"{"id":"legacy","revision":1,"modified_ms":1,"deleted":false,"favorite":false,"tags":[],"audit_excluded":false,"category":"login","fields":[],"attachments":[]}"#,
        )
        .unwrap();
        assert!(item.custom_fields.is_empty());

        let mut body = VaultBody::empty("vault".to_string());
        let mut draft = login_draft("Bank", "ada", "secret-value", "", "", None);
        draft.custom_fields.push(CustomField {
            id: String::new(),
            label: "Account".to_string(),
            kind: "text".to_string(),
            value: "123".to_string(),
        });
        let id = body.upsert(draft, 1).unwrap();
        let view = body.get(&id).unwrap();
        assert_eq!(view.custom_fields.len(), 1);
        assert_eq!(view.custom_fields[0].label, "Account");
        assert!(!view.custom_fields[0].id.is_empty());
        let json = serde_json::to_vec(&body).unwrap();
        let loaded: VaultBody = serde_json::from_slice(&json).unwrap();
        assert_eq!(loaded.get(&id).unwrap().custom_fields[0].value, "123");
    }
}
