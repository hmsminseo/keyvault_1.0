//! Multi-vault registry.
//!
//! Existing single-vault installs keep `vault.keyvault` and `sync.config`.
//! On first open those files are recorded as the default vault ("Personal" /
//! "개인") without moving or rewriting them. Extra vaults live under
//! `vaults/<id>.kvault` with their own `vaults/<id>.sync.config`.

use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use uuid::Uuid;

use super::cloud;
use super::error::Error;
use super::format::now_ms;
use super::store::write_private_atomic;

pub(crate) const REGISTRY_FILE: &str = "vaults.json";
pub(crate) const DEFAULT_FILE: &str = "vault.keyvault";
pub(crate) const DEFAULT_ID: &str = "personal";
pub(crate) const VAULTS_DIR: &str = "vaults";

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub(crate) struct VaultRecord {
    pub(crate) id: String,
    pub(crate) name: String,
    pub(crate) icon: String,
    pub(crate) color: String,
    /// File name relative to the app directory, or `vault.keyvault` for the
    /// original single-vault file.
    pub(crate) file: String,
    pub(crate) created_ms: i64,
    #[serde(default)]
    pub(crate) item_count: u32,
    /// False until this vault has been opened and counted at least once.
    #[serde(default)]
    pub(crate) count_known: bool,
    #[serde(default)]
    pub(crate) default: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq)]
pub(crate) struct VaultRegistry {
    pub(crate) v: u16,
    pub(crate) active_id: String,
    pub(crate) vaults: Vec<VaultRecord>,
}

impl VaultRegistry {
    fn empty() -> Self {
        Self {
            v: 1,
            active_id: String::new(),
            vaults: Vec::new(),
        }
    }
}

pub(crate) fn app_dir(any_vault_path: &Path) -> PathBuf {
    let parent = any_vault_path
        .parent()
        .filter(|parent| !parent.as_os_str().is_empty())
        .unwrap_or_else(|| Path::new("."));
    if parent.file_name().and_then(|name| name.to_str()) == Some(VAULTS_DIR) {
        parent
            .parent()
            .filter(|dir| !dir.as_os_str().is_empty())
            .unwrap_or(parent)
            .to_path_buf()
    } else {
        parent.to_path_buf()
    }
}

pub(crate) fn registry_path(any_vault_path: &Path) -> PathBuf {
    app_dir(any_vault_path).join(REGISTRY_FILE)
}

pub(crate) fn default_vault_path(any_vault_path: &Path) -> PathBuf {
    app_dir(any_vault_path).join(DEFAULT_FILE)
}

pub(crate) fn vault_file_path(any_vault_path: &Path, record: &VaultRecord) -> PathBuf {
    if record.default || record.file == DEFAULT_FILE {
        default_vault_path(any_vault_path)
    } else {
        app_dir(any_vault_path).join(&record.file)
    }
}

pub(crate) fn extra_vault_rel(id: &str) -> String {
    format!("{VAULTS_DIR}/{id}.kvault")
}

fn read_registry(path: &Path) -> Result<Option<VaultRegistry>, Error> {
    if !path.exists() {
        return Ok(None);
    }
    let bytes = fs::read(path).map_err(|_| Error::Io)?;
    let parsed: VaultRegistry = serde_json::from_slice(&bytes).map_err(|_| Error::Damaged)?;
    if parsed.v != 1 {
        return Err(Error::UnsupportedVersion);
    }
    Ok(Some(parsed))
}

fn write_registry(path: &Path, registry: &VaultRegistry) -> Result<(), Error> {
    let bytes = serde_json::to_vec_pretty(registry).map_err(|_| Error::Io)?;
    write_private_atomic(path, &bytes)
}

