package app.keyvault.keyvault

import android.content.pm.PackageManager
import android.os.Build
import android.service.autofill.FillRequest
import android.service.autofill.SaveRequest
import android.text.InputType
import android.view.View
import android.view.autofill.AutofillId
import java.security.MessageDigest

internal class ParsedAutofill(
    val usernameId: AutofillId?,
    val passwordId: AutofillId?,
    val packageName: String,
    val certSha256: String,
    val webDomain: String,
    val title: String,
    var username: String,
    var password: String,
) {
    fun fieldIds(): Array<AutofillId> {
        return listOfNotNull(usernameId, passwordId).toTypedArray()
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
                val text = node.autofillValue?.textValue?.toString()
                    ?: node.text?.toString()
                    ?: ""
                when (kind) {
                    FieldKind.Password -> {
                        passwordId = id
                        if (text.isNotEmpty()) {
                            password = text
                        }
                    }
                    FieldKind.Username -> {
                        usernameId = id
                        if (text.isNotEmpty()) {
                            username = text
                        }
                    }
                    FieldKind.Ignore -> Unit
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
