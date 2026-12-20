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
    }
}