/// Create `vaults.json` from an existing `vault.keyvault` without moving it.
pub(crate) fn ensure_migrated(
    any_vault_path: &Path,
    locale_ko: bool,
) -> Result<VaultRegistry, Error> {
    let dir = app_dir(any_vault_path);
    let path = dir.join(REGISTRY_FILE);
    if let Some(existing) = read_registry(&path)? {
        return Ok(existing);
    }
    let default_path = dir.join(DEFAULT_FILE);
    let mut registry = VaultRegistry::empty();
    if default_path.exists() || any_vault_path.exists() {
        let created_ms = file_created_ms(&default_path).unwrap_or_else(now_ms);
        registry.vaults.push(VaultRecord {
            id: DEFAULT_ID.to_string(),
            name: if locale_ko {
                "개인".to_string()
            } else {
                "Personal".to_string()
            },
            icon: "person".to_string(),
            color: "#1E6AFF".to_string(),
            file: DEFAULT_FILE.to_string(),
            created_ms,
            item_count: 0,
            count_known: false,
            default: true,
        });
        registry.active_id = DEFAULT_ID.to_string();
        write_registry(&path, &registry)?;
    }
    Ok(registry)
}

fn file_created_ms(path: &Path) -> Option<i64> {
    let meta = fs::metadata(path).ok()?;
    let modified = meta.modified().ok()?;
    let duration = modified.duration_since(std::time::UNIX_EPOCH).ok()?;
    i64::try_from(duration.as_millis()).ok()
}

pub(crate) fn load(any_vault_path: &Path) -> Result<VaultRegistry, Error> {
    ensure_migrated(any_vault_path, false)
}

pub(crate) fn list(any_vault_path: &Path) -> Result<Vec<VaultRecord>, Error> {
    Ok(load(any_vault_path)?.vaults)
}

pub(crate) fn active(any_vault_path: &Path) -> Result<VaultRecord, Error> {
    let registry = load(any_vault_path)?;
    registry
        .vaults
        .iter()
        .find(|vault| vault.id == registry.active_id)
        .cloned()
        .or_else(|| registry.vaults.first().cloned())
        .ok_or(Error::NotFound)
}

pub(crate) fn find(any_vault_path: &Path, id: &str) -> Result<VaultRecord, Error> {
    load(any_vault_path)?
        .vaults
        .into_iter()
        .find(|vault| vault.id == id)
        .ok_or(Error::NotFound)
}

pub(crate) fn set_active(any_vault_path: &Path, id: &str) -> Result<VaultRecord, Error> {
    let path = registry_path(any_vault_path);
    let mut registry = load(any_vault_path)?;
    if !registry.vaults.iter().any(|vault| vault.id == id) {
        return Err(Error::NotFound);
    }
    registry.active_id = id.to_string();
    write_registry(&path, &registry)?;
    find(any_vault_path, id)
}

pub(crate) fn rename(
    any_vault_path: &Path,
    id: &str,
    name: &str,
    icon: Option<&str>,
    color: Option<&str>,
) -> Result<VaultRecord, Error> {
    let trimmed = name.trim();
    if trimmed.is_empty() || trimmed.len() > 64 {
        return Err(Error::InvalidInput);
    }
    let path = registry_path(any_vault_path);
    let mut registry = load(any_vault_path)?;
    let record = registry
        .vaults
        .iter_mut()
        .find(|vault| vault.id == id)
        .ok_or(Error::NotFound)?;
    record.name = trimmed.to_string();
    if let Some(icon) = icon {
        if !icon.is_empty() {
            record.icon = icon.to_string();
        }
    }
    if let Some(color) = color {
        if is_color(color) {
            record.color = color.to_string();
        }
    }
    let cloned = record.clone();
    write_registry(&path, &registry)?;
    Ok(cloned)
}

fn is_color(value: &str) -> bool {
    let bytes = value.as_bytes();
    bytes.len() == 7 && bytes[0] == b'#' && bytes[1..].iter().all(|b| b.is_ascii_hexdigit())
}

pub(crate) fn set_item_count(any_vault_path: &Path, id: &str, count: u32) -> Result<(), Error> {
    let path = registry_path(any_vault_path);
    let mut registry = match read_registry(&path)? {
        Some(registry) => registry,
        None => return Ok(()),
    };
    if let Some(record) = registry.vaults.iter_mut().find(|vault| vault.id == id) {
        if record.item_count != count || !record.count_known {
            record.item_count = count;
            record.count_known = true;
            write_registry(&path, &registry)?;
        }
    }
    Ok(())
}

