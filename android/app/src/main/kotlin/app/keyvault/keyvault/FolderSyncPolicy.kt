package app.keyvault.keyvault

/** Naming rules for the folder-sync directory. Rust owns the same rules. */
object FolderSyncPolicy {
    const val DIR_NAME = "Keyvault"
    const val VAULT_FILE = "vault.keyvault"
    const val LOCAL_VAULT_FILE = "keyvault.kvault"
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

    fun readableTreePath(documentId: String?, fallback: String? = null): String {
        val id = documentId?.trim().orEmpty()
        if (id.isEmpty()) {
            return fallback?.trim().orEmpty().ifEmpty { DIR_NAME }
        }
        val colon = id.indexOf(':')
        if (colon < 0) {
            return id
        }
        val volume = id.substring(0, colon).trim()
        val rest = id.substring(colon + 1).trim()
        val root = if (volume.equals("primary", ignoreCase = true)) {
            "Internal storage"
        } else {
            volume
        }
        return when {
            root.isEmpty() -> rest.ifEmpty { fallback?.trim().orEmpty().ifEmpty { DIR_NAME } }
            rest.isEmpty() -> root
            else -> "$root/$rest"
        }
    }

    fun friendlyFolderName(raw: String?): String {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) {
            return DIR_NAME
        }
        if (!value.startsWith("content:", ignoreCase = true) && !value.contains('%')) {
            return value
        }
        val decoded = try {
            java.net.URLDecoder.decode(value, Charsets.UTF_8.name())
        } catch (_: Exception) {
            value
        }
        val tree = decoded.substringAfter("/tree/", decoded)
        val segment = tree.substringAfterLast('/').substringAfterLast(':').trim()
        return if (segment.isEmpty() || segment.startsWith("content:", ignoreCase = true)) {
            DIR_NAME
        } else {
            segment
        }
    }
}
