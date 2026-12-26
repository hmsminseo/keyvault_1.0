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

    private var completed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
    }

    override fun onDestroy() {
        if (!completed && !isChangingConfigurations) {
            if (intent.getStringExtra(AutofillBridge.EXTRA_MODE) == "save") {
                AutofillBridge.cancelSave()
            } else {
                AutofillBridge.fill = null
            }
        }
        super.onDestroy()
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
                            emptyMap(),
                        )
                        result.success(null)
                    }
                    "finishFillFields" -> {
                        val raw = call.argument<Map<*, *>>("fields") ?: emptyMap<Any, Any>()
                        val fields = buildMap {
                            for ((key, value) in raw) {
                                val name = key as? String ?: continue
                                put(name, value?.toString().orEmpty())
                            }
                        }
                        deliverFill("", "", fields)
                        result.success(null)
                    }
                    "finishSave" -> {
                        AutofillBridge.completeSave()
                        completed = true
                        finish()
                        result.success(null)
                    }
                    "cancel" -> {
                        AutofillBridge.cancel()
                        completed = true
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
                "kind" to save.kind,
                "package" to save.packageName,
                "cert" to save.certSha256,
                "host" to save.webDomain,
                "title" to save.title,
                "username" to save.username,
                "password" to save.password,
                "holder" to save.holder,
                "number" to save.number,
                "expiry" to save.expiry,
                "cvv" to save.cvv,
                "name" to save.name,
                "email" to save.email,
                "phone" to save.phone,
                "address" to save.address,
            )
        }
        val fill = AutofillBridge.fill ?: return null
        return mapOf(
            "mode" to "fill",
            "kind" to fill.kind,
            "package" to fill.packageName,
            "cert" to fill.certSha256,
            "host" to fill.webDomain,
            "title" to "",
            "username" to "",
            "password" to "",
        )
    }

    private fun deliverFill(
        username: String,
        password: String,
        extras: Map<String, String>,
    ) {
        val fill = AutofillBridge.fill
        if (fill == null) {
            completed = true
            setResult(RESULT_CANCELED)
            finish()
            return
        }
        val dataset = Dataset.Builder()
        if (extras.isEmpty()) {
            fill.usernameId?.let { id ->
                dataset.setValue(id, AutofillValue.forText(username))
            }
            fill.passwordId?.let { id ->
                dataset.setValue(id, AutofillValue.forText(password))
            }
        } else {
            for (field in fill.fields) {
                val value = valueFor(field.kind, extras, username, password)
                if (value.isNotEmpty()) {
                    dataset.setValue(field.id, AutofillValue.forText(value))
                }
            }
        }
        val response = FillResponse.Builder().addDataset(dataset.build()).build()
        val data = Intent().putExtra(AutofillManager.EXTRA_AUTHENTICATION_RESULT, response)
        AutofillBridge.fill = null
        completed = true
        setResult(RESULT_OK, data)
        finish()
    }

    private fun valueFor(
        kind: FieldKind,
        extras: Map<String, String>,
        username: String,
        password: String,
    ): String {
        fun pick(vararg keys: String): String {
            for (key in keys) {
                val value = extras[key]
                if (!value.isNullOrEmpty()) {
                    return value
                }
            }
            return ""
        }
        return when (kind) {
            FieldKind.Username -> pick("username").ifEmpty { username }
            FieldKind.Email -> pick("email", "username").ifEmpty { username }
            FieldKind.Password -> pick("password").ifEmpty { password }
            FieldKind.Otp -> pick("otp", "totp")
            FieldKind.CardNumber -> pick("number")
            FieldKind.CardHolder -> pick("holder")
            FieldKind.CardExpiry -> pick("expiry")
            FieldKind.CardExpiryMonth -> pick("exp_month")
            FieldKind.CardExpiryYear -> pick("exp_year")
            FieldKind.CardCvv -> pick("cvv")
            FieldKind.PersonName -> pick("name")
            FieldKind.GivenName -> pick("first_name")
            FieldKind.FamilyName -> pick("last_name")
            FieldKind.Phone -> pick("phone")
            FieldKind.PostalAddress -> pick("address")
            FieldKind.PostalCode -> pick("postal_code")
            FieldKind.Ignore -> ""
        }
    }
}
