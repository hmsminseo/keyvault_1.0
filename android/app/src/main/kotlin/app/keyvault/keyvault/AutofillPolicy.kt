package app.keyvault.keyvault

/**
 * What an autofill response may contain before the vault is unlocked.
 *
 * [placeholder] is the only value placed on a field in that response.
 * A non-empty string would be a secret, and [carriesSecret] is how the
 * unit test locks that rule.
 */
internal object AutofillPolicy {
    const val presentation = "Keyvault"

    fun placeholder(): String = ""

    fun carriesSecret(value: String): Boolean = value.isNotEmpty()
}

internal enum class FieldKind {
    Username,
    Password,
    Ignore,
}

/**
 * Password wins over username when a node is tagged as both.
 * [passwordInput] is true when the input type is a password variation.
 */
internal fun classifyField(hints: List<String>, passwordInput: Boolean): FieldKind {
    val folded = hints.map { it.lowercase() }
    val password = passwordInput || folded.any { hint ->
        hint == "password" || hint.contains("password")
    }
    if (password) {
        return FieldKind.Password
    }
    val username = folded.any { hint ->
        hint == "username" ||
            hint == "emailaddress" ||
            hint.contains("email") ||
            hint.contains("user")
    }
    return if (username) FieldKind.Username else FieldKind.Ignore
}
