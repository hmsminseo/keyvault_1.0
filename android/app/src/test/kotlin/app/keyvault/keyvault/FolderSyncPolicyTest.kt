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
