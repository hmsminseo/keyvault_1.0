package app.keyvault.keyvault

import android.content.ClipData
import android.content.ClipDescription
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.core.view.WindowCompat
import java.io.File
import java.security.MessageDigest
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    /**
     * Root back backgrounds the task. Finishing the activity would drop the
     * Flutter state and could lock the vault even when lock-on-leave is off.
     * Dart handles in-app pages before it asks for this.
     *
     * Flutter 3.50 delivers SystemNavigator.pop to the fragment, not the
     * activity, so the hook lives on [KeyvaultFlutterFragment].
     */
    override fun createFlutterFragment(): FlutterFragment {
        val mode = renderMode
        val transparencyMode =
            if (backgroundMode == BackgroundMode.opaque) {
                TransparencyMode.opaque
            } else {
                TransparencyMode.transparent
            }
        val builder =
            FlutterFragment.NewEngineFragmentBuilder(KeyvaultFlutterFragment::class.java)
                .dartEntrypoint(dartEntrypointFunctionName)
                .initialRoute(initialRoute)
                .appBundlePath(appBundlePath)
                .handleDeeplinking(shouldHandleDeeplinking())
                .renderMode(mode)
                .transparencyMode(transparencyMode)
                .shouldAttachEngineToActivity(shouldAttachEngineToActivity())
                .shouldDelayFirstAndroidViewDraw(mode == RenderMode.surface)
                .shouldAutomaticallyHandleOnBackPressed(true)
        dartEntrypointLibraryUri?.let { builder.dartLibraryUri(it) }
        dartEntrypointArgs?.let { builder.dartEntrypointArgs(it) }
        return builder.build()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
        val nightMode = resources.configuration.uiMode and
            android.content.res.Configuration.UI_MODE_NIGHT_MASK
        val lightBackground = nightMode != android.content.res.Configuration.UI_MODE_NIGHT_YES
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = lightBackground
            isAppearanceLightNavigationBars = lightBackground
        }
        // Block screenshots and the recents preview.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        preferHighestRefreshRate()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/window",
        ).setMethodCallHandler { call, result ->
            if (call.method == "setSecure") {
                val secure = call.argument<Boolean>("secure") ?: true
                if (secure) {
                    window.setFlags(
                        WindowManager.LayoutParams.FLAG_SECURE,
                        WindowManager.LayoutParams.FLAG_SECURE,
                    )
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/clipboard",
        ).setMethodCallHandler { call, result ->
            val clipboard = getSystemService(CLIPBOARD_SERVICE) as android.content.ClipboardManager
            when (call.method) {
                "setSensitive" -> {
                    val text = call.argument<String>("text") ?: ""
                    val clip = ClipData.newPlainText("keyvault", text)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val extras = PersistableBundle()
                        extras.putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                        clip.description.extras = extras
                    }
                    clipboard.setPrimaryClip(clip)
                    result.success(null)
                }
                "clear" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        clipboard.clearPrimaryClip()
                    } else {
                        clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AutofillBridge.CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(AutofillStatus.enabled(this))
                "enable" -> {
                    AutofillStatus.open(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/device",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "clock" -> result.success(clockSample())
                "integrity" -> result.success(integritySample())
                "keystore" -> result.success(keystoreLevel())
                else -> result.notImplemented()
            }
        }
    }

    private fun clockSample(): Map<String, Any> {
        val boot = try {
            Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
        } catch (_: Settings.SettingNotFoundException) {
            0
        }
        return mapOf(
            "wallMs" to System.currentTimeMillis(),
            "elapsedMs" to SystemClock.elapsedRealtime().toString(),
            "bootCount" to boot,
        )
    }

    private fun integritySample(): Map<String, Any> {
        return mapOf(
            "cert" to signingCertSha256(),
            "root" to rootSigns(),
        )
    }

    private fun signingCertSha256(): String {
        val info = packageManager.getPackageInfo(
            packageName,
            PackageManager.GET_SIGNING_CERTIFICATES,
        )
        val cert = info.signingInfo?.apkContentsSigners?.firstOrNull() ?: return ""
        val digest = MessageDigest.getInstance("SHA-256").digest(cert.toByteArray())
        return digest.joinToString(":") { byte -> "%02X".format(byte) }
    }

    private fun rootSigns(): List<String> {
        val signs = mutableListOf<String>()
        if (Build.TAGS?.contains("test-keys") == true) {
            signs.add("test-keys")
        }
        val paths = listOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/system/su",
            "/system/bin/.ext/.su",
            "/system/usr/we-need-root/su",
            "/sbin/.magisk",
            "/data/adb/magisk",
            "/system/app/Superuser.apk",
            "/system/app/SuperSU.apk",
        )
        for (path in paths) {
            if (File(path).exists()) {
                signs.add(path)
            }
        }
        return signs
    }

    private fun keystoreLevel(): String {
        val features = packageManager
        if (features.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)) {
            return "strongbox"
        }
        if (features.hasSystemFeature(PackageManager.FEATURE_HARDWARE_KEYSTORE)) {
            return "tee"
        }
        return "unknown"
    }

    private fun preferHighestRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return
        }
        val current = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return
        val best = current.supportedModes.maxByOrNull { it.refreshRate } ?: return
        val params = window.attributes
        params.preferredDisplayModeId = best.modeId
        window.attributes = params
    }
}

/** Fragment that backgrounds the task when Dart asks the system to pop. */
class KeyvaultFlutterFragment : FlutterFragment() {
    override fun popSystemNavigator(): Boolean {
        requireActivity().moveTaskToBack(true)
        return true
    }
}
