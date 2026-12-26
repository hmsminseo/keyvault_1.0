package app.keyvault.keyvault

/**
 * What an autofill response may contain before the vault is unlocked.
 *
 * [placeholder] is the only value placed on a field in that response.
 * A non-empty string would be a secret, and [carriesSecret] is how the
 * unit test locks that rule.
 */
internal object AutofillPolicy {
    const val presentation = "Keyvault 1.0"

    fun placeholder(): String = ""

    fun carriesSecret(value: String): Boolean = value.isNotEmpty()
}

internal enum class FieldKind {
    Username,
    Password,
    Otp,
    CardNumber,
    CardHolder,
    CardExpiry,
    CardExpiryMonth,
    CardExpiryYear,
    CardCvv,
    PersonName,
    GivenName,
    FamilyName,
    Email,
    Phone,
    PostalAddress,
    PostalCode,
    Ignore,
}

/**
 * Password wins over username when a node is tagged as both.
 * [passwordInput] is true when the input type is a password variation.
 */
internal fun classifyField(hints: List<String>, passwordInput: Boolean): FieldKind {
    val folded = hints.map { it.lowercase().replace("-", "").replace("_", "") }
    val password = passwordInput || folded.any { hint ->
        hint == "password" || hint.contains("password")
    }
    if (password) {
        return FieldKind.Password
    }
    if (folded.any { hint ->
            hint.contains("otp") ||
                hint.contains("onetimecode") ||
                hint.contains("2fa")
        }
    ) {
        return FieldKind.Otp
    }
    if (folded.any { it.contains("creditcardnumber") || it == "cardnumber" }) {
        return FieldKind.CardNumber
    }
    if (folded.any { it.contains("creditcardsecuritycode") || it.contains("cvv") || it == "cvc" }) {
        return FieldKind.CardCvv
    }
    if (folded.any { it.contains("creditcardexpirationmonth") }) {
        return FieldKind.CardExpiryMonth
    }
    if (folded.any { it.contains("creditcardexpirationyear") }) {
        return FieldKind.CardExpiryYear
    }
    if (folded.any {
            it.contains("creditcardexpirationdate") ||
                it.contains("creditcardexpirationday") ||
                it == "ccexp"
        }
    ) {
        return FieldKind.CardExpiry
    }
    if (folded.any { it.contains("creditcardholder") || it.contains("cardholder") }) {
        return FieldKind.CardHolder
    }
    if (folded.any { it == "personname" || it == "name" }) {
        return FieldKind.PersonName
    }
    if (folded.any { it.contains("persongivenname") || it == "givenname" || it == "firstname" }) {
        return FieldKind.GivenName
    }
    if (folded.any { it.contains("personfamilyname") || it == "familyname" || it == "lastname" }) {
        return FieldKind.FamilyName
    }
    if (folded.any { it.contains("postaladdress") || it == "streetaddress" || it == "address" }) {
        return FieldKind.PostalAddress
    }
    if (folded.any { it.contains("postalcode") || it == "zip" }) {
        return FieldKind.PostalCode
    }
    if (folded.any { it.contains("phone") }) {
        return FieldKind.Phone
    }
    val username = folded.any { hint ->
        hint == "username" ||
            hint == "emailaddress" ||
            hint.contains("email") ||
            hint.contains("user")
    }
    if (username) {
        return if (folded.any { it.contains("email") }) FieldKind.Email else FieldKind.Username
    }
    return FieldKind.Ignore
}

internal fun FieldKind.isLogin(): Boolean =
    this == FieldKind.Username || this == FieldKind.Password || this == FieldKind.Email || this == FieldKind.Otp

internal fun FieldKind.isCard(): Boolean =
    this == FieldKind.CardNumber ||
        this == FieldKind.CardHolder ||
        this == FieldKind.CardExpiry ||
        this == FieldKind.CardExpiryMonth ||
        this == FieldKind.CardExpiryYear ||
        this == FieldKind.CardCvv

internal fun FieldKind.isIdentity(): Boolean =
    this == FieldKind.PersonName ||
        this == FieldKind.GivenName ||
        this == FieldKind.FamilyName ||
        this == FieldKind.Email ||
        this == FieldKind.Phone ||
        this == FieldKind.PostalAddress ||
        this == FieldKind.PostalCode

/**
 * Password fields make the form a login. A card or identity form that also
 * has an email field stays a card or identity form.
 */
internal fun autofillFormKind(
    hasPassword: Boolean,
    hasCard: Boolean,
    hasIdentity: Boolean,
    hasLogin: Boolean,
    cardsOn: Boolean = true,
    identityOn: Boolean = true,
): String {
    if (hasPassword) {
        return "login"
    }
    if (hasCard && cardsOn) {
        return "card"
    }
    if (hasIdentity && identityOn) {
        return "identity"
    }
    if (hasLogin) {
        return "login"
    }
    return "login"
}
