package app.keyvault.keyvault

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import androidx.credentials.CreatePublicKeyCredentialResponse
import androidx.credentials.GetCredentialResponse
import androidx.credentials.PublicKeyCredential
import androidx.credentials.exceptions.CreateCredentialUnknownException
import androidx.credentials.exceptions.GetCredentialUnknownException
import androidx.credentials.provider.PendingIntentHandler
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Unlock, confirm, create, and assert screen for Credential Manager.
 * FLAG_SECURE stays on for the whole activity.
 */
class PasskeyProviderActivity : FlutterFragmentActivity() {
    override fun getDartEntrypointFunctionName(): String = "passkeyMain"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        val mode = intent.getStringExtra(PasskeyBridge.EXTRA_MODE)
        val credentialId = intent.getStringExtra(PasskeyBridge.EXTRA_CREDENTIAL_ID) ?: ""
        if (mode == "create") {
            val request = PendingIntentHandler.retrieveProviderCreateCredentialRequest(intent)
            if (request != null) {
                fillCreate(request, credentialId)
            }
        } else if (mode == "get") {
            val request = PendingIntentHandler.retrieveProviderGetCredentialRequest(intent)
            if (request != null) {
                fillGet(request, credentialId)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PasskeyBridge.CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pending" -> result.success(pendingMap())
                    "setUnlocked" -> {
                        PasskeyBridge.unlocked = call.argument<Boolean>("unlocked") ?: false
                        @Suppress("UNCHECKED_CAST")
                        val rows = call.argument<List<Map<String, String>>>("passkeys")
                        if (rows != null) {
                            PasskeyBridge.summaries = rows
                        }
                        result.success(null)
                    }
                    "finishCreate" -> {
                        val json = call.argument<String>("responseJson") ?: ""
                        finishCreate(json)
                        result.success(null)
                    }
                    "finishGet" -> {
                        val json = call.argument<String>("responseJson") ?: ""
                        finishGet(json)
                        result.success(null)
                    }
                    "cancel" -> {
                        cancel()
                        result.success(null)
                    }
                    "status" -> {
                        val supported = try {
                            PasskeyStatus.supported()
                        } catch (_: Throwable) {
                            android.os.Build.VERSION.SDK_INT >= 34
                        }
                        val enabled = try {
                            PasskeyStatus.enabled(this)
                        } catch (_: Throwable) {
                            false
                        }
                        result.success(
                            mapOf(
                                "supported" to supported,
                                "enabled" to enabled,
                            ),
                        )
                    }
                    "openSettings" -> {
                        if (PasskeyStatus.open(this)) {
                            result.success(null)
                        } else {
                            result.error("passkey_settings", "unavailable", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun fillCreate(
        request: androidx.credentials.provider.ProviderCreateCredentialRequest,
        credentialId: String,
    ) {
        val calling = request.callingRequest
        if (calling !is androidx.credentials.CreatePublicKeyCredentialRequest) {
            return
        }
        val origin = originOf(request.callingAppInfo, calling.clientDataHash)
        PasskeyBridge.pending = PasskeyBridge.Pending(
            mode = "create",
            requestJson = calling.requestJson,
            origin = origin,
            clientDataHash = calling.clientDataHash,
            callingPackage = request.callingAppInfo.packageName,
            callingCertSha256 = PasskeyStatus.signingCertSha256(
                this,
                request.callingAppInfo.packageName,
            ),
            credentialId = credentialId,
            rpId = "",
            userName = "",
        )
    }

    private fun fillGet(
        request: androidx.credentials.provider.ProviderGetCredentialRequest,
        credentialId: String,
    ) {
        val option = request.credentialOptions
            .filterIsInstance<androidx.credentials.GetPublicKeyCredentialOption>()
            .firstOrNull() ?: return
        val origin = originOf(request.callingAppInfo, option.clientDataHash)
        PasskeyBridge.pending = PasskeyBridge.Pending(
            mode = "get",
            requestJson = option.requestJson,
            origin = origin,
            clientDataHash = option.clientDataHash,
            callingPackage = request.callingAppInfo.packageName,
            callingCertSha256 = PasskeyStatus.signingCertSha256(
                this,
                request.callingAppInfo.packageName,
            ),
            credentialId = credentialId,
            rpId = "",
            userName = "",
        )
    }

    private fun originOf(
        callingAppInfo: androidx.credentials.provider.CallingAppInfo,
        clientDataHash: ByteArray?,
    ): String {
        val privileged = try {
            callingAppInfo.getOrigin(PasskeyStatus.privilegedAllowlist(this))
        } catch (_: Exception) {
            null
        }
        if (!privileged.isNullOrEmpty()) {
            return privileged
        }
        if (clientDataHash != null) {
            val cert = PasskeyStatus.signingCertSha256(this, callingAppInfo.packageName)
            return PasskeyStatus.apkKeyHashOrigin(cert)
        }
        return ""
    }

    private fun pendingMap(): Map<String, Any?>? {
        val pending = PasskeyBridge.pending ?: return null
        return mapOf(
            "mode" to pending.mode,
            "requestJson" to pending.requestJson,
            "origin" to pending.origin,
            "clientDataHash" to pending.clientDataHash,
            "callingPackage" to pending.callingPackage,
            "callingCertSha256" to pending.callingCertSha256,
            "credentialId" to pending.credentialId,
            "rpId" to pending.rpId,
            "userName" to pending.userName,
        )
    }

    private fun finishCreate(responseJson: String) {
        if (responseJson.isEmpty()) {
            cancel()
            return
        }
        val result = Intent()
        PendingIntentHandler.setCreateCredentialResponse(
            result,
            CreatePublicKeyCredentialResponse(responseJson),
        )
        PasskeyBridge.clearPending()
        setResult(RESULT_OK, result)
        finish()
    }

    private fun finishGet(responseJson: String) {
        if (responseJson.isEmpty()) {
            cancel()
            return
        }
        val result = Intent()
        PendingIntentHandler.setGetCredentialResponse(
            result,
            GetCredentialResponse(PublicKeyCredential(responseJson)),
        )
        PasskeyBridge.clearPending()
        setResult(RESULT_OK, result)
        finish()
    }

    private fun cancel() {
        val result = Intent()
        val mode = PasskeyBridge.pending?.mode
        if (mode == "create") {
            PendingIntentHandler.setCreateCredentialException(
                result,
                CreateCredentialUnknownException("cancelled"),
            )
        } else {
            PendingIntentHandler.setGetCredentialException(
                result,
                GetCredentialUnknownException("cancelled"),
            )
        }
        PasskeyBridge.clearPending()
        setResult(RESULT_OK, result)
        finish()
    }
}
