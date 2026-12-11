use std::fs;
use std::path::PathBuf;

use uuid::Uuid;

pub(crate) struct Scratch {
    dir: PathBuf,
}

impl Scratch {
    pub(crate) fn new() -> Self {
        let dir = std::env::temp_dir().join(format!("keyvault-{id}", id = Uuid::new_v4()));
        fs::create_dir_all(&dir).expect("scratch dir");
        Self { dir }
    }

    pub(crate) fn vault(&self) -> PathBuf {
        self.dir.join("vault.keyvault")
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.dir);
    }
}
