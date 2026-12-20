package app.keyvault.keyvault

/** Naming rules for the folder-sync directory. Rust owns the same rules. */
object FolderSyncPolicy {
    const val DIR_NAME = "Keyvault"
    const val VAULT_FILE = "vault.keyvault"
    const val MANIFEST_FILE = "sync.manifest"
    const val BACKUP_COPIES = 5
    const val ATTACHMENTS_DIR = "attachments"
    const val ATTACHMENT_EXT = ".kvatt"

    fun isKeyvaultName(name: String): Boolean {
        return name.trim().equals(DIR_NAME, ignoreCase = true)
    }

    fun needsChildFolder(pickedName: String): Boolean {
        return !isKeyvaultName(pickedName)
    }

    fun backupName(index: Int): String = "$VAULT_FILE.bak.$index"
}