/// Record a newly created vault file. The default vault keeps `vault.keyvault`.
pub(crate) fn register_created(
    vault_path: &Path,
    name: &str,
    icon: &str,
    color: &str,
    locale_ko: bool,
) -> Result<VaultRecord, Error> {
    let dir = app_dir(vault_path);
    let mut registry = ensure_migrated(vault_path, locale_ko)?;
    let file_name = vault_path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or(DEFAULT_FILE);
    if file_name == DEFAULT_FILE {
        if registry.vaults.iter().any(|vault| vault.default) {
            return active(vault_path);
        }
        let record = VaultRecord {
            id: DEFAULT_ID.to_string(),
            name: if name.trim().is_empty() {
                if locale_ko {
                    "개인".to_string()
                } else {
                    "Personal".to_string()
                }
            } else {
                name.trim().to_string()
            },
            icon: if icon.is_empty() {
                "person".to_string()
            } else {
                icon.to_string()
            },
            color: if is_color(color) {
                color.to_string()
            } else {
                "#1E6AFF".to_string()
            },
            file: DEFAULT_FILE.to_string(),
            created_ms: now_ms(),
            item_count: 0,
            count_known: false,
            default: true,
        };
        registry.active_id = record.id.clone();
        registry.vaults.push(record.clone());
        write_registry(&dir.join(REGISTRY_FILE), &registry)?;
        return Ok(record);
    }
    let id = vault_path
        .file_stem()
        .and_then(|stem| stem.to_str())
        .unwrap_or("")
        .to_string();
    if id.is_empty() {
        return Err(Error::InvalidInput);
    }
    if registry.vaults.iter().any(|vault| vault.id == id) {
        return find(vault_path, &id);
    }
    let record = VaultRecord {
        id: id.clone(),
        name: {
            let trimmed = name.trim();
            if trimmed.is_empty() {
                return Err(Error::InvalidInput);
            }
            trimmed.to_string()
        },
        icon: if icon.is_empty() {
            "lock".to_string()
        } else {
            icon.to_string()
        },
        color: if is_color(color) {
            color.to_string()
        } else {
            "#14808D".to_string()
        },
        file: extra_vault_rel(&id),
        created_ms: now_ms(),
        item_count: 0,
        count_known: false,
        default: false,
    };
    registry.active_id = record.id.clone();
    registry.vaults.push(record.clone());
    write_registry(&dir.join(REGISTRY_FILE), &registry)?;
    Ok(record)
}

pub(crate) fn allocate_extra_path(any_vault_path: &Path) -> Result<(String, PathBuf), Error> {
    let id = Uuid::new_v4().to_string();
    let dir = app_dir(any_vault_path).join(VAULTS_DIR);
    fs::create_dir_all(&dir).map_err(|_| Error::Io)?;
    Ok((id.clone(), dir.join(format!("{id}.kvault"))))
}

pub(crate) fn delete_vault(any_vault_path: &Path, id: &str, confirm: &str) -> Result<(), Error> {
    if confirm != id {
        return Err(Error::InvalidInput);
    }
    let path = registry_path(any_vault_path);
    let mut registry = load(any_vault_path)?;
    let index = registry
        .vaults
        .iter()
        .position(|vault| vault.id == id)
        .ok_or(Error::NotFound)?;
    if registry.vaults[index].default {
        return Err(Error::InvalidInput);
    }
    if registry.vaults.len() < 2 {
        return Err(Error::InvalidInput);
    }
    let record = registry.vaults.remove(index);
    let file = vault_file_path(any_vault_path, &record);
    let _ = fs::remove_file(&file);
    let _ = fs::remove_file(cloud::config_path(&file));
    let attach = super::attachments::vault_dir(&file);
    let _ = fs::remove_dir_all(attach);
    if registry.active_id == id {
        registry.active_id = registry
            .vaults
            .iter()
            .find(|vault| vault.default)
            .or_else(|| registry.vaults.first())
            .map(|vault| vault.id.clone())
            .unwrap_or_default();
    }
    write_registry(&path, &registry)
}

pub(crate) fn path_for_id(any_vault_path: &Path, id: &str) -> Result<PathBuf, Error> {
    let record = find(any_vault_path, id)?;
    Ok(vault_file_path(any_vault_path, &record))
}

