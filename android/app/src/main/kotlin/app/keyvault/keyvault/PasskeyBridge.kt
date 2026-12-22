package app.keyvault.keyvault

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.util.Base64
import java.security.MessageDigest

/**
 * In-memory handoff between Credential Manager and [PasskeyProviderActivity].
 * Private keys never enter this object. [toString] omits request JSON.
 */
internal object PasskeyBridge {
    const val CHANNEL = "app.keyvault/passkeys"
    const val EXTRA_MODE = "keyvault_passkey_mode"
    const val EXTRA_CREDENTIAL_ID = "keyvault_passkey_credential_id"

    class Pending(
        val mode: String,
        val requestJson: String,
        val origin: String,
        val clientDataHash: ByteArray?,
        val callingPackage: String,
        val callingCertSha256: String,
        val credentialId: String,
        val rpId: String,
        val userName: String,
    ) {
        override fun toString(): String = "Pending($mode)"
    }

    @Volatile
    var pending: Pending? = null

    @Volatile
    var unlocked: Boolean = false

    @Volatile
    var summaries: List<Map<String, String>> = emptyList()

    fun clearPending() {
        pending = null
    }
}

internal object PasskeyStatus {
    fun supported(): Boolean = Build.VERSION.SDK_INT >= 34

    fun enabled(context: Context): Boolean {
        if (!supported()) {
            return false
        }
        val raw = Settings.Secure.getString(
            context.contentResolver,
            "credential_service",
        ) ?: return false
        return raw.split(':', ',').any { token ->
            token.contains(context.packageName)
        }
    }

    fun open(activity: Activity) {
        val intents = listOf(
            Intent("android.settings.CREDENTIAL_PROVIDER"),
            Intent(Settings.ACTION_SYNC_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in intents) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (intent.resolveActivity(activity.packageManager) != null) {
                activity.startActivity(intent)
                return
            }
        }
    }

    fun privilegedAllowlist(context: Context): String {
        return context.resources.openRawResource(R.raw.passkey_privileged_apps)
            .bufferedReader()
            .use { it.readText() }
    }

    fun apkKeyHashOrigin(certSha256: String): String {
        val hex = certSha256.replace(":", "")
        if (hex.length != 64) {
            return ""
        }
        val bytes = ByteArray(32) { index ->
            hex.substring(index * 2, index * 2 + 2).toInt(16).toByte()
        }
        val encoded = Base64.encodeToString(
            bytes,
            Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING,
        )
        return "android:apk-key-hash:$encoded"
    }

    fun signingCertSha256(context: Context, packageName: String): String {
        return try {
            val info = context.packageManager.getPackageInfo(
                packageName,
                PackageManager.GET_SIGNING_CERTIFICATES,
            )
            val cert = info.signingInfo?.apkContentsSigners?.firstOrNull() ?: return ""
            val digest = MessageDigest.getInstance("SHA-256").digest(cert.toByteArray())
            digest.joinToString(":") { byte -> "%02X".format(byte) }
        } catch (_: Exception) {
            ""
        }
    }
}
