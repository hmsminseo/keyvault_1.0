package app.keyvault.keyvault

import android.content.ClipData
import android.content.ClipDescription
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.os.SystemClock
import android.provider.Settings
import androidx.activity.result.contract.ActivityResultContracts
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
    private var pendingFolderPick: MethodChannel.Result? = null
    private var pendingFolderCreatesChild = true
    private var pendingFolderLocal = false
    private var pendingCloudFilePick: MethodChannel.Result? = null
    private var pendingNotifyPermission: MethodChannel.Result? = null
    private var oauthChannel: MethodChannel? = null
    private var windowChannel: MethodChannel? = null
    private var pendingOauthCallback: String? = null
    private val askNotify =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            val pending = pendingNotifyPermission
            pendingNotifyPermission = null
            pending?.success(granted)
        }
    private val folderStore by lazy { FolderSyncStore(contentResolver, this) }
    private val hardwareKeys by lazy { HardwareKeyBridge(this) }
    private val createCloudFile =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream")) { uri ->
            finishCloudFilePick(uri)
        }
    private val openCloudFile =
        registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            finishCloudFilePick(uri)
        }
    private val pickFolder =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { activityResult ->
            val pending = pendingFolderPick
            val local = pendingFolderLocal
            pendingFolderPick = null
            pendingFolderLocal = false
            if (pending == null) {
                return@registerForActivityResult
            }
            val uri = activityResult.data?.data
            if (uri == null) {
                pending.success(null)
                return@registerForActivityResult
            }
            try {
                folderStore.persist(uri)
                val name = if (local) {
                    folderStore.localFolderName(uri)
                } else {
                    folderStore.displayName(uri)
                }
                if (!local && pendingFolderCreatesChild) {
                    folderStore.ensureSyncDir(uri)
                }
                pending.success(
                    mapOf(
                        "uri" to uri.toString(),
                        "name" to name,
                    ),
                )
            } catch (error: Exception) {
                pending.error("folder", error.message, null)
            }
        }

    private fun launchFolderPicker() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
            )
        }
        pickFolder.launch(intent)
    }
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
        captureOauthCallback(intent)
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

    override fun onPause() {
        // Tell Dart before the Flutter engine pauses, so lock-on-leave still
        // runs when Android stops Dart timers.
        windowChannel?.invokeMethod("paused", null)
        super.onPause()
    }

    override fun onStop() {
        windowChannel?.invokeMethod("paused", null)
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        windowChannel?.invokeMethod("resumed", null)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureOauthCallback(intent)
        pendingOauthCallback?.let { callback ->
            oauthChannel?.invokeMethod("callback", callback)
            pendingOauthCallback = null
        }
    }

    private fun captureOauthCallback(intent: Intent?) {
        val extra = intent?.getStringExtra(OAuthCallbackActivity.EXTRA_CALLBACK)
        val data = intent?.data?.toString()
        val callback = extra ?: data
        if (!callback.isNullOrEmpty() &&
            (callback.contains("oauth2redirect") || callback.contains("oauth/callback"))
        ) {
            pendingOauthCallback = callback
        }
    }

    private fun finishCloudFilePick(uri: Uri?) {
        val pending = pendingCloudFilePick
        pendingCloudFilePick = null
        if (pending == null) {
            return
        }
        if (uri == null) {
            pending.success(null)
            return
        }
        try {
            folderStore.persistDocument(uri)
            pending.success(
                mapOf(
                    "uri" to uri.toString(),
                    "name" to folderStore.documentDisplayName(uri),
                ),
            )
        } catch (error: Exception) {
            pending.error("cloudfile", error.message, null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        windowChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/window",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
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
            PasskeyBridge.CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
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
                "setUnlocked" -> {
                    PasskeyBridge.unlocked = call.argument<Boolean>("unlocked") ?: false
                    @Suppress("UNCHECKED_CAST")
                    val rows = call.argument<List<Map<String, String>>>("passkeys")
                    PasskeyBridge.summaries = rows ?: emptyList()
                    if (!PasskeyBridge.unlocked) {
                        PasskeyBridge.summaries = emptyList()
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/oauth",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "launch" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrEmpty()) {
                            result.error("oauth", "missing", null)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("oauth", error.message, null)
                            }
                        }
                    }
                    "takePending" -> {
                        val pending = pendingOauthCallback
                        pendingOauthCallback = null
                        result.success(pending)
                    }
                    else -> result.notImplemented()
                }
            }
            pendingOauthCallback?.let { callback ->
                channel.invokeMethod("callback", callback)
                pendingOauthCallback = null
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/cloudfile",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "create" -> {
                    pendingCloudFilePick = result
                    createCloudFile.launch("keyvault.kvault")
                }
                "open" -> {
                    pendingCloudFilePick = result
                    openCloudFile.launch(arrayOf("*/*"))
                }
                "read" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("cloudfile", "missing", null)
                    } else {
                        try {
                            result.success(folderStore.readDocument(Uri.parse(uri)))
                        } catch (error: Exception) {
                            result.error("cloudfile", error.message, null)
                        }
                    }
                }
                "write" -> {
                    val uri = call.argument<String>("uri")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (uri.isNullOrEmpty() || bytes == null) {
                        result.error("cloudfile", "missing", null)
                    } else {
                        try {
                            folderStore.writeDocument(Uri.parse(uri), bytes)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("cloudfile", error.message, null)
                        }
                    }
                }
                "persist" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("cloudfile", "missing", null)
                    } else {
                        try {
                            folderStore.persistDocument(Uri.parse(uri))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("cloudfile", error.message, null)
                        }
                    }
                }
                "release" -> {
                    val uri = call.argument<String>("uri")
                    if (!uri.isNullOrEmpty()) {
                        folderStore.release(Uri.parse(uri))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/folder",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> {
                    pendingFolderCreatesChild = true
                    pendingFolderLocal = false
                    pendingFolderPick = result
                    launchFolderPicker()
                }
                "pickLocal" -> {
                    pendingFolderCreatesChild = false
                    pendingFolderLocal = true
                    pendingFolderPick = result
                    launchFolderPicker()
                }
                "pickRestore" -> {
                    pendingFolderCreatesChild = false
                    pendingFolderLocal = false
                    pendingFolderPick = result
                    launchFolderPicker()
                }
                "readLocal" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            result.success(folderStore.readLocalVault(Uri.parse(uri)))
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "writeLocal" -> {
                    val uri = call.argument<String>("uri")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (uri.isNullOrEmpty() || bytes == null) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.writeLocalVault(Uri.parse(uri), bytes)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "persist" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.persist(Uri.parse(uri))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "checkLocal" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.checkLocalAccess(Uri.parse(uri))
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "writeVault" -> {
                    val uri = call.argument<String>("uri")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (uri.isNullOrEmpty() || bytes == null) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.writeVault(Uri.parse(uri), bytes)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "writeManifest" -> {
                    val uri = call.argument<String>("uri")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (uri.isNullOrEmpty() || bytes == null) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.writeManifest(Uri.parse(uri), bytes)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "findRestore" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            result.success(folderStore.findRestoreVault(Uri.parse(uri)))
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "release" -> {
                    val uri = call.argument<String>("uri")
                    if (!uri.isNullOrEmpty()) {
                        folderStore.release(Uri.parse(uri))
                    }
                    result.success(null)
                }
                "syncAttachments" -> {
                    val uri = call.argument<String>("uri")
                    val localDir = call.argument<String>("localDir")
                    val live = call.argument<List<String>>("liveIds") ?: emptyList()
                    if (uri.isNullOrEmpty() || localDir.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.syncAttachments(Uri.parse(uri), localDir, live)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
                }
                "restoreAttachments" -> {
                    val uri = call.argument<String>("uri")
                    val localDir = call.argument<String>("localDir")
                    if (uri.isNullOrEmpty() || localDir.isNullOrEmpty()) {
                        result.error("folder", "missing", null)
                    } else {
                        try {
                            folderStore.restoreAttachments(Uri.parse(uri), localDir)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("folder", error.message, null)
                        }
                    }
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
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/reminders",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT < 33) {
                        result.success(true)
                    } else if (
                        checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(true)
                    } else {
                        pendingNotifyPermission = result
                        askNotify.launch(android.Manifest.permission.POST_NOTIFICATIONS)
                    }
                }
                "schedule" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val notify = call.argument<Boolean>("notify") ?: false
                    val title = call.argument<String>("title") ?: "Keyvault"
                    val body = call.argument<String>("body") ?: ""
                    ExpiryReminderScheduler.save(this, enabled, notify, title, body)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/share",
        ).setMethodCallHandler { call, result ->
            if (call.method == "shareFile") {
                val path = call.argument<String>("path") ?: ""
                val mime = call.argument<String>("mime") ?: "application/octet-stream"
                try {
                    val file = File(path)
                    val uri = androidx.core.content.FileProvider.getUriForFile(
                        this,
                        "$packageName.share",
                        file,
                    )
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = mime
                        putExtra(Intent.EXTRA_STREAM, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(intent, "Keyvault"))
                    result.success(null)
                } catch (error: Exception) {
                    result.error("share", error.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.keyvault/hardware",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(hardwareKeys.status())
                "cancel" -> {
                    hardwareKeys.cancel()
                    result.success(null)
                }
                "transceive" -> {
                    val transport = call.argument<String>("transport") ?: "nfc"
                    val command = call.argument<ByteArray>("command") ?: ByteArray(0)
                    val timeoutMs = (call.argument<Int>("timeoutMs") ?: 30000).toLong()
                    Thread {
                        try {
                            val response = hardwareKeys.transceive(transport, command, timeoutMs)
                            runOnUiThread { result.success(response) }
                        } catch (error: HardwareKeyException) {
                            runOnUiThread { result.error(error.token, error.token, null) }
                        } catch (error: Exception) {
                            runOnUiThread { result.error("hardware_unsupported", error.message, null) }
                        }
                    }.start()
                }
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
