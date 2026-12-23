package app.keyvault.keyvault

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FolderSyncPolicyTest {
    @Test
    fun createsAChildUnlessThePickedFolderIsAlreadyKeyvault() {
        assertTrue(FolderSyncPolicy.needsChildFolder("Documents"))
        assertTrue(FolderSyncPolicy.needsChildFolder("Download"))
        assertFalse(FolderSyncPolicy.needsChildFolder("Keyvault"))
        assertFalse(FolderSyncPolicy.needsChildFolder("keyvault"))
        assertEquals("vault.keyvault.bak.1", FolderSyncPolicy.backupName(1))
        assertEquals(5, FolderSyncPolicy.BACKUP_COPIES)
        assertEquals("keyvault.kvault", FolderSyncPolicy.LOCAL_VAULT_FILE)
    }

    @Test
    fun readableTreePathFormatsStorageIds() {
        assertEquals(
            "Internal storage/Documents/KeyVault",
            FolderSyncPolicy.readableTreePath("primary:Documents/KeyVault"),
        )
        assertEquals(
            "Internal storage",
            FolderSyncPolicy.readableTreePath("primary:"),
        )
        assertEquals(
            "1234-ABCD/Folder/Subfolder",
            FolderSyncPolicy.readableTreePath("1234-ABCD:Folder/Subfolder"),
        )
        assertEquals(
            "Download",
            FolderSyncPolicy.readableTreePath("", "Download"),
        )
    }

    @Test
    fun friendlyFolderNameDecodesTreeUris() {
        assertEquals("Documents", FolderSyncPolicy.friendlyFolderName("Documents"))
        assertEquals(
            "Documents",
            FolderSyncPolicy.friendlyFolderName(
                "content://com.android.externalstorage.documents/tree/primary%3ADocuments",
            ),
        )
        assertEquals(
            "Keyvault",
            FolderSyncPolicy.friendlyFolderName(
                "content://com.android.externalstorage.documents/tree/primary%3A",
            ),
        )
    }
}