pub(crate) fn id_for_path(vault_path: &Path) -> Result<String, Error> {
    let registry = load(vault_path)?;
    let file_name = vault_path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("");
    if file_name == DEFAULT_FILE {
        return Ok(registry
            .vaults
            .iter()
            .find(|vault| vault.default)
            .map(|vault| vault.id.clone())
            .unwrap_or_else(|| DEFAULT_ID.to_string()));
    }
    vault_path
        .file_stem()
        .and_then(|stem| stem.to_str())
        .map(|stem| stem.to_string())
        .ok_or(Error::NotFound)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::core::session;
    use crate::core::testutil::Scratch;
    use secrecy::SecretString;

    #[test]
    fn migrates_existing_single_vault_in_place() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        session::create_session(
            &vault,
            SecretString::from("correct horse battery staple".to_string()),
            1,
        )
        .unwrap();
        let dir = vault.parent().unwrap();
        let sync = dir.join("sync.config");
        fs::write(&sync, b"keep-me").unwrap();
        let _ = fs::remove_file(dir.join(REGISTRY_FILE));
        assert!(!dir.join(REGISTRY_FILE).exists());

        let registry = ensure_migrated(&vault, false).unwrap();
        assert_eq!(registry.vaults.len(), 1);
        assert_eq!(registry.vaults[0].id, DEFAULT_ID);
        assert_eq!(registry.vaults[0].name, "Personal");
        assert!(registry.vaults[0].default);
        assert_eq!(registry.vaults[0].file, DEFAULT_FILE);
        assert!(vault.exists());
        assert_eq!(fs::read(&sync).unwrap(), b"keep-me");
        assert_eq!(cloud::config_path(&vault), dir.join("sync.config"));

        let again = ensure_migrated(&vault, true).unwrap();
        assert_eq!(again.vaults[0].name, "Personal");
        assert!(!again.vaults[0].count_known || again.vaults[0].item_count == 0);
    }

    #[test]
    fn unlock_records_the_live_item_count() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        let id = session::create_session(
            &vault,
            SecretString::from("correct horse battery staple".to_string()),
            1,
        )
        .unwrap();
        session::save_item(
            id,
            crate::core::vault::login_draft("Bank", "ada", "secret-value", "", "", None),
            2,
        )
        .unwrap();
        session::lock_session(id);
        let locked = list(&vault).unwrap();
        assert!(locked[0].count_known);
        assert_eq!(locked[0].item_count, 1);

        session::unlock_session(
            &vault,
            SecretString::from("correct horse battery staple".to_string()),
            session::AttemptClock::wall(10_000),
        )
        .unwrap();
        let opened = list(&vault).unwrap();
        assert!(opened[0].count_known);
        assert_eq!(opened[0].item_count, 1);
    }

    #[test]
    fn creates_renames_and_deletes_an_extra_vault() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        session::create_session(
            &vault,
            SecretString::from("correct horse battery staple".to_string()),
            1,
        )
        .unwrap();
        ensure_migrated(&vault, false).unwrap();
        let (_id, extra) = allocate_extra_path(&vault).unwrap();
        session::create_session(
            &extra,
            SecretString::from("another horse battery staple".to_string()),
            2,
        )
        .unwrap();
        let record = register_created(&extra, "Work", "work", "#14808D", false).unwrap();
        assert!(!record.default);
        assert!(extra.exists());
        assert_eq!(list(&vault).unwrap().len(), 2);

        let renamed = rename(&vault, &record.id, "Office", Some("work"), Some("#7858F5")).unwrap();
        assert_eq!(renamed.name, "Office");
        assert_eq!(renamed.color, "#7858F5");

        assert!(delete_vault(&vault, &record.id, "nope").is_err());
        delete_vault(&vault, &record.id, &record.id).unwrap();
        assert_eq!(list(&vault).unwrap().len(), 1);
        assert!(!extra.exists());
        assert!(vault.exists());
        assert!(delete_vault(&vault, DEFAULT_ID, DEFAULT_ID).is_err());
    }

    #[test]
    fn korean_default_name_on_fresh_migration() {
        let scratch = Scratch::new();
        let vault = scratch.vault();
        session::create_session(
            &vault,
            SecretString::from("correct horse battery staple".to_string()),
            1,
        )
        .unwrap();
        let dir = vault.parent().unwrap();
        let _ = fs::remove_file(dir.join(REGISTRY_FILE));
        let registry = ensure_migrated(&vault, true).unwrap();
        assert_eq!(registry.vaults[0].name, "개인");
    }
}
