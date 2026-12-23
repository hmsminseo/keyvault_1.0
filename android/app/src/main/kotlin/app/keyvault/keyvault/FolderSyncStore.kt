package app.keyvault.keyvault

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import androidx.documentfile.provider.DocumentFile
import java.io.FileNotFoundException

/**
 * Reads and writes the sealed vault inside a Storage Access Framework tree.
 * Files live in a Keyvault child unless the picked tree is already Keyvault.
 */
class FolderSyncStore(
    private val resolver: ContentResolver,
    private val context: Context? = null,
) {
    fun persist(tree: Uri) {
        val flags =
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        resolver.takePersistableUriPermission(tree, flags)
    }

    fun localFolderName(tree: Uri): String {
        val documentId = try {
            DocumentsContract.getTreeDocumentId(tree)
        } catch (_: Exception) {
            ""
        }
        val fromId = FolderSyncPolicy.readableTreePath(documentId, null)
        if (fromId.isNotEmpty() && fromId != FolderSyncPolicy.DIR_NAME) {
            return fromId
        }
        val document = context?.let { DocumentFile.fromTreeUri(it, tree) }
        val fromDocument = document?.name?.trim().orEmpty()
        if (fromDocument.isNotEmpty() && !fromDocument.startsWith("content:", ignoreCase = true)) {
            return fromDocument
        }
        return FolderSyncPolicy.friendlyFolderName(tree.toString())
    }

    fun checkLocalAccess(tree: Uri) {
        persist(tree)
        val granted = resolver.persistedUriPermissions.any { permission ->
            permission.uri.toString() == tree.toString() && permission.isReadPermission
        }
        if (!granted) {
            throw SecurityException("permission")
        }
        val document = context?.let { DocumentFile.fromTreeUri(it, tree) }
        if (document == null || !document.exists() || !document.canRead()) {
            throw SecurityException("permission")
        }
        localFolderName(tree)
    }

    fun readLocalVault(tree: Uri): ByteArray {
        checkLocalAccess(tree)
        val file = localVaultFile(tree, create = false) ?: return ByteArray(0)
        return resolver.openInputStream(file.uri)?.use { it.readBytes() } ?: ByteArray(0)
    }

    fun writeLocalVault(tree: Uri, bytes: ByteArray) {
        checkLocalAccess(tree)
        val file = localVaultFile(tree, create = true)
            ?: throw FileNotFoundException(FolderSyncPolicy.LOCAL_VAULT_FILE)
        resolver.openOutputStream(file.uri, "wt")?.use { stream ->
            stream.write(bytes)
            stream.flush()
        } ?: throw FileNotFoundException(FolderSyncPolicy.LOCAL_VAULT_FILE)
    }

    private fun localVaultFile(tree: Uri, create: Boolean): DocumentFile? {
        val root = context?.let { DocumentFile.fromTreeUri(it, tree) }
            ?: throw FileNotFoundException("folder")
        root.findFile(FolderSyncPolicy.LOCAL_VAULT_FILE)?.let {
            return it
        }
        if (!create) {
            return null
        }
        return root.createFile("application/octet-stream", FolderSyncPolicy.LOCAL_VAULT_FILE)
            ?: throw FileNotFoundException(FolderSyncPolicy.LOCAL_VAULT_FILE)
    }

    fun persistDocument(uri: Uri) {
        persist(uri)
    }

    fun documentDisplayName(uri: Uri): String {
        resolver.query(
            uri,
            arrayOf(Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                return cursor.getString(0) ?: "keyvault.kvault"
            }
        }
        return "keyvault.kvault"
    }

    fun readDocument(uri: Uri): ByteArray {
        return resolver.openInputStream(uri)?.use { it.readBytes() } ?: ByteArray(0)
    }

    fun writeDocument(uri: Uri, bytes: ByteArray) {
        resolver.openOutputStream(uri, "wt")?.use { stream ->
            stream.write(bytes)
            stream.flush()
        } ?: throw FileNotFoundException("document")
    }

    fun release(tree: Uri) {
        val flags =
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        try {
            resolver.releasePersistableUriPermission(tree, flags)
        } catch (_: SecurityException) {
        }
    }

    fun displayName(tree: Uri): String {
        val doc = documentUri(tree)
        resolver.query(
            doc,
            arrayOf(Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val name = cursor.getString(0)
                if (!name.isNullOrBlank()) {
                    return FolderSyncPolicy.friendlyFolderName(name)
                }
            }
        }
        return localFolderName(tree)
    }

    fun ensureSyncDir(tree: Uri): Uri {
        val pickedName = displayName(tree)
        if (!FolderSyncPolicy.needsChildFolder(pickedName)) {
            return documentUri(tree)
        }
        findChild(tree, documentId(tree), FolderSyncPolicy.DIR_NAME, directory = true)?.let {
            return it
        }
        val created =
            DocumentsContract.createDocument(
                resolver,
                documentUri(tree),
                Document.MIME_TYPE_DIR,
                FolderSyncPolicy.DIR_NAME,
            ) ?: throw FileNotFoundException("folder")
        return created
    }

    fun writeVault(tree: Uri, bytes: ByteArray) {
        val dir = ensureSyncDir(tree)
        rotateBackups(tree, dir)
        writeFile(tree, dir, FolderSyncPolicy.VAULT_FILE, bytes)
    }

    fun writeManifest(tree: Uri, bytes: ByteArray) {
        val dir = ensureSyncDir(tree)
        writeFile(tree, dir, FolderSyncPolicy.MANIFEST_FILE, bytes)
    }

    fun syncAttachments(tree: Uri, localDir: String, liveIds: List<String>) {
        val dir = ensureSyncDir(tree)
        val attachments = ensureAttachmentsDir(tree, dir)
        val local = java.io.File(localDir)
        if (!local.isDirectory) {
            local.mkdirs()
        }
        for (id in liveIds) {
            val name = "$id${FolderSyncPolicy.ATTACHMENT_EXT}"
            val source = java.io.File(local, name)
            if (!source.isFile) {
                continue
            }
            if (findChild(tree, DocumentsContract.getDocumentId(attachments), name, directory = false) == null) {
                writeFile(tree, attachments, name, source.readBytes())
            }
        }
        for (name in listFiles(tree, attachments)) {
            if (!name.endsWith(FolderSyncPolicy.ATTACHMENT_EXT)) {
                continue
            }
            val id = name.removeSuffix(FolderSyncPolicy.ATTACHMENT_EXT)
            if (!liveIds.contains(id)) {
                findChild(tree, DocumentsContract.getDocumentId(attachments), name, directory = false)?.let {
                    DocumentsContract.deleteDocument(resolver, it)
                }
            }
        }
    }

    fun restoreAttachments(tree: Uri, localDir: String) {
        val dir = restoreSyncDir(tree) ?: return
        val attachments =
            findChild(tree, DocumentsContract.getDocumentId(dir), FolderSyncPolicy.ATTACHMENTS_DIR, directory = true)
                ?: return
        val local = java.io.File(localDir)
        local.mkdirs()
        for (name in listFiles(tree, attachments)) {
            if (!name.endsWith(FolderSyncPolicy.ATTACHMENT_EXT)) {
                continue
            }
            val dest = java.io.File(local, name)
            if (dest.isFile) {
                continue
            }
            readFile(tree, attachments, name)?.let { dest.writeBytes(it) }
        }
    }

    private fun restoreSyncDir(tree: Uri): Uri? {
        val root = documentUri(tree)
        val rootId = documentId(tree)
        findChild(tree, rootId, FolderSyncPolicy.DIR_NAME, directory = true)?.let {
            return it
        }
        return root
    }

    private fun ensureAttachmentsDir(tree: Uri, dir: Uri): Uri {
        findChild(tree, DocumentsContract.getDocumentId(dir), FolderSyncPolicy.ATTACHMENTS_DIR, directory = true)?.let {
            return it
        }
        return DocumentsContract.createDocument(
            resolver,
            dir,
            Document.MIME_TYPE_DIR,
            FolderSyncPolicy.ATTACHMENTS_DIR,
        ) ?: throw FileNotFoundException("attachments")
    }

    private fun listFiles(tree: Uri, dir: Uri): List<String> {
        val names = mutableListOf<String>()
        val children =
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getDocumentId(dir))
        resolver.query(
            children,
            arrayOf(Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE),
            null,
            null,
            null,
        )?.use { cursor ->
            val nameCol = cursor.getColumnIndexOrThrow(Document.COLUMN_DISPLAY_NAME)
            val mimeCol = cursor.getColumnIndexOrThrow(Document.COLUMN_MIME_TYPE)
            while (cursor.moveToNext()) {
                val mime = cursor.getString(mimeCol) ?: ""
                if (mime == Document.MIME_TYPE_DIR) {
                    continue
                }
                cursor.getString(nameCol)?.let { names.add(it) }
            }
        }
        return names
    }

    fun readVault(tree: Uri): ByteArray? {
        val dir = ensureSyncDir(tree)
        return readFile(tree, dir, FolderSyncPolicy.VAULT_FILE)
    }

    /** Restore accepts the parent folder or the Keyvault folder itself. */
    fun findRestoreVault(tree: Uri): ByteArray? {
        val root = documentUri(tree)
        val rootId = documentId(tree)
        findChild(tree, rootId, FolderSyncPolicy.DIR_NAME, directory = true)?.let { child ->
            readFile(tree, child, FolderSyncPolicy.VAULT_FILE)?.let {
                return it
            }
        }
        return readFile(tree, root, FolderSyncPolicy.VAULT_FILE)
    }

    private fun rotateBackups(tree: Uri, dir: Uri) {
        val live = readFile(tree, dir, FolderSyncPolicy.VAULT_FILE) ?: return
        for (index in (FolderSyncPolicy.BACKUP_COPIES - 1) downTo 1) {
            val from = readFile(tree, dir, FolderSyncPolicy.backupName(index)) ?: continue
            writeFile(tree, dir, FolderSyncPolicy.backupName(index + 1), from)
        }
        writeFile(tree, dir, FolderSyncPolicy.backupName(1), live)
    }

    private fun writeFile(tree: Uri, dir: Uri, name: String, bytes: ByteArray) {
        val existing = findChild(tree, DocumentsContract.getDocumentId(dir), name, directory = false)
        val target =
            existing
                ?: DocumentsContract.createDocument(
                    resolver,
                    dir,
                    "application/octet-stream",
                    name,
                )
                ?: throw FileNotFoundException(name)
        resolver.openOutputStream(target, "wt")?.use { stream ->
            stream.write(bytes)
            stream.flush()
        } ?: throw FileNotFoundException(name)
    }

    private fun readFile(tree: Uri, dir: Uri, name: String): ByteArray? {
        val child =
            findChild(tree, DocumentsContract.getDocumentId(dir), name, directory = false)
                ?: return null
        return resolver.openInputStream(child)?.use { it.readBytes() }
    }

    private fun findChild(
        tree: Uri,
        parentId: String,
        name: String,
        directory: Boolean,
    ): Uri? {
        val children =
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId)
        resolver.query(
            children,
            arrayOf(
                Document.COLUMN_DOCUMENT_ID,
                Document.COLUMN_DISPLAY_NAME,
                Document.COLUMN_MIME_TYPE,
            ),
            null,
            null,
            null,
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(Document.COLUMN_DOCUMENT_ID)
            val nameCol = cursor.getColumnIndexOrThrow(Document.COLUMN_DISPLAY_NAME)
            val mimeCol = cursor.getColumnIndexOrThrow(Document.COLUMN_MIME_TYPE)
            while (cursor.moveToNext()) {
                val childName = cursor.getString(nameCol) ?: continue
                if (!childName.equals(name, ignoreCase = true)) {
                    continue
                }
                val mime = cursor.getString(mimeCol) ?: ""
                val isDir = mime == Document.MIME_TYPE_DIR
                if (isDir != directory) {
                    continue
                }
                return DocumentsContract.buildDocumentUriUsingTree(tree, cursor.getString(idCol))
            }
        }
        return null
    }

    private fun documentUri(tree: Uri): Uri {
        return DocumentsContract.buildDocumentUriUsingTree(tree, documentId(tree))
    }

    private fun documentId(tree: Uri): String {
        return DocumentsContract.getTreeDocumentId(tree)
    }
}
