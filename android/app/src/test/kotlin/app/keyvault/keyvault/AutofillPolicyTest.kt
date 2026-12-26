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
        assertEquals("Keyvault 1.0", AutofillPolicy.presentation)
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
            FieldKind.Email,
            classifyField(listOf("emailAddress"), passwordInput = false),
        )
        assertEquals(
            FieldKind.PersonName,
            classifyField(listOf("name"), passwordInput = false),
        )
    }

    @Test
    fun cardAndIdentityHintsAreRecognized() {
        assertEquals(
            FieldKind.CardNumber,
            classifyField(listOf("creditCardNumber"), passwordInput = false),
        )
        assertEquals(
            FieldKind.CardCvv,
            classifyField(listOf("creditCardSecurityCode"), passwordInput = false),
        )
        assertEquals(
            FieldKind.CardExpiryMonth,
            classifyField(listOf("creditCardExpirationMonth"), passwordInput = false),
        )
        assertEquals(
            FieldKind.PostalAddress,
            classifyField(listOf("postalAddress"), passwordInput = false),
        )
        assertEquals(
            FieldKind.Phone,
            classifyField(listOf("phone"), passwordInput = false),
        )
        assertEquals(
            FieldKind.Otp,
            classifyField(listOf("smsOTPCode"), passwordInput = false),
        )
        assertTrue(FieldKind.CardNumber.isCard())
        assertTrue(FieldKind.Phone.isIdentity())
    }

    @Test
    fun cardAndIdentityFormsStayOffTheLoginPathWhenEmailIsPresent() {
        assertEquals(
            "card",
            autofillFormKind(
                hasPassword = false,
                hasCard = true,
                hasIdentity = true,
                hasLogin = true,
            ),
        )
        assertEquals(
            "identity",
            autofillFormKind(
                hasPassword = false,
                hasCard = false,
                hasIdentity = true,
                hasLogin = true,
            ),
        )
        assertEquals(
            "login",
            autofillFormKind(
                hasPassword = true,
                hasCard = true,
                hasIdentity = true,
                hasLogin = true,
            ),
        )
        assertEquals(
            "login",
            autofillFormKind(
                hasPassword = false,
                hasCard = false,
                hasIdentity = false,
                hasLogin = true,
            ),
        )
    }
}
