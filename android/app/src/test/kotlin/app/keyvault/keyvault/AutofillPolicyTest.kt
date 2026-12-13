package app.keyvault.keyvault

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AutofillPolicyTest {
    @Test
    fun unauthenticatedPlaceholderIsEmpty() {
        val value = AutofillPolicy.placeholder()
        assertEquals("", value)
        assertFalse(AutofillPolicy.carriesSecret(value))
        assertEquals("Keyvault", AutofillPolicy.presentation)
    }

    @Test
    fun passwordHintsBeatUsernameHints() {
        assertEquals(
            FieldKind.Password,
            classifyField(listOf("username", "password"), passwordInput = false),
        )
        assertEquals(
            FieldKind.Password,
            classifyField(emptyList(), passwordInput = true),
        )
        assertEquals(
            FieldKind.Username,
            classifyField(listOf("emailAddress"), passwordInput = false),
        )
        assertEquals(
            FieldKind.Ignore,
            classifyField(listOf("name"), passwordInput = false),
        )
    }
}
