package app.keyvault.keyvault

import android.content.pm.PackageManager
import android.os.Build
import android.service.autofill.FillRequest
import android.service.autofill.SaveRequest
import android.text.InputType
import android.view.View
import android.view.autofill.AutofillId
import java.security.MessageDigest

internal class ParsedField(
    val id: AutofillId,
    val kind: FieldKind,
    var value: String,
)

internal class ParsedAutofill(
    val usernameId: AutofillId?,
    val passwordId: AutofillId?,
    val packageName: String,
    val certSha256: String,
    val webDomain: String,
    val title: String,
    var username: String,
    var password: String,
    val fields: List<ParsedField>,
) {
    fun fieldIds(): Array<AutofillId> {
        return fields.map { it.id }.distinct().toTypedArray()
    }

    fun hasPassword(): Boolean =
        passwordId != null || fields.any { it.kind == FieldKind.Password }

    fun hasLogin(): Boolean = fields.any { it.kind.isLogin() && it.kind != FieldKind.Otp } ||
        usernameId != null ||
        passwordId != null

    fun hasCard(): Boolean = fields.any { it.kind.isCard() }

    fun hasIdentity(): Boolean = fields.any { it.kind.isIdentity() && it.kind != FieldKind.Email } ||
        (fields.any { it.kind == FieldKind.Email } && passwordId == null && usernameId == null)

    fun saveKind(): String {
        return autofillFormKind(
            hasPassword = hasPassword(),
            hasCard = hasCard(),
            hasIdentity = hasIdentity(),
            hasLogin = hasLogin(),
        )
    }

    fun fillKind(cardsOn: Boolean, identityOn: Boolean): String {
        return autofillFormKind(
            hasPassword = hasPassword(),
            hasCard = hasCard() && cardsOn,
            hasIdentity = hasIdentity() && identityOn,
            hasLogin = hasLogin(),
            cardsOn = cardsOn,
            identityOn = identityOn,
        )
    }

    fun valueOf(kind: FieldKind): String {
        return fields.firstOrNull { it.kind == kind }?.value.orEmpty()
    }

    fun wipe() {
        password = ""
        username = ""
        for (field in fields) {
            field.value = ""
        }
    }

    override fun toString(): String {
        return "ParsedAutofill"
    }
}

internal object AutofillParser {
    fun fromFill(packageManager: PackageManager, request: FillRequest): ParsedAutofill? {
        val structure = request.fillContexts.lastOrNull()?.structure ?: return null
        return read(packageManager, structure)
    }

    fun fromSave(packageManager: PackageManager, request: SaveRequest): ParsedAutofill? {
        val structure = request.fillContexts.lastOrNull()?.structure ?: return null
        return read(packageManager, structure)
    }

    private fun read(
        packageManager: PackageManager,
        structure: android.app.assist.AssistStructure,
    ): ParsedAutofill {
        val packageName = structure.activityComponent?.packageName.orEmpty()
        var usernameId: AutofillId? = null
        var passwordId: AutofillId? = null
        var username = ""
        var password = ""
        var webDomain = ""
        val fields = mutableListOf<ParsedField>()
        for (window in 0 until structure.windowNodeCount) {
            val root = structure.getWindowNodeAt(window).rootViewNode ?: continue
            walk(root) { node ->
                val domain = node.webDomain
                if (!domain.isNullOrEmpty()) {
                    webDomain = domain
                }
                val id = node.autofillId ?: return@walk
                if (node.autofillType != View.AUTOFILL_TYPE_TEXT) {
                    return@walk
                }
                val hints = node.autofillHints?.toList().orEmpty()
                val kind = classifyField(hints, passwordInput(node.inputType))
                if (kind == FieldKind.Ignore) {
                    return@walk
                }
                val text = node.autofillValue?.textValue?.toString()
                    ?: node.text?.toString()
                    ?: ""
                fields.add(ParsedField(id, kind, text))
                when (kind) {
                    FieldKind.Password -> {
                        passwordId = id
                        if (text.isNotEmpty()) {
                            password = text
                        }
                    }
                    FieldKind.Username, FieldKind.Email -> {
                        if (usernameId == null) {
                            usernameId = id
                        }
                        if (text.isNotEmpty() && username.isEmpty()) {
                            username = text
                        }
                    }
                    else -> Unit
                }
            }
        }
        return ParsedAutofill(
            usernameId = usernameId,
            passwordId = passwordId,
            packageName = packageName,
            certSha256 = certSha256(packageManager, packageName),
            webDomain = webDomain,
            title = appLabel(packageManager, packageName),
            username = username,
            password = password,
            fields = fields,
        )
    }

    private fun walk(
        node: android.app.assist.AssistStructure.ViewNode,
        visit: (android.app.assist.AssistStructure.ViewNode) -> Unit,
    ) {
        visit(node)
        for (index in 0 until node.childCount) {
            walk(node.getChildAt(index), visit)
        }
    }

    private fun passwordInput(inputType: Int): Boolean {
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        return variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
            variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
    }

    fun certSha256(packageManager: PackageManager, packageName: String): String {
        if (packageName.isEmpty()) {
            return ""
        }
        return try {
            val info = packageManager.getPackageInfo(
                packageName,
                PackageManager.GET_SIGNING_CERTIFICATES,
            )
            val cert = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.signingInfo?.apkContentsSigners?.firstOrNull()
            } else {
                null
            } ?: return ""
            val digest = MessageDigest.getInstance("SHA-256").digest(cert.toByteArray())
            digest.joinToString("") { byte -> "%02x".format(byte) }
        } catch (_: Exception) {
            ""
        }
    }

    private fun appLabel(packageManager: PackageManager, packageName: String): String {
        if (packageName.isEmpty()) {
            return ""
        }
        return try {
            val info = packageManager.getApplicationInfo(packageName, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            packageName
        }
    }
}
