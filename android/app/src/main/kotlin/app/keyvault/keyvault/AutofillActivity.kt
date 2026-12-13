package app.keyvault.keyvault

import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.autofill.AutofillManager
import android.service.autofill.Dataset
import android.service.autofill.FillResponse
import android.view.WindowManager
import android.view.autofill.AutofillValue
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Unlock, pick, save, and signer-warning screen. FLAG_SECURE is on for the
 * whole activity. Secrets reach a dataset only in [deliverFill], after Dart
 * has unlocked the vault.
 */
class AutofillActivity : FlutterFragmentActivity() {
    override fun getDartEntrypointFunctionName(): String = "autofillMain"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AutofillBridge.CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pending" -> result.success(pendingMap())
                    "finishFill" -> {
                        deliverFill(
                            call.argument<String>("username") ?: "",
                            call.argument<String>("password") ?: "",
                        )
                        result.success(null)
                    }
                    "finishSave" -> {
                        AutofillBridge.completeSave()
                        finish()
                        result.success(null)
                    }
                    "cancel" -> {
                        AutofillBridge.cancel()
                        setResult(RESULT_CANCELED)
                        finish()
                        result.success(null)
                    }
                    "status" -> result.success(AutofillStatus.enabled(this))
                    "enable" -> {
                        AutofillStatus.open(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.keyvault/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "clock") {
                    val boot = try {
                        Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
                    } catch (_: Settings.SettingNotFoundException) {
                        0
                    }
                    result.success(
                        mapOf(
                            "wallMs" to System.currentTimeMillis(),
                            "elapsedMs" to SystemClock.elapsedRealtime().toString(),
                            "bootCount" to boot,
                        ),
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun pendingMap(): Map<String, String>? {
        val mode = intent.getStringExtra(AutofillBridge.EXTRA_MODE) ?: return null
        if (mode == "save") {
            val save = AutofillBridge.save ?: return null
            return mapOf(
                "mode" to "save",
                "package" to save.packageName,
                "cert" to save.certSha256,
                "host" to save.webDomain,
                "title" to save.title,
                "username" to save.username,
                "password" to save.password,
            )
        }
        val fill = AutofillBridge.fill ?: return null
        return mapOf(
            "mode" to "fill",
            "package" to fill.packageName,
            "cert" to fill.certSha256,
            "host" to fill.webDomain,
            "title" to "",
            "username" to "",
            "password" to "",
        )
    }

    private fun deliverFill(username: String, password: String) {
        val fill = AutofillBridge.fill
        if (fill == null) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }
        val dataset = Dataset.Builder()
        fill.usernameId?.let { id ->
            dataset.setValue(id, AutofillValue.forText(username))
        }
        fill.passwordId?.let { id ->
            dataset.setValue(id, AutofillValue.forText(password))
        }
        val response = FillResponse.Builder().addDataset(dataset.build()).build()
        val data = Intent().putExtra(AutofillManager.EXTRA_AUTHENTICATION_RESULT, response)
        AutofillBridge.fill = null
        setResult(RESULT_OK, data)
        finish()
    }
}
