import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/cover_screen.dart';
import 'package:keyvault/src/cloud_file_sync.dart' as cloudfile;
import 'package:keyvault/src/cloud_oauth.dart' as oauth;
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/desktop_oauth.dart';
import 'package:keyvault/src/folder_sync.dart' as folder;
import 'package:keyvault/src/hardware_channel.dart';
import 'package:keyvault/src/passkey_channel.dart';
import 'package:keyvault/src/reminders.dart';
import 'package:keyvault/src/secure_screen.dart';
import 'package:keyvault/src/security_pages.dart';
import 'package:keyvault/src/rust/api/vault.dart' hide PasskeyInfo;
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:keyvault/src/website_icon.dart';

enum VaultPhase { loading, welcome, create, restore, unlock, biometric, ready }

enum FolderSyncStatus {
  off,
  connected,
  syncing,
  error,
  conflict,
  rollback,
  unavailable,
}

enum VaultSection { items, browse, audit, settings }

enum SettingsPage {
  general,
  security,
  autofill,
  sync,
  advanced,
  about,
  sharing,
  importPasswords,
  backupKit,
  desktop,
  browserExtension,
  vaults,
}

enum ImportPane { sources, unlock, preview, done }

enum SharingPane { mine, add, share, import }

enum CopyKind {
  generic,
  password,
  username,
  otp,
  cacheCleared,
  passwordUpdated,
  vaultErased,
  kdfUpgraded,
  recoveryKeyReady,
  hardwareKeyAdded,
  hardwareKeyRemoved,
}

const knownCategories = [
  'login',
  'card',
  'identity',
  'note',
  'password',
  'ssh',
  'api',
  'wifi',
];
const smartFilters = ['weak', 'reused', 'expiring', 'totp', 'attachments'];
const countedAudits = ['weak', 'identical', 'old', 'totp', 'excluded'];
const onlineAudits = ['compromised', 'breached'];

class VaultController {
  VaultController({
    required this.core,
    required this.settings,
    required this.biometrics,
    required this.vaultPath,
    this.trackIdle = true,
    this.now,
  });

  final bool trackIdle;

  /// Test clock. Production uses [DateTime.now].
  final DateTime Function()? now;
  final VaultCore core;
  final SettingsStore settings;
  final BiometricStore biometrics;
  String vaultPath;

  final List<void Function()> _listeners = [];
  final ScrollController listScroll = ScrollController();
  final FocusNode searchFocus = FocusNode();
  VaultPhase phase = VaultPhase.loading;
  VaultSection section = VaultSection.items;
  SettingsPage? settingsPage;

  /// Settings page to restore when leaving sharing. Sharing opens from Advanced.
  SettingsPage? settingsReturn;
  SharingPane sharingPane = SharingPane.mine;
  SharingKeyView? sharingKeyView;
  List<ContactSummary> sharingContacts = [];
  SharePackage? sharePackage;
  SharePreview? sharePreview;
  Uint8List? stagedCard;
  bool omitTotp = true;
  bool seedSharingPreview = false;
  ImportPane importPane = ImportPane.sources;
  ImportPreviewView? importPreview;
  ImportResultView? importResult;
  bool importUpdateDuplicates = true;
  String importDuplicatePolicy = 'replace';
  String importDetectedSource = '';
  bool importFileDeleted = false;
  bool importPreviewSeeded = false;
  String? importExportPath;
  String? importSource;
  String? importFileName;
  Uint8List? importBytes;
  Uint8List? importKeyfileBytes;
  String? importKeyfileName;
  bool importSupportsKeyfile = false;
  String? shareItemId;
  String? shareContactId;
  BigInt? sessionId;
  List<ItemSummary> items = [];
  List<ItemSummary>? searchHits;
  List<ItemSummary> auditRows = [];
  bool inForeground = true;
  int copyNotice = 0;
  CopyKind copyKind = CopyKind.generic;
  int iconEpoch = 0;
  late final WebsiteIconLoader icons = WebsiteIconLoader(
    hostOf: core.iconBareHost,
    fetch:
        ({
          required String url,
          required String cacheDir,
          required bool allowNetwork,
        }) => core.websiteIcon(
          url: url,
          cacheDir: cacheDir,
          allowNetwork: allowNetwork,
        ),
    enabled: () => settings.websiteIcons,
    cacheDir: () => iconCacheDir,
  );

  String get iconCacheDir {
    final parent = File(vaultPath).parent.path;
    return '$parent/icon-cache';
  }

  AuditCounts audit = const AuditCounts(
    weak: 0,
    reused: 0,
    old: 0,
    totp: 0,
    excluded: 0,
    expiring: 0,
  );
  List<ItemSummary> expiringRows = [];
  AttachmentUsage attachmentUsage = AttachmentUsage(
    usedBytes: BigInt.zero,
    limitBytes: BigInt.from(100 * 1024 * 1024),
  );
  Set<String> weakIds = {};
  Set<String> reusedIds = {};
  Map<String, String> reusedWith = {};
  FolderSyncStatus folderStatus = FolderSyncStatus.off;
  bool autoSync = false;
  String? folderName;
  bool folderSyncPreview = false;
  bool restoreFolderPreview = false;
  String cloudProvider = '';
  String cloudStatus = 'not_configured';
  int cloudConflictCount = 0;
  int cloudLastSyncedMs = 0;
  bool cloudBusy = false;
  bool icloudSupported = false;
  bool cloudSetupPreview = false;
  String cloudSetupProvider = 'cloudfile';
  String? cloudLastSyncedLabel;
  String? cloudAccountLabel;
  String? cloudFileName;
  String? cloudFileUri;
  String? cloudLastError;
  String? pendingOauthCallback;
  final oauth.CloudTokenStore cloudTokens = oauth.CloudTokenStore();

  String get cloudDisplayStatus {
    if (cloudBusy) {
      return 'syncing';
    }
    if (cloudProvider.isEmpty) {
      return 'not_configured';
    }
    if ((cloudLastError != null && cloudLastError!.isNotEmpty) ||
        cloudStatus == 'failed' ||
        cloudStatus == 'offline') {
      return 'failed';
    }
    if (cloudStatus == 'conflict' || cloudConflictCount > 0) {
      return 'conflict';
    }
    if (cloudStatus == 'synced') {
      return 'synced';
    }
    return 'connected';
  }

  List<VaultInfo> vaults = [];
  String? smartFilter;
  bool selecting = false;
  final Set<String> selectedIds = {};
  bool emergencyKitOpen = false;
  bool emergencyKitVerified = false;
  Uint8List? emergencyPdfBytes;
  String? pendingUnlockVaultId;
  bool addSheetOpen = false;
  bool pendingBiometricAfterRestore = false;
  String query = '';
  bool favoritesFirst = false;
  bool sortRecent = false;
  String? categoryFilter;
  String? chipCategory;
  String? tagFilter;
  bool favoritesOnlyFilter = false;
  String? auditKind;
  bool showingGenerator = false;
  bool showingTrash = false;
  bool showingDuplicates = false;
  bool showingConflicts = false;
  List<TrashItem> trashItems = [];
  List<DuplicateGroupView> duplicateGroups = [];
  List<ConflictView> syncConflicts = [];
  String? errorToken;
  bool busy = false;
  String? openItemId;
  String? openItemHeroTag;
  String? openPasskeyId;
  List<PasskeyInfo> passkeys = [];
  bool adding = false;
  bool editing = false;
  String? draftCategory;
  String? generatedDraft;
  bool showGeneratorOptions = false;
  bool revealPassword = false;
  bool autoLock = true;
  bool suppressLock = false;
  bool biometricNeedsPassword = false;
  String? prefillPassword;
  final Stopwatch _mono = Stopwatch()..start();
  Duration _activeMono = Duration.zero;
  Duration? _leftMono;
  bool _leftApp = false;
  Timer? _idle;
  Timer? _totpCopyTimer;
  Timer? _clipboardClearTimer;
  int _copyGeneration = 0;
  int _lockSerial = 0;
  int? _promptedSerial;
  bool _promptInFlight = false;
  bool _confirming = false;

  /// Pause events the biometric dialog still delivers after it closes.
  Duration? _suppressLeaveUntilMono;
  bool _leaveDuringGrace = false;
  Timer? _graceTimer;

  /// Nested system pickers and save dialogs. While this is above zero,
  /// leaving the app must not lock the vault.
  int _externalPickerDepth = 0;

  static const _promptLeaveGrace = Duration(seconds: 1);

  void addListener(void Function() listener) => _listeners.add(listener);

  void removeListener(void Function() listener) => _listeners.remove(listener);

  void _notify() {
    for (final listener in List<void Function()>.from(_listeners)) {
      listener();
    }
  }

  bool get shouldAutoPromptBiometric {
    if (!settings.biometricEnabled || phase != VaultPhase.unlock) {
      return false;
    }
    if (_promptedSerial == _lockSerial || _promptInFlight) {
      return false;
    }
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  /// Monotonic elapsed time. Tests that inject [now] advance this clock too,
  /// so a paused Dart timer cannot hide time spent in the background.
  Duration _monoNow() {
    final injected = now;
    if (injected != null) {
      return Duration(microseconds: injected().microsecondsSinceEpoch);
    }
    return _mono.elapsed;
  }

  /// True while a biometric dialog is up, and for a short time after it
  /// closes, so its own pause is not treated as leaving the app.
  bool get suppressesLeave {
    if (_promptInFlight || suppressLock || _externalPickerDepth > 0) {
      return true;
    }
    final until = _suppressLeaveUntilMono;
    return until != null && _monoNow() < until;
  }

  /// Runs [action] while a system file, folder, or save picker is open.
  ///
  /// The picker backgrounds Keyvault. Lock-when-leaving must wait until the
  /// picker returns, including when it throws.
  Future<T> runWithAutoLockSuppressed<T>(Future<T> Function() action) async {
    beginExternalPicker();
    try {
      return await action();
    } finally {
      endExternalPicker();
    }
  }

  void beginExternalPicker() {
    _externalPickerDepth += 1;
  }

  void endExternalPicker() {
    if (_externalPickerDepth > 0) {
      _externalPickerDepth -= 1;
    }
    if (_externalPickerDepth > 0) {
      return;
    }
    _armLeaveGrace();
    if (_leaveDuringGrace && !inForeground) {
      noteLeaveDuringGrace();
    }
  }

  void _releaseBiometricDialog() {
    _promptInFlight = false;
    suppressLock = false;
    _armLeaveGrace();
  }

  void _armLeaveGrace() {
    _suppressLeaveUntilMono = _monoNow() + _promptLeaveGrace;
  }

  bool get _graceOpen {
    final until = _suppressLeaveUntilMono;
    return until != null && _monoNow() < until;
  }

  /// Starts the short pause that follows a biometric prompt. Tests use this
  /// to check that a background event during the pause is not forgotten.
  void beginBiometricGrace() => _releaseBiometricDialog();

  /// A background event arrived while the biometric pause was still in force.
  /// Lock when that pause ends if the app is still in the background.
  void noteLeaveDuringGrace() {
    inForeground = false;
    _leaveDuringGrace = true;
    _graceTimer?.cancel();
    if (_externalPickerDepth > 0 || _promptInFlight || suppressLock) {
      return;
    }
    final until = _suppressLeaveUntilMono;
    final wait = until == null ? Duration.zero : until - _monoNow();
    _graceTimer = Timer(wait.isNegative ? Duration.zero : wait, () {
      _graceTimer = null;
      finishPendingLeave();
    });
  }

  /// Locks if a background event was saved and the biometric pause is over.
  bool finishPendingLeave() {
    if (!_leaveDuringGrace || inForeground || suppressesLeave) {
      return false;
    }
    if (_graceOpen) {
      return false;
    }
    _leaveDuringGrace = false;
    if (autoLock && settings.lockOnLeave && phase == VaultPhase.ready) {
      lock();
      return true;
    }
    return false;
  }

  void cancelPendingLeave() {
    _leaveDuringGrace = false;
    _graceTimer?.cancel();
    _graceTimer = null;
    _leftApp = false;
    _leftMono = null;
    inForeground = true;
  }

  /// Native or Flutter pause. Locks immediately when lock-on-leave is on.
  ///
  /// Android can pause the Dart isolate before Flutter delivers
  /// [AppLifecycleState.paused]. Resume still re-checks with the monotonic
  /// clock if that immediate lock did not run.
  void handleAppBackgrounded() {
    noteBackgrounded();
    if (suppressesLeave) {
      noteLeaveDuringGrace();
      return;
    }
    setForeground(false);
    final lockOnLeave = settings.lockOnLeave || settings.autoLockSeconds <= 0;
    if (autoLock &&
        lockOnLeave &&
        phase == VaultPhase.ready &&
        !suppressesLeave) {
      lock();
    }
  }

  /// Records that the app went to hidden or paused.
  void noteBackgrounded() {
    _leftApp = true;
    _leftMono ??= _monoNow();
    inForeground = false;
  }

  /// Applies a leave that happened while the app was backgrounded.
  ///
  /// Android pauses Dart timers, so a biometric or picker grace cannot be
  /// trusted to lock later. Resume re-checks the leave with the monotonic
  /// clock. Returning during the short grace stays unlocked. Returning after
  /// that grace, or after the idle timeout, locks.
  void settleLeaveOnResume() {
    final left = _leftApp;
    final leftAt = _leftMono;
    final away = leftAt == null ? Duration.zero : _monoNow() - leftAt;
    _graceTimer?.cancel();
    _graceTimer = null;

    final exemptNow =
        _externalPickerDepth > 0 || _promptInFlight || suppressLock;
    if (exemptNow) {
      inForeground = true;
      return;
    }
    if (!left || phase != VaultPhase.ready || !autoLock) {
      _leaveDuringGrace = false;
      _leftApp = false;
      _leftMono = null;
      inForeground = true;
      return;
    }

    if (_graceOpen) {
      _leaveDuringGrace = false;
      _leftApp = false;
      _leftMono = null;
      inForeground = true;
      return;
    }

    final immediate = settings.autoLockSeconds <= 0;
    final timeout = Duration(seconds: immediate ? 0 : settings.autoLockSeconds);
    final idleExpired =
        _monoNow() - _activeMono >= (immediate ? Duration.zero : timeout);
    final shouldLock =
        settings.lockOnLeave || immediate || away >= timeout || idleExpired;
    _leaveDuringGrace = false;
    _leftApp = false;
    _leftMono = null;
    inForeground = true;
    if (shouldLock) {
      lock();
    }
  }

  /// Marks this lock event as already prompted. A second call in the same
  /// lock does nothing, so a cancel cannot start another prompt.
  bool claimAutoBiometricPrompt() {
    if (!shouldAutoPromptBiometric) {
      return false;
    }
    _promptedSerial = _lockSerial;
    return true;
  }

  void onAppResumed() {
    if (phase == VaultPhase.unlock) {
      _notify();
    }
  }

  Future<void> start({String? screenshot}) async {
    _activeMono = _monoNow();
    if (trackIdle) {
      _idle = Timer.periodic(const Duration(seconds: 1), (_) => _checkIdle());
    }
    if (screenshot != null) {
      autoLock = false;
      await _prepareScreenshot(screenshot);
      return;
    }
    try {
      vaults = core.migrateVaults(
        vaultPath,
        localeKo: settings.languageCode == 'ko',
      );
    } catch (_) {
      vaults = [];
    }
    phase = File(vaultPath).existsSync()
        ? VaultPhase.unlock
        : VaultPhase.welcome;
    if (settings.folderName != null && settings.folderName!.isNotEmpty) {
      folderName = settings.folderName;
      folderStatus = FolderSyncStatus.connected;
      autoSync = settings.autoSync;
    }
    oauth.listenOauthCallbacks((callback) {
      finishCloudOauthFromCallback(callback);
    });
    _notify();
    unawaited(() async {
      final pending = await oauth.takePendingOauthCallback();
      if (pending != null && pending.isNotEmpty) {
        await finishCloudOauthFromCallback(pending);
      }
    }());
  }

  Future<void> connectLocalFolder() async {
    if (folderSyncPreview) {
      cloudProvider = 'folder';
      cloudStatus = 'connected';
      folderName = 'Documents';
      settings.folderName = folderName;
      autoSync = true;
      _notify();
      return;
    }
    try {
      final picked = await runWithAutoLockSuppressed(folder.pickLocalFolder);
      if (picked == null) {
        return;
      }
      final display = folder.readableFolderPath(picked.uri, picked.name);
      settings.folderUri = picked.uri;
      settings.folderName = display;
      settings.autoSync = true;
      folderName = display;
      cloudAccountLabel = display;
      autoSync = true;
      await settings.save();
      await saveCloudConfig({
        'provider': 'folder',
        'folder_path': picked.uri,
        'account_label': display,
        'auto_sync': true,
      });
      await syncCloudNow();
    } catch (error) {
      cloudProvider = 'folder';
      cloudStatus = 'failed';
      cloudLastError = errorTokenOf(error);
      errorToken = cloudLastError;
      _notify();
    }
  }

  Future<void> chooseSyncFolder() async {
    if (folderSyncPreview) {
      folderStatus = FolderSyncStatus.connected;
      folderName = 'Documents / Keyvault';
      autoSync = true;
      settings.folderName = folderName;
      settings.autoSync = true;
      _notify();
      return;
    }
    try {
      final picked = await runWithAutoLockSuppressed(folder.pickSyncFolder);
      if (picked == null) {
        return;
      }
      final display = folder.displaySyncFolder(picked.name);
      folderStatus = FolderSyncStatus.connected;
      folderName = display;
      autoSync = true;
      settings.folderName = display;
      settings.folderUri = picked.uri;
      settings.autoSync = true;
      await settings.save();
      errorToken = null;
      await syncConnectedFolder();
    } catch (error) {
      errorToken = errorTokenOf(error);
      folderStatus = FolderSyncStatus.error;
    }
    _notify();
  }

  /// Writes vault.keyvault, five rolling backups, sync.manifest, and
  /// Keyvault/attachments/*.kvatt. Local vault saves stay even if this fails.
  Future<void> syncConnectedFolder() async {
    final uri = settings.folderUri;
    if (uri == null || uri.isEmpty) {
      return;
    }
    if (folderSyncPreview) {
      folderStatus = FolderSyncStatus.connected;
      _notify();
      return;
    }
    folderStatus = FolderSyncStatus.syncing;
    _notify();
    try {
      final vault = File(vaultPath);
      if (!vault.existsSync()) {
        throw Exception('not_found');
      }
      final bytes = await vault.readAsBytes();
      final id = sessionId;
      Uint8List manifest;
      List<String> liveIds;
      if (id != null) {
        manifest = core.buildSyncManifest(id, _nowMs);
        liveIds = core.liveAttachmentIds(id);
      } else {
        manifest = Uint8List(0);
        liveIds = const [];
      }
      if (Platform.isAndroid) {
        await folder.writeFolderVault(uri, bytes);
        if (manifest.isNotEmpty) {
          await folder.writeFolderManifest(uri, manifest);
        }
        await folder.syncFolderAttachments(
          uri: uri,
          localDir: '${vault.parent.path}${Platform.pathSeparator}attachments',
          liveIds: liveIds,
        );
      } else {
        final syncDir = ensureSyncFolder(picked: uri);
        writeFolderVault(syncDir: syncDir, bytes: bytes);
        if (manifest.isNotEmpty) {
          writeFolderManifest(syncDir: syncDir, bytes: manifest);
        }
        if (id != null) {
          final remote = ensureFolderAttachments(syncDir: syncDir);
          syncAttachmentFolder(
            localVault: vaultPath,
            remoteAttachmentsDir: remote,
            liveIds: liveIds,
          );
        }
      }
      folderStatus = FolderSyncStatus.connected;
      errorToken = null;
    } catch (error) {
      folderStatus = FolderSyncStatus.error;
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> _syncAfterWrite() async {
    if (!autoSync) {
      return;
    }
    if (cloudProvider.isNotEmpty) {
      await syncCloudNow();
      return;
    }
    final uri = settings.folderUri;
    if (uri == null || uri.isEmpty) {
      return;
    }
    await syncConnectedFolder();
  }

  Future<void> refreshCloudStatus() async {
    if (folderSyncPreview) {
      return;
    }
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      icloudSupported = kIsWeb ? false : core.icloudSyncSupported();
      final raw = jsonDecode(core.cloudStatusJson(id)) as Map<String, dynamic>;
      cloudProvider = '${raw['provider'] ?? ''}';
      if (cloudLastError == null || cloudLastError!.isEmpty) {
        cloudStatus = '${raw['status'] ?? 'not_configured'}';
      }
      cloudConflictCount = (raw['conflict_count'] as num?)?.toInt() ?? 0;
      cloudLastSyncedMs = (raw['last_synced_ms'] as num?)?.toInt() ?? 0;
      autoSync = raw['auto_sync'] == true || autoSync;
      cloudLastSyncedLabel = cloudLastSyncedMs <= 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(cloudLastSyncedMs)
                .toLocal()
                .toString();
      final account = '${raw['account_label'] ?? ''}';
      cloudAccountLabel = account.isEmpty ? cloudAccountLabel : account;
      if (cloudProvider == 'cloudfile') {
        final path = '${raw['folder_path'] ?? ''}';
        if (path.isNotEmpty) {
          cloudFileUri = path;
        }
        final label = '${raw['account_label'] ?? ''}';
        cloudFileName = label.isNotEmpty
            ? label
            : (path.contains('/') ? path.split('/').last : path);
      }
      if (cloudProvider == 'folder') {
        final path = '${raw['folder_path'] ?? ''}';
        if (path.isNotEmpty) {
          settings.folderUri = path;
        }
        final label = '${raw['account_label'] ?? ''}';
        final source = path.isNotEmpty ? path : (settings.folderUri ?? '');
        if (source.isNotEmpty) {
          folderName = folder.readableFolderPath(source, label);
          settings.folderName = folderName;
          cloudAccountLabel = folderName;
        }
      }
      await _restoreCloudSession();
    } catch (_) {
      icloudSupported = false;
    }
  }

  Future<void> _restoreCloudSession() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    if (cloudProvider == 'gdrive' || cloudProvider == 'dropbox') {
      try {
        final stored = await cloudTokens.readRefreshToken(cloudProvider);
        if (stored != null && stored.isNotEmpty) {
          core.cloudSaveConfigJson(id, jsonEncode({'refresh_token': stored}));
        }
      } catch (_) {}
    }
    final uri = cloudProvider == 'cloudfile'
        ? cloudFileUri
        : cloudProvider == 'folder'
        ? settings.folderUri
        : null;
    if (uri != null && uri.startsWith('content:')) {
      try {
        if (cloudProvider == 'cloudfile') {
          await cloudfile.persistCloudVaultFile(uri);
        } else {
          await folder.persistSyncUri(uri);
        }
      } catch (_) {}
    }
  }

  Future<void> saveCloudConfig(Map<String, Object?> values) async {
    if (folderSyncPreview) {
      cloudProvider = '${values['provider'] ?? ''}';
      cloudStatus = 'connected';
      _notify();
      return;
    }
    final id = sessionId;
    if (id == null) {
      return;
    }
    core.cloudSaveConfigJson(id, jsonEncode(values));
    await refreshCloudStatus();
    _notify();
  }

  Future<void> setCloudAutoSync(bool value) async {
    autoSync = value;
    settings.autoSync = value;
    await settings.save();
    await saveCloudConfig({'auto_sync': value});
  }

  Future<void> createCloudFileSync() async {
    if (folderSyncPreview) {
      cloudProvider = 'cloudfile';
      cloudStatus = 'connected';
      cloudFileName = 'keyvault.kvault';
      autoSync = true;
      _notify();
      return;
    }
    final picked = await runWithAutoLockSuppressed(
      cloudfile.createCloudVaultFile,
    );
    if (picked == null) {
      return;
    }
    cloudFileUri = picked.uri;
    cloudFileName = picked.name;
    await saveCloudConfig({
      'provider': 'cloudfile',
      'folder_path': picked.uri,
      'account_label': picked.name,
      'auto_sync': true,
    });
    autoSync = true;
    await syncCloudNow();
  }

  Future<void> openCloudFileSync() async {
    if (folderSyncPreview) {
      cloudProvider = 'cloudfile';
      cloudStatus = 'connected';
      cloudFileName = 'keyvault.kvault';
      _notify();
      return;
    }
    final picked = await runWithAutoLockSuppressed(
      cloudfile.openCloudVaultFile,
    );
    if (picked == null) {
      return;
    }
    cloudFileUri = picked.uri;
    cloudFileName = picked.name;
    await saveCloudConfig({
      'provider': 'cloudfile',
      'folder_path': picked.uri,
      'account_label': picked.name,
      'auto_sync': true,
    });
    await syncCloudNow();
  }

  Future<void> startOneTapCloudSignIn(String provider) async {
    if (folderSyncPreview) {
      cloudProvider = provider;
      cloudStatus = 'connected';
      cloudAccountLabel = 'preview@example.com';
      _notify();
      return;
    }
    if (!oauth.cloudSignInEnabled(provider)) {
      return;
    }
    final clientId = oauth.cloudClientIdFor(provider);
    if (isDesktopOs) {
      await _startDesktopLoopbackOauth(provider, clientId);
      return;
    }
    final redirectUri = oauth.cloudRedirectUriFor(provider);
    final url = await startCloudOauth(
      provider,
      clientId: clientId,
      redirectUri: redirectUri,
    );
    if (url == null || url.isEmpty) {
      return;
    }
    oauth.listenOauthCallbacks((callback) {
      finishCloudOauthFromCallback(callback);
    });
    await launchOauth(url);
  }

  Future<void> _startDesktopLoopbackOauth(
    String provider,
    String clientId,
  ) async {
    LoopbackOauthSession? loopback;
    try {
      loopback = await bindLoopbackOauth();
      final url = await startCloudOauth(
        provider,
        clientId: clientId,
        redirectUri: loopback.redirectUri,
      );
      if (url == null || url.isEmpty) {
        await loopback.close();
        return;
      }
      await launchDesktopBrowser(url);
      final code = await waitForLoopbackCode(loopback);
      loopback = null;
      if (code == null || code.isEmpty) {
        return;
      }
      await finishCloudOauth(code);
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      await loopback?.close();
    }
  }

  Future<void> launchOauth(String url) => oauth.launchCloudOauth(url);

  Future<void> finishCloudOauthFromCallback(String callback) async {
    if (sessionId == null) {
      pendingOauthCallback = callback;
      return;
    }
    final code = oauth.oauthCodeFromCallback(callback);
    if (code == null || code.isEmpty) {
      return;
    }
    await finishCloudOauth(code);
  }

  Future<String?> startCloudOauth(
    String provider, {
    required String clientId,
    required String redirectUri,
  }) async {
    await saveCloudConfig({
      'provider': provider,
      'client_id': clientId,
      'redirect_uri': redirectUri,
    });
    final id = sessionId;
    if (id == null) {
      return null;
    }
    try {
      return core.cloudOauthStart(id, provider);
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      return null;
    }
  }

  Future<void> finishCloudOauth(String code) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      await core.cloudOauthFinish(id, code);
      try {
        final refresh = core.cloudRefreshToken(id);
        if (cloudProvider.isNotEmpty) {
          await cloudTokens.saveRefreshToken(cloudProvider, refresh);
        }
      } catch (_) {}
      cloudLastError = null;
      await refreshCloudStatus();
    } catch (error) {
      cloudStatus = 'failed';
      cloudLastError = errorTokenOf(error);
      errorToken = cloudLastError;
    }
    _notify();
  }

  Future<bool> testCloudConnection() async {
    if (folderSyncPreview) {
      return true;
    }
    final id = sessionId;
    if (id == null) {
      return false;
    }
    try {
      await core.cloudTestConnection(id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncCloudNow() async {
    if (folderSyncPreview) {
      cloudStatus = 'synced';
      _notify();
      return;
    }
    final id = sessionId;
    if (id == null) {
      return;
    }
    if (cloudProvider.isEmpty) {
      await syncConnectedFolder();
      return;
    }
    cloudBusy = true;
    cloudStatus = 'syncing';
    cloudLastError = null;
    _notify();
    try {
      if (cloudProvider == 'cloudfile') {
        await _mergeCloudFileRemote();
      } else if (cloudProvider == 'folder') {
        await _mergeFolderRemote();
      } else {
        final raw = await core.cloudSyncNow(id, _nowMs);
        final parsed = jsonDecode(raw) as Map<String, dynamic>;
        cloudConflictCount = (parsed['conflict_count'] as num?)?.toInt() ?? 0;
        cloudStatus = '${parsed['status'] ?? 'synced'}';
      }
      await _reload();
      await refreshCloudStatus();
      errorToken = null;
      cloudLastError = null;
      if (cloudStatus != 'conflict' && cloudConflictCount == 0) {
        cloudStatus = 'synced';
      }
    } catch (error) {
      cloudStatus = 'failed';
      cloudLastError = errorTokenOf(error);
      errorToken = cloudLastError;
    }
    cloudBusy = false;
    _notify();
  }

  Future<void> _mergeCloudFileRemote() async {
    final id = sessionId;
    final uri = cloudFileUri;
    if (id == null || uri == null || uri.isEmpty) {
      throw Exception('not_found');
    }
    final remote = await cloudfile.readCloudVaultFile(uri);
    final merged = core.cloudMergeRemoteBytes(id, remote, _nowMs);
    await cloudfile.writeCloudVaultFile(uri, merged);
  }

  Future<void> _mergeFolderRemote() async {
    final id = sessionId;
    final uri = settings.folderUri;
    if (id == null || uri == null || uri.isEmpty) {
      throw Exception('not_found');
    }
    await folder.checkLocalFolderAccess(uri);
    if (folder.folderSyncIsAndroid || folder.isAndroidTreeUri(uri)) {
      final remote = await folder.readLocalFolderVault(uri);
      final merged = core.cloudMergeRemoteBytes(id, remote, _nowMs);
      await folder.writeLocalFolderVault(uri, merged);
      return;
    }
    final raw = await core.cloudSyncNow(id, _nowMs);
    final parsed = jsonDecode(raw) as Map<String, dynamic>;
    cloudConflictCount = (parsed['conflict_count'] as num?)?.toInt() ?? 0;
    cloudStatus = '${parsed['status'] ?? 'synced'}';
  }

  Future<void> disconnectCloud() async {
    final id = sessionId;
    if (id != null && !folderSyncPreview) {
      core.cloudDisconnect(id);
    }
    final previous = cloudProvider;
    cloudProvider = '';
    cloudStatus = 'not_configured';
    cloudConflictCount = 0;
    cloudLastError = null;
    cloudAccountLabel = null;
    if (cloudFileUri != null) {
      await cloudfile.releaseCloudVaultFile(cloudFileUri!);
    }
    cloudFileUri = null;
    cloudFileName = null;
    if (previous.isNotEmpty) {
      try {
        await cloudTokens.clear(previous);
      } catch (_) {}
    }
    await stopFolderSync();
  }

  Future<void> stopFolderSync() async {
    final uri = settings.folderUri;
    if (uri != null && uri.isNotEmpty) {
      try {
        await folder.releaseSyncFolder(uri);
      } catch (_) {}
    }
    folderStatus = FolderSyncStatus.off;
    folderName = null;
    autoSync = false;
    settings.folderName = null;
    settings.folderUri = null;
    settings.autoSync = false;
    await settings.save();
    _notify();
  }

  Future<void> restoreFromPickedFolder() async {
    try {
      final picked = await runWithAutoLockSuppressed(
        () => folder.pickSyncFolder(restore: true),
      );
      if (picked == null) {
        return;
      }
      final bytes = await folder.findFolderRestore(picked.uri);
      if (bytes == null || bytes.isEmpty) {
        errorToken = 'not_found';
        _notify();
        return;
      }
      final vault = File(vaultPath);
      await folder.restoreFolderAttachments(
        uri: picked.uri,
        localDir: '${vault.parent.path}${Platform.pathSeparator}attachments',
      );
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-folder-restore.keyvault',
      );
      await temp.writeAsBytes(bytes);
      stageRestoreFile(temp.path);
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void showWelcome() {
    errorToken = null;
    pendingRestorePath = null;
    phase = VaultPhase.welcome;
    _notify();
  }

  void beginCreate() {
    errorToken = null;
    phase = VaultPhase.create;
    _notify();
  }

  void beginRestore() {
    errorToken = null;
    pendingRestorePath = null;
    phase = VaultPhase.restore;
    _notify();
  }

  /// Backup chosen on the restore screen. Null until a file is picked.
  String? pendingRestorePath;
  bool pendingRestoreKvbackup = false;

  void stageRestoreFile(String path) {
    pendingRestorePath = path;
    pendingRestoreKvbackup = path.toLowerCase().endsWith('.kvbackup');
    if (!pendingRestoreKvbackup) {
      try {
        final bytes = File(path).readAsBytesSync();
        pendingRestoreKvbackup = core.looksLikeKvbackup(bytes);
      } catch (_) {}
    }
    errorToken = null;
    _notify();
  }

  Future<void> restoreFromBackup(String password) async {
    await restoreFromBackupSecrets(password, password);
  }

  Future<void> restoreFromBackupSecrets(
    String backupPassword,
    String masterPassword,
  ) async {
    final src = pendingRestorePath;
    if (src == null || src.isEmpty) {
      return;
    }
    await _run(() async {
      if (pendingRestoreKvbackup) {
        core.restoreKvbackup(src, vaultPath, backupPassword, masterPassword);
      } else {
        core.restoreBackup(src, vaultPath, masterPassword);
      }
      pendingRestorePath = null;
      pendingRestoreKvbackup = false;
      pendingBiometricAfterRestore = !settings.biometricAsked;
      phase = VaultPhase.unlock;
    });
  }

  void dispose() {
    _idle?.cancel();
    searchFocus.dispose();
    _totpCopyTimer?.cancel();
    _clipboardClearTimer?.cancel();
    _graceTimer?.cancel();
    final id = sessionId;
    sessionId = null;
    if (id != null) {
      core.lock(id);
    }
    listScroll.dispose();
  }

  void bumpActivity() {
    _activeMono = _monoNow();
  }

  void _checkIdle() {
    if (isDesktopOs && sessionId != null && phase == VaultPhase.ready) {
      try {
        core.listItems(sessionId!, query: '');
      } catch (_) {
        lock();
        return;
      }
    }
    if (!autoLock || sessionId == null || phase != VaultPhase.ready) {
      return;
    }
    // Zero means "the next idle check", which is one timer tick, not
    // "every comparison is true".
    final seconds = settings.autoLockSeconds <= 0
        ? 1
        : settings.autoLockSeconds;
    if (_monoNow() - _activeMono >= Duration(seconds: seconds)) {
      lock();
    }
  }

  void showError(String token) {
    errorToken = token;
    _notify();
  }

  void showNotice(CopyKind kind) {
    copyKind = kind;
    copyNotice++;
    _notify();
  }

  Future<void> createVault(String password, String confirm) async {
    if (password != confirm) {
      errorToken = 'mismatch';
      _notify();
      return;
    }
    await _run(() async {
      final info = await core.createVault(vaultPath, password);
      sessionId = info.sessionId;
      _activeMono = _monoNow();
      await _applyTravelMode();
      await _reload();
      phase = await _nextAfterSetup();
    });
    if ((phase == VaultPhase.ready || phase == VaultPhase.biometric) &&
        errorToken == null) {
      _unlockFeedback(sound: false);
    }
  }

  Future<VaultPhase> _nextAfterSetup() async {
    if (settings.biometricAsked) {
      return VaultPhase.ready;
    }
    try {
      if (await biometrics.isAvailable) {
        return VaultPhase.biometric;
      }
    } catch (_) {}
    settings.biometricAsked = true;
    await settings.save();
    return VaultPhase.ready;
  }

  Future<void> finishBiometricStep({
    required bool enable,
    String title = 'Keyvault',
    String reason = 'Confirm it is you to unlock Keyvault.',
    String cancel = 'Cancel',
  }) async {
    settings.biometricAsked = true;
    await settings.save();
    if (enable) {
      await setBiometric(
        enabled: true,
        title: title,
        reason: reason,
        cancel: cancel,
      );
    }
    pendingBiometricAfterRestore = false;
    phase = VaultPhase.ready;
    listEntranceEpoch++;
    _notify();
  }

  void refreshVaultSecurity() {
    final id = sessionId;
    if (id == null) {
      try {
        vaultSecurity = core.inspectVaultSecurity(vaultPath);
      } catch (_) {
        vaultSecurity = previewSecurity();
      }
      return;
    }
    try {
      vaultSecurity = core.vaultSecurity(id);
    } catch (_) {
      vaultSecurity = previewSecurity(
        recovery: vaultSecurity?.hasRecoveryKey ?? false,
      );
    }
  }

  void beginRecoveryUnlock() {
    recoveryPane = true;
    recoveryUnlocked = false;
    errorToken = null;
    enforceSecureScreen();
    _notify();
  }

  void cancelRecoveryUnlock() {
    recoveryPane = false;
    recoveryUnlocked = false;
    errorToken = null;
    restoreSecureScreen();
    _notify();
  }

  Future<void> unlockWithRecovery(String recoveryKey) async {
    await _run(() async {
      final info = await core.unlockVaultWithRecovery(vaultPath, recoveryKey);
      sessionId = info.sessionId;
      biometricNeedsPassword = false;
      errorToken = null;
      recoveryUnlocked = true;
      _activeMono = _monoNow();
      await _applyTravelMode();
      await _reload();
      refreshVaultSecurity();
    });
  }

  Future<void> finishRecoveryUnlock({
    String? newPassword,
    String? confirm,
  }) async {
    if (newPassword != null && newPassword.isNotEmpty) {
      if (newPassword != confirm) {
        errorToken = 'mismatch';
        _notify();
        return;
      }
      final id = sessionId;
      if (id == null) {
        return;
      }
      await _run(() async {
        await core.resetMasterPassword(id, newPassword);
      });
      if (errorToken != null) {
        return;
      }
    }
    recoveryPane = false;
    recoveryUnlocked = false;
    phase = VaultPhase.ready;
    listEntranceEpoch++;
    restoreSecureScreen();
    _unlockFeedback(sound: true);
    _notify();
  }

  void openRecoveryKey() {
    recoveryScreen = true;
    recoveryReveal = null;
    enforceSecureScreen();
    refreshVaultSecurity();
    _notify();
  }

  Future<bool> generateRecoveryKey(String password) async {
    if (password.isEmpty) {
      errorToken = 'password_required';
      _notify();
      return false;
    }
    final id = sessionId;
    if (id == null) {
      return false;
    }
    await _run(() async {
      recoveryReveal = await core.generateRecoveryKey(id, password);
      refreshVaultSecurity();
    });
    if (errorToken == null) {
      showNotice(CopyKind.recoveryKeyReady);
      return true;
    }
    return false;
  }

  void closeRecoveryKey() {
    recoveryReveal = null;
    recoveryScreen = false;
    restoreSecureScreen();
    _notify();
  }

  Future<int> benchmarkKdf(String preset) async {
    try {
      return await core.benchmarkKdf(preset);
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      return 0;
    }
  }

  Future<void> upgradeKdf({
    required String password,
    required String preset,
  }) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      await core.upgradeVaultKdf(id, password, preset);
      refreshVaultSecurity();
    });
    if (errorToken == null) {
      showNotice(CopyKind.kdfUpgraded);
    }
  }

  bool hardwarePane = false;
  String? pendingHardwarePassword;

  Future<void> unlock(String password) async {
    await _run(() async {
      try {
        final info = await core.unlockVault(vaultPath, password);
        await _finishUnlock(info);
      } catch (error) {
        if (errorTokenOf(error) == 'hardware_required' ||
            error.toString().contains('hardware_required')) {
          pendingHardwarePassword = password;
          hardwarePane = true;
          errorToken = null;
          return;
        }
        rethrow;
      }
    });
    if (phase == VaultPhase.ready && errorToken == null && !hardwarePane) {
      recoveryPane = false;
      recoveryUnlocked = false;
      restoreSecureScreen();
      _unlockFeedback(sound: true);
      if (autoSync) {
        await syncCloudNow();
      }
    }
  }

  Future<void> _finishUnlock(SessionInfo info) async {
    sessionId = info.sessionId;
    biometricNeedsPassword = false;
    errorToken = null;
    _activeMono = _monoNow();
    writeDesktopPrefsSync(
      autoCopyTotp: settings.autoCopyTotp,
      pairingEnabled: settings.browserPairing,
    );
    await _applyTravelMode();
    await _reload();
    await refreshCloudStatus();
    final pendingOauth = pendingOauthCallback;
    pendingOauthCallback = null;
    if (pendingOauth != null && pendingOauth.isNotEmpty) {
      await finishCloudOauthFromCallback(pendingOauth);
    }
    if (pendingBiometricAfterRestore && !settings.biometricAsked) {
      phase = await _nextAfterSetup();
      pendingBiometricAfterRestore = false;
    } else {
      phase = VaultPhase.ready;
    }
    listEntranceEpoch++;
  }

  Future<void> unlockWithHardware({
    required String transport,
    String pin = '',
  }) async {
    final password = pendingHardwarePassword;
    if (password == null) {
      return;
    }
    final keys = vaultSecurity?.hardwareKeys ?? const <HardwareKeyInfo>[];
    await _run(() async {
      Object? lastError;
      for (final key in keys) {
        try {
          final assertion = await runHardwareCtap(
            core: core,
            kind: 'assert',
            transport: transport,
            credentialId: key.credentialId,
            salt: key.salt,
            pin: pin,
          );
          final info = await core.unlockVaultWithHardware(
            vaultPath,
            password,
            assertion.credentialId,
            assertion.hmacSecret,
          );
          hardwarePane = false;
          pendingHardwarePassword = null;
          await _finishUnlock(info);
          return;
        } catch (error) {
          lastError = error;
        }
      }
      throw lastError ?? Exception('hardware_unsupported');
    });
    if (phase == VaultPhase.ready && errorToken == null) {
      _unlockFeedback(sound: true);
      if (autoSync) {
        await syncCloudNow();
      }
    }
  }

  void cancelHardwareUnlock() {
    hardwarePane = false;
    pendingHardwarePassword = null;
    cancelHardwareWait();
    _notify();
  }

  Future<void> enrollHardwareKey({
    required String password,
    required String nickname,
    required String transport,
    String pin = '',
  }) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      final assertion = await runHardwareCtap(
        core: core,
        kind: 'enroll',
        transport: transport,
        pin: pin,
      );
      await core.enrollHardwareKey(
        id,
        password,
        nickname,
        transport,
        assertion.credentialId,
        assertion.salt,
        assertion.hmacSecret,
      );
      refreshVaultSecurity();
    });
    if (errorToken == null) {
      showNotice(CopyKind.hardwareKeyAdded);
    }
  }

  Future<bool> removeHardwareKey({
    required String password,
    required String slotId,
  }) async {
    final id = sessionId;
    if (id == null) {
      return false;
    }
    await _run(() async {
      await core.removeHardwareKey(id, password, slotId);
      refreshVaultSecurity();
    });
    if (errorToken == null) {
      showNotice(CopyKind.hardwareKeyRemoved);
      return true;
    }
    return false;
  }

  void _unlockFeedback({required bool sound}) {
    HapticFeedback.lightImpact();
    if (sound && settings.unlockSound) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> unlockWithBiometrics({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    if (_promptInFlight || phase != VaultPhase.unlock) {
      return;
    }
    _promptInFlight = true;
    suppressLock = true;
    busy = true;
    _notify();
    try {
      final attempt = await biometrics.reveal(
        title: title,
        reason: reason,
        cancel: cancel,
      );
      switch (attempt.outcome) {
        case BiometricOutcome.success:
          final key = attempt.key;
          if (key == null) {
            await _disableBiometric('biometric_invalidated');
            break;
          }
          try {
            await _run(() async {
              final info = await core.unlockWithKey(vaultPath, key);
              await _finishUnlock(info);
            });
            if (phase == VaultPhase.ready) {
              _unlockFeedback(sound: true);
              if (autoSync) {
                await syncCloudNow();
              }
            } else {
              biometricNeedsPassword = true;
            }
          } finally {
            wipeBytes(key);
          }
        case BiometricOutcome.cancelled:
        case BiometricOutcome.failed:
        case BiometricOutcome.lockout:
          // Stay on the master password. A temporary lockout does not
          // delete the stored key, so the fingerprint button can try again.
          biometricNeedsPassword = true;
          errorToken = null;
          _notify();
        case BiometricOutcome.invalidated:
          await _disableBiometric('biometric_invalidated');
      }
    } finally {
      _releaseBiometricDialog();
      if (busy) {
        busy = false;
        _notify();
      }
    }
  }

  Future<void> _disableBiometric(String token) async {
    await biometrics.clear();
    settings.biometricEnabled = false;
    await settings.save();
    biometricNeedsPassword = true;
    errorToken = token;
    _notify();
  }

  void lock() {
    final id = sessionId;
    sessionId = null;
    hardwarePane = false;
    pendingHardwarePassword = null;
    items = [];
    passkeys = [];
    searchHits = null;
    auditRows = [];
    openItemId = null;
    openPasskeyId = null;
    adding = false;
    editing = false;
    draftCategory = null;
    generatedDraft = null;
    showGeneratorOptions = false;
    revealPassword = false;
    query = '';
    categoryFilter = null;
    tagFilter = null;
    auditKind = null;
    showingGenerator = false;
    showingTrash = false;
    showingDuplicates = false;
    showingConflicts = false;
    trashItems = [];
    duplicateGroups = [];
    syncConflicts = [];
    settingsPage = null;
    settingsReturn = null;
    recoveryScreen = false;
    recoveryReveal = null;
    recoveryPane = false;
    recoveryUnlocked = false;
    sharePreview = null;
    sharePackage = null;
    stagedCard = null;
    sharingKeyView = null;
    sharingContacts = [];
    shareItemId = null;
    shareContactId = null;
    errorToken = null;
    _copyGeneration++;
    cancelPendingTotpCopy();
    biometricNeedsPassword = false;
    _lockSerial++;
    if (id != null) {
      core.lock(id);
    }
    publishPasskeyProviderState(unlocked: false, passkeys: const []);
    phase = File(vaultPath).existsSync()
        ? VaultPhase.unlock
        : VaultPhase.welcome;
    _notify();
  }

  void setForeground(bool value) {
    if (inForeground == value) {
      return;
    }
    inForeground = value;
    _notify();
  }

  void setQuery(String value) {
    query = value;
    _applyQuery();
    _notify();
  }

  void focusSearch() {
    if (phase != VaultPhase.ready) {
      return;
    }
    showSection(VaultSection.items);
    searchFocus.requestFocus();
  }

  void shortcutNewItem() {
    if (phase != VaultPhase.ready) {
      return;
    }
    beginAdd();
  }

  void shortcutLock() {
    if (phase == VaultPhase.ready) {
      lock();
    }
  }

  Future<void> shortcutCopyPassword() async {
    final id = openItemId ?? (items.isEmpty ? null : items.first.id);
    if (id == null) {
      return;
    }
    final secret = readSecret(id, 'password');
    if (secret == null || secret.isEmpty) {
      return;
    }
    await copy(secret, kind: CopyKind.password, itemId: id);
  }

  Future<void> shortcutCopyPasswordIfNoSelection() async {
    final focus = FocusManager.instance.primaryFocus;
    final editable = focus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (editable != null && !editable.textEditingValue.selection.isCollapsed) {
      return;
    }
    await shortcutCopyPassword();
  }

  void shortcutEscape() {
    if (searchFocus.hasFocus) {
      searchFocus.unfocus();
      if (query.isNotEmpty) {
        setQuery('');
      }
      return;
    }
    handleBack();
  }

  Future<void> setBrowserPairing(bool value) async {
    settings.browserPairing = value;
    await settings.save();
    writeDesktopPrefsSync(
      autoCopyTotp: settings.autoCopyTotp,
      pairingEnabled: value,
    );
    _notify();
  }

  Future<void> setCloseToTray(bool value) async {
    settings.closeToTray = value;
    await settings.save();
    await setCloseToTrayNative(value);
    _notify();
  }

  void _applyQuery() {
    final id = sessionId;
    final needle = query.trim();
    if (id == null || needle.isEmpty) {
      searchHits = null;
      return;
    }
    try {
      searchHits = core.listItemsSmart(
        id,
        query: needle,
        smart: smartFilter,
        nowMs: _nowMs,
      );
    } catch (error) {
      errorToken = errorTokenOf(error);
      searchHits = [];
    }
  }

  void setSort({required bool recent}) {
    sortRecent = recent;
    _notify();
  }

  void toggleFavoritesFirst() {
    favoritesFirst = !favoritesFirst;
    _notify();
  }

  void showSection(VaultSection next) {
    section = next;
    openItemId = null;
    adding = false;
    editing = false;
    draftCategory = null;
    generatedDraft = null;
    showGeneratorOptions = false;
    categoryFilter = null;
    tagFilter = null;
    favoritesOnlyFilter = false;
    auditKind = null;
    showingGenerator = false;
    showingTrash = false;
    showingDuplicates = false;
    showingConflicts = false;
    settingsPage = null;
    settingsReturn = null;
    query = '';
    _notify();
  }

  void openItem(String id, {String? heroTag}) {
    openItemId = id;
    openItemHeroTag = heroTag ?? 'kv-item-icon-$id';
    openPasskeyId = null;
    adding = false;
    editing = false;
    _notify();
  }

  Future<void> setAutoCopyTotp(bool value) async {
    settings.autoCopyTotp = value;
    await settings.save();
    writeDesktopPrefsSync(
      autoCopyTotp: value,
      pairingEnabled: settings.browserPairing,
    );
    _notify();
  }

  Future<void> setAutofillInline(bool value) async {
    settings.autofillInline = value;
    await settings.save();
    _notify();
  }

  Future<void> setAutofillCards(bool value) async {
    settings.autofillCards = value;
    await settings.save();
    _notify();
  }

  Future<void> setAutofillIdentity(bool value) async {
    settings.autofillIdentity = value;
    await settings.save();
    _notify();
  }

  Future<void> setAutofillSave(bool value) async {
    settings.autofillSave = value;
    await settings.save();
    _notify();
  }

  Future<void> setAutofillFillTotp(bool value) async {
    settings.autofillFillTotp = value;
    await settings.save();
    _notify();
  }

  void openPasskey(String credentialId) {
    openPasskeyId = credentialId;
    openItemId = null;
    adding = false;
    editing = false;
    enforceSecureScreen();
    _notify();
  }

  PasskeyInfo? openPasskeyView() {
    final id = openPasskeyId;
    if (id == null) {
      return null;
    }
    for (final row in passkeys) {
      if (row.credentialId == id) {
        return row;
      }
    }
    return null;
  }

  List<PasskeyInfo> visiblePasskeys() {
    final needle = query.trim().toLowerCase();
    final rows = passkeys.where((row) {
      if (needle.isEmpty) {
        return true;
      }
      return row.rpId.toLowerCase().contains(needle) ||
          row.rpName.toLowerCase().contains(needle) ||
          row.userName.toLowerCase().contains(needle);
    }).toList();
    rows.sort((a, b) => a.rpId.compareTo(b.rpId));
    return rows;
  }

  List<PasskeyInfo> passkeysForItem(String itemId) {
    String host = '';
    for (final item in items) {
      if (item.id == itemId) {
        host = item.url;
        break;
      }
    }
    final bare = host
        .replaceFirst('https://', '')
        .replaceFirst('http://', '')
        .split('/')
        .first
        .toLowerCase();
    return passkeys.where((row) {
      if (row.linkedItemId == itemId) {
        return true;
      }
      if (bare.isEmpty) {
        return false;
      }
      return bare == row.rpId || bare.endsWith('.${row.rpId}');
    }).toList();
  }

  bool get showingPasskeys =>
      chipCategory == 'passkey' || categoryFilter == 'passkey';

  void deleteOpenPasskey() {
    final id = sessionId;
    final cred = openPasskeyId;
    if (id == null || cred == null) {
      return;
    }
    try {
      core.deletePasskey(id, cred);
      openPasskeyId = null;
      passkeys = core.listAllPasskeys(id);
      _publishPasskeys();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  ItemSummary? linkedLoginFor(PasskeyInfo passkey) {
    final linked = passkey.linkedItemId;
    if (linked != null) {
      for (final item in items) {
        if (item.id == linked) {
          return item;
        }
      }
    }
    return null;
  }

  List<ItemSummary> loginChoices() {
    return items.where((item) => item.category == 'login').toList();
  }

  List<PasskeyInfo> unlinkedPasskeys() {
    return passkeys.where((row) => row.linkedItemId == null).toList();
  }

  void linkPasskey(String credentialId, String? itemId) {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      core.linkPasskeyToItem(id, credentialId, itemId);
      passkeys = core.listAllPasskeys(id);
      _publishPasskeys();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void _publishPasskeys() {
    publishPasskeyProviderState(
      unlocked: sessionId != null,
      passkeys: [
        for (final row in passkeys)
          {
            'credentialId': row.credentialId,
            'rpId': row.rpId,
            'userName': row.userName,
            'userDisplayName': row.userDisplayName,
          },
      ],
    );
  }

  void useGeneratedPassword(String password) {
    adding = true;
    editing = false;
    openItemId = null;
    draftCategory = 'login';
    generatedDraft = password;
    showGeneratorOptions = true;
    revealPassword = true;
    showingGenerator = false;
    _notify();
  }

  void beginAdd() {
    adding = true;
    editing = false;
    openItemId = null;
    draftCategory = null;
    generatedDraft = null;
    showGeneratorOptions = false;
    revealPassword = false;
    _notify();
  }

  void chooseCategory(String category) {
    draftCategory = category;
    generatedDraft = null;
    showGeneratorOptions = false;
    revealPassword = false;
    _notify();
  }

  void beginEdit({String? password}) {
    final current = readOpenItem();
    adding = true;
    editing = true;
    draftCategory = current?.category ?? draftCategory ?? 'login';
    generatedDraft = password;
    showGeneratorOptions = false;
    revealPassword = false;
    _notify();
  }

  bool get canBack =>
      adding ||
      openItemId != null ||
      openPasskeyId != null ||
      settingsPage != null ||
      recoveryScreen ||
      categoryFilter != null ||
      tagFilter != null ||
      favoritesOnlyFilter ||
      auditKind != null ||
      showingGenerator ||
      showingTrash ||
      showingDuplicates ||
      showingConflicts;

  /// True when Back should stay in the app. False on the welcome screen, the
  /// lock screen, and All Items, where Android should move the task back.
  bool get backStaysInApp => switch (phase) {
    VaultPhase.loading || VaultPhase.welcome || VaultPhase.unlock => false,
    VaultPhase.create || VaultPhase.restore || VaultPhase.biometric => true,
    VaultPhase.ready => canBack || selecting || section != VaultSection.items,
  };

  /// Handles one Back. Returns false when the app should leave for the system.
  bool handleBack() {
    switch (phase) {
      case VaultPhase.loading:
      case VaultPhase.welcome:
      case VaultPhase.unlock:
        if (recoveryPane && !recoveryUnlocked) {
          cancelRecoveryUnlock();
          return true;
        }
        return false;
      case VaultPhase.create:
      case VaultPhase.restore:
        showWelcome();
        return true;
      case VaultPhase.biometric:
        finishBiometricStep(enable: false);
        return true;
      case VaultPhase.ready:
        if (emergencyKitOpen) {
          closeEmergencyKit();
          return true;
        }
        if (selecting) {
          toggleSelecting(false);
          return true;
        }
        if (canBack) {
          back();
          return true;
        }
        if (section != VaultSection.items) {
          showSection(VaultSection.items);
          return true;
        }
        return false;
    }
  }

  void back() {
    if (adding) {
      if (draftCategory != null && !editing) {
        draftCategory = null;
        generatedDraft = null;
        showGeneratorOptions = false;
      } else {
        adding = false;
        editing = false;
        draftCategory = null;
      }
      _notify();
      return;
    }
    if (openPasskeyId != null) {
      openPasskeyId = null;
      restoreSecureScreen();
      _notify();
      return;
    }
    if (openItemId != null) {
      openItemId = null;
      openItemHeroTag = null;
      editing = false;
      _notify();
      return;
    }
    if (showingGenerator) {
      showingGenerator = false;
      _notify();
      return;
    }
    if (auditKind != null) {
      auditKind = null;
      auditRows = [];
      _notify();
      return;
    }
    if (showingTrash || showingDuplicates || showingConflicts) {
      showingTrash = false;
      showingDuplicates = false;
      showingConflicts = false;
      restoreSecureScreen();
      _notify();
      return;
    }
    if (settingsPage == SettingsPage.sharing &&
        sharingPane != SharingPane.mine) {
      sharingPane = SharingPane.mine;
      sharePackage = null;
      sharePreview = null;
      stagedCard = null;
      _notify();
      return;
    }
    if (settingsPage == SettingsPage.importPasswords &&
        importPane != ImportPane.sources) {
      if (importPane == ImportPane.done) {
        importPane = ImportPane.preview;
      } else {
        _clearImportSecrets();
        importPane = ImportPane.sources;
      }
      _notify();
      return;
    }
    if (recoveryScreen) {
      if (recoveryReveal == null) {
        closeRecoveryKey();
      }
      return;
    }
    if (settingsPage != null) {
      final returning = settingsPage == SettingsPage.sharing
          ? settingsReturn
          : null;
      settingsPage = returning;
      settingsReturn = null;
      restoreSecureScreen();
      _notify();
      return;
    }
    if (categoryFilter != null || tagFilter != null || favoritesOnlyFilter) {
      categoryFilter = null;
      tagFilter = null;
      favoritesOnlyFilter = false;
      _notify();
    }
  }

  void openSharing() {
    if (settingsPage != null && settingsPage != SettingsPage.sharing) {
      settingsReturn = settingsPage;
    }
    settingsPage = SettingsPage.sharing;
    sharingPane = SharingPane.mine;
    sharePackage = null;
    sharePreview = null;
    _refreshSharing();
    _notify();
  }

  void showSharing(SharingPane pane) {
    sharingPane = pane;
    final id = sessionId;
    if (pane == SharingPane.import &&
        sharePreview == null &&
        seedSharingPreview &&
        id != null) {
      try {
        sharePreview = core.previewSharedItem(id, Uint8List(0));
        stagedCard ??= Uint8List(1);
        errorToken = null;
      } catch (error) {
        sharePreview = null;
        errorToken = errorTokenOf(error);
      }
    }
    if (pane == SharingPane.add && stagedCard == null && seedSharingPreview) {
      stagedCard = Uint8List(32);
    }
    _notify();
  }

  void _refreshSharing() {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      sharingKeyView = core.sharingKey(id);
      sharingContacts = core.listSharingContacts(id);
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
  }

  void stageSharingCard(Uint8List bytes) {
    stagedCard = bytes;
    _notify();
  }

  void addSharingContact(String name) {
    final id = sessionId;
    final card = stagedCard;
    if (id == null || card == null) {
      return;
    }
    try {
      core.addSharingContact(id, name, card);
      stagedCard = null;
      _refreshSharing();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void verifySharingContact(String contactId) {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      core.setContactVerified(id, contactId, true);
      _refreshSharing();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void chooseShareItem(String itemId) {
    shareItemId = itemId;
    sharePackage = null;
    _notify();
  }

  void chooseShareContact(String contactId) {
    shareContactId = contactId;
    sharePackage = null;
    _notify();
  }

  void setOmitTotp(bool value) {
    omitTotp = value;
    sharePackage = null;
    _notify();
  }

  /// Fingerprint when it is turned on, otherwise the master password.
  /// Cancel returns false and does not run the action. A failed fingerprint
  /// falls through to the password, which is the same fallback as unlock.
  Future<bool> confirmSharing({
    required String title,
    required String reason,
    required String cancel,
    required Future<String?> Function(String? errorToken) askPassword,
  }) async {
    if (_confirming) {
      return false;
    }
    _confirming = true;
    try {
      if (settings.biometricEnabled) {
        final accepted = await _confirmBiometric(
          title: title,
          reason: reason,
          cancel: cancel,
        );
        if (accepted != null) {
          return accepted;
        }
      }
      String? error;
      while (true) {
        final password = await askPassword(error);
        if (password == null) {
          return false;
        }
        final id = sessionId;
        if (id == null) {
          return false;
        }
        try {
          await core.confirmMasterPassword(id, password);
          return true;
        } catch (caught) {
          error = errorTokenOf(caught);
        }
      }
    } finally {
      _confirming = false;
    }
  }

  /// `true` when the fingerprint was accepted, `false` when it was cancelled,
  /// and null when the master password should be asked instead.
  Future<bool?> _confirmBiometric({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    _promptInFlight = true;
    suppressLock = true;
    try {
      final attempt = await biometrics.reveal(
        title: title,
        reason: reason,
        cancel: cancel,
      );
      final key = attempt.key;
      switch (attempt.outcome) {
        case BiometricOutcome.success:
          if (key == null) {
            await _disableBiometric('biometric_invalidated');
            return null;
          }
          wipeBytes(key);
          return true;
        case BiometricOutcome.cancelled:
          if (key != null) {
            wipeBytes(key);
          }
          return false;
        case BiometricOutcome.invalidated:
          if (key != null) {
            wipeBytes(key);
          }
          await _disableBiometric('biometric_invalidated');
          return null;
        case BiometricOutcome.failed:
        case BiometricOutcome.lockout:
          if (key != null) {
            wipeBytes(key);
          }
          return null;
      }
    } finally {
      _releaseBiometricDialog();
    }
  }

  void sealShare() {
    final id = sessionId;
    final itemId = shareItemId;
    final contactId = shareContactId;
    if (id == null || itemId == null || contactId == null) {
      return;
    }
    try {
      sharePackage = core.sealItemForContact(id, itemId, contactId, omitTotp);
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void previewShare(Uint8List bytes) {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      sharePreview = core.previewSharedItem(id, bytes);
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
      sharePreview = null;
    }
    _notify();
  }

  Future<void> importShare(Uint8List bytes) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      final itemId = core.importSharedItem(id, bytes);
      openItemId = itemId;
      settingsPage = null;
      settingsReturn = null;
      sharingPane = SharingPane.mine;
      await _reload();
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void openCategory(String category) {
    categoryFilter = category;
    tagFilter = null;
    favoritesOnlyFilter = false;
    openItemId = null;
    query = '';
    _notify();
  }

  void openTag(String tag) {
    tagFilter = tag;
    categoryFilter = null;
    favoritesOnlyFilter = false;
    openItemId = null;
    query = '';
    _notify();
  }

  void openFavorites() {
    favoritesOnlyFilter = true;
    categoryFilter = null;
    tagFilter = null;
    openItemId = null;
    query = '';
    _notify();
  }

  VaultSecurityInfo? vaultSecurity;
  RecoveryKeyReveal? recoveryReveal;
  bool recoveryPane = false;
  bool recoveryUnlocked = false;
  bool recoveryScreen = false;

  void enforceSecureScreen() {
    SecureWindow.setSecure(true);
  }

  void restoreSecureScreen() {
    if (recoveryScreen ||
        recoveryPane ||
        settingsPage == SettingsPage.security) {
      SecureWindow.setSecure(true);
      return;
    }
    SecureWindow.setSecure(!settings.allowScreenshots);
  }

  void openSettings(SettingsPage page) {
    settingsReturn = null;
    settingsPage = page;
    if (page == SettingsPage.security) {
      enforceSecureScreen();
      refreshVaultSecurity();
    }
    if (page == SettingsPage.importPasswords) {
      importPane = ImportPane.sources;
      importPreview = null;
      importResult = null;
      importFileDeleted = false;
      _clearImportSecrets();
      errorToken = null;
    }
    _notify();
  }

  String importErrorText(AppLocalizations l10n) {
    final token = errorToken;
    if (token != null && token.startsWith('invalid_input:')) {
      final stage = token.substring('invalid_input:'.length);
      return '${l10n.importInvalidFile} ($stage)';
    }
    return switch (token) {
      'wrong_password' => l10n.importWrongPassword,
      'bitwarden_account_encrypted' ||
      'encrypted_bitwarden' => l10n.importBitwardenAccountEncrypted,
      'invalid_input' || 'needs_password' || 'too_large' => l10n.importInvalidFile,
      _ => explainToken(l10n, errorToken, core.minMasterLength),
    };
  }

  void _clearImportSecrets() {
    importBytes = null;
    importKeyfileBytes = null;
    importKeyfileName = null;
    importSource = null;
    importFileName = null;
    importSupportsKeyfile = false;
  }

  void setImportKeyfile(Uint8List? bytes, String? name) {
    importKeyfileBytes = bytes;
    importKeyfileName = name;
    _notify();
  }

  void showImportPreview() {
    importPane = ImportPane.preview;
    _notify();
  }

  void setImportUpdateDuplicates(bool update) {
    importUpdateDuplicates = update;
    importDuplicatePolicy = update ? 'replace' : 'skip';
    _notify();
  }

  void setImportDuplicatePolicy(String policy) {
    importDuplicatePolicy = policy;
    importUpdateDuplicates = policy == 'replace';
    _notify();
  }

  void setImportSourceOverride(String source) {
    importSource = source;
    _notify();
  }

  Future<void> previewImportFile(
    String source,
    Uint8List bytes,
    String path,
  ) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    if (bytes.length > 64 * 1024 * 1024) {
      errorToken = 'too_large';
      _notify();
      return;
    }
    try {
      var resolved = source;
      if (source == 'auto' || source.isEmpty) {
        resolved = core.detectImportFormat(bytes, path);
        if (resolved == 'unknown') {
          resolved = 'chrome';
        }
      }
      importDetectedSource = resolved;
      final inspect = core.inspectImportFile(resolved, bytes);
      importSource = resolved;
      importFileName = path.split(Platform.pathSeparator).last;
      if (inspect.encrypted || inspect.needsPassword) {
        importBytes = bytes;
        importSupportsKeyfile = inspect.supportsKeyfile;
        importKeyfileBytes = null;
        importKeyfileName = null;
        importExportPath = null;
        importPane = ImportPane.unlock;
        errorToken = null;
        await SecureWindow.setSecure(true);
      } else {
        importPreview = core.previewImport(id, resolved, bytes);
        importExportPath = path;
        importPane = ImportPane.preview;
        errorToken = null;
      }
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> unlockImportFile(String password) async {
    final id = sessionId;
    final source = importSource;
    final bytes = importBytes;
    if (id == null || source == null || bytes == null) {
      return;
    }
    busy = true;
    _notify();
    try {
      importPreview = core.previewImportWithPassword(
        id,
        source,
        bytes,
        password,
        importKeyfileBytes ?? Uint8List(0),
      );
      importPane = ImportPane.preview;
      errorToken = null;
      importBytes = null;
      importKeyfileBytes = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> commitImport() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    busy = true;
    _notify();
    try {
      importResult = core.commitImportPolicy(id, importDuplicatePolicy);
      final path = importExportPath ?? '';
      var deleted = path.isNotEmpty && core.deleteExportFile(path);
      if (!deleted && path.isNotEmpty) {
        try {
          final file = File(path);
          if (file.existsSync()) {
            await file.delete();
            deleted = !file.existsSync();
          }
        } catch (_) {}
      }
      importFileDeleted = deleted;
      importPane = ImportPane.done;
      errorToken = null;
      _clearImportSecrets();
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    } finally {
      busy = false;
      _notify();
    }
  }

  void closeImport() {
    importPane = ImportPane.sources;
    importPreview = null;
    importResult = null;
    settingsPage = null;
    _clearImportSecrets();
    SecureWindow.setSecure(!settings.allowScreenshots);
    _notify();
  }

  List<PasswordHistoryEntry> openPasswordHistory() {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return const [];
    }
    try {
      return core.passwordHistory(id, itemId);
    } catch (error) {
      errorToken = errorTokenOf(error);
      return const [];
    }
  }

  Future<void> restoreHistoryPassword(int index) async {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    try {
      core.restorePasswordHistory(id, itemId, index);
      await _reload();
      errorToken = null;
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> clearOpenPasswordHistory() async {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    try {
      core.clearPasswordHistory(id, itemId);
      await _reload();
      errorToken = null;
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> openAudit(String kind) async {
    showingGenerator = kind == 'generator';
    auditKind = kind == 'generator' ? null : kind;
    categoryFilter = null;
    tagFilter = null;
    settingsPage = null;
    settingsReturn = null;
    openItemId = null;
    adding = false;
    query = '';
    final id = sessionId;
    if (id != null && countedAudits.contains(kind)) {
      try {
        auditRows = core.auditItems(id, kind, _nowMs, settings.auditMaxAgeDays);
        errorToken = null;
      } catch (error) {
        errorToken = errorTokenOf(error);
        auditRows = [];
      }
    } else {
      auditRows = [];
    }
    _notify();
  }

  List<ItemSummary> visibleItems({bool auditList = false}) {
    final fromRust = !auditList && searchHits != null;
    final source = auditList ? auditRows : (searchHits ?? items);
    final needle = query.trim().toLowerCase();
    final rows = source.where((item) {
      if (!auditList) {
        if (categoryFilter == 'more' &&
            knownCategories.contains(item.category)) {
          return false;
        }
        if (categoryFilter != null &&
            categoryFilter != 'more' &&
            item.category != categoryFilter) {
          return false;
        }
        if (chipCategory != null && item.category != chipCategory) {
          return false;
        }
        if (tagFilter != null && !item.tags.contains(tagFilter)) {
          return false;
        }
        if (favoritesOnlyFilter && !item.favorite) {
          return false;
        }
        if (smartFilter != null && searchHits == null) {
          // Smart filters are applied in Rust via listItemsSmart.
        }
      }
      if (fromRust || needle.isEmpty) {
        return true;
      }
      return item.title.toLowerCase().contains(needle) ||
          item.subtitle.toLowerCase().contains(needle) ||
          item.tags.any((tag) => tag.toLowerCase().contains(needle));
    }).toList();
    rows.sort((a, b) {
      if (favoritesFirst && a.favorite != b.favorite) {
        return a.favorite ? -1 : 1;
      }
      if (sortRecent && a.modifiedMs != b.modifiedMs) {
        return b.modifiedMs.compareTo(a.modifiedMs);
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return rows;
  }

  void refreshVisible() {
    _notify();
  }

  int countCategory(String category) {
    if (category == 'more') {
      return items
          .where((item) => !knownCategories.contains(item.category))
          .length;
    }
    return items.where((item) => item.category == category).length;
  }

  List<({String tag, int count})> tagCounts() {
    final counts = <String, int>{};
    for (final item in items) {
      for (final tag in item.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final names = counts.keys.toList()..sort();
    return [for (final name in names) (tag: name, count: counts[name] ?? 0)];
  }

  GeneratorSettings get generator => settings.generator;

  Future<void> saveGenerator() => settings.save();

  String generateUsingSettings() {
    final chosen = settings.generator;
    if (chosen.passphrase) {
      return core.generatePassphrase(chosen.words, chosen.separator);
    }
    return core.generatePassword(
      PasswordRequest(
        length: chosen.length,
        lower: chosen.lower,
        upper: chosen.upper,
        digits: chosen.digits,
        symbols: chosen.symbols,
        excludeAmbiguous: chosen.excludeAmbiguous,
      ),
    );
  }

  ItemDetail? readOpenItem({bool includeSecrets = false}) {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return null;
    }
    try {
      final item = core.getItem(id, itemId);
      if (includeSecrets) {
        return item;
      }
      return ItemDetail(
        id: item.id,
        category: item.category,
        favorite: item.favorite,
        auditExcluded: item.auditExcluded,
        tags: item.tags,
        revision: item.revision,
        modifiedMs: item.modifiedMs,
        expiresAt: item.expiresAt,
        travelSafe: item.travelSafe,
        customIcon: item.customIcon,
        attachments: item.attachments,
        customFields: item.customFields,
        fields: [
          for (final field in item.fields)
            if ((field.key == 'password' || field.key == 'cvv') &&
                field.value.isNotEmpty)
              FieldValue(
                key: field.key,
                value: '•' * field.value.length,
                sensitive: true,
              )
            else
              field,
        ],
      );
    } catch (error) {
      errorToken = errorTokenOf(error);
      return null;
    }
  }

  Future<bool> saveCurrent(ItemInput input) async {
    final id = sessionId;
    if (id == null) {
      return false;
    }
    try {
      final saved = core.saveItem(id, input);
      await _reload();
      openItemId = saved;
      adding = false;
      editing = false;
      draftCategory = null;
      generatedDraft = null;
      showGeneratorOptions = false;
      errorToken = null;
      _notify();
      await _syncAfterWrite();
      return true;
    } catch (error) {
      final token = errorTokenOf(error);
      errorToken = token == 'invalid_input' ? 'totp_invalid' : token;
      _notify();
      return false;
    }
  }

  Future<void> toggleFavorite() async {
    final id = sessionId;
    final item = readOpenItem();
    if (id == null || item == null) {
      return;
    }
    try {
      core.setFavorite(id, item.id, !item.favorite);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> openTrash() async {
    showingTrash = true;
    showingDuplicates = false;
    showingConflicts = false;
    auditKind = null;
    categoryFilter = null;
    tagFilter = null;
    openItemId = null;
    adding = false;
    enforceSecureScreen();
    await _reload();
    _notify();
  }

  Future<void> openDuplicates() async {
    showingDuplicates = true;
    showingTrash = false;
    showingConflicts = false;
    auditKind = null;
    section = VaultSection.audit;
    await _reload();
    _notify();
  }

  Future<void> openConflicts() async {
    showingConflicts = true;
    showingTrash = false;
    showingDuplicates = false;
    settingsPage = SettingsPage.sync;
    section = VaultSection.settings;
    enforceSecureScreen();
    await _reload();
    _notify();
  }

  Future<void> restoreTrashItem(String id) async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.restoreItem(session, id);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> purgeTrashItem(String id) async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.purgeItem(session, id);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> emptyTrash() async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.emptyTrash(session);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> mergeDuplicateGroup(DuplicateGroupView group) async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.mergeDuplicates(session, [for (final item in group.items) item.id]);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> trashDuplicate(String id) async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.deleteItem(session, id);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> resolveConflict(String id, String choice) async {
    final session = sessionId;
    if (session == null) {
      return;
    }
    try {
      core.resolveSyncConflict(session, id, choice);
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  OtpAuthView parseOtpauth(String uri) => core.parseOtpauthUri(uri);

  QrView wifiQr(String id) {
    final session = sessionId;
    if (session == null) {
      throw StateError('locked');
    }
    return core.wifiItemQr(session, id);
  }

  Future<void> deleteOpenItem() async {
    final itemId = openItemId;
    if (itemId == null) {
      return;
    }
    await deleteItemById(itemId);
    openItemId = null;
    editing = false;
    _notify();
  }

  Future<void> deleteItemById(String itemId) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      core.deleteItem(id, itemId);
      if (openItemId == itemId) {
        openItemId = null;
        editing = false;
      }
      await _reload();
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  int strength(String password, {List<String> hints = const []}) {
    if (hints.isEmpty) {
      return core.passwordStrength(password);
    }
    return core.passwordStrengthFor(password, hints);
  }

  String generatePassword(PasswordRequest request) =>
      core.generatePassword(request);

  String generatePassphrase(int words, String separator) {
    return core.generatePassphrase(words, separator);
  }

  List<CoverTotpRow> coverTotpRows() {
    final rows = <CoverTotpRow>[];
    final ordered = [
      ...items.where((item) => item.favorite && item.hasTotp),
      ...items.where((item) => item.hasTotp && !item.favorite),
    ];
    for (final item in ordered) {
      final secret = readSecret(item.id, 'totp') ?? '';
      if (secret.isEmpty) {
        continue;
      }
      try {
        final view = totp(secret);
        rows.add(
          CoverTotpRow(
            title: item.title,
            code: view.code,
            period: view.period,
            secondsRemaining: view.secondsRemaining,
          ),
        );
      } catch (_) {}
    }
    return rows;
  }

  TotpView totp(String secret) {
    final seconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return core.totpNow(secret, seconds);
  }

  bool totpCopyPending = false;
  String? _pendingTotpItemId;
  int _totpCopyGeneration = 0;
  Duration totpAutoCopyDelay = const Duration(seconds: 5);

  void cancelPendingTotpCopy() {
    _totpCopyGeneration++;
    _totpCopyTimer?.cancel();
    _totpCopyTimer = null;
    totpCopyPending = false;
    _pendingTotpItemId = null;
  }

  Future<void> copyPendingTotpNow() async {
    final itemId = _pendingTotpItemId;
    cancelPendingTotpCopy();
    if (itemId == null) {
      _notify();
      return;
    }
    await _copyLiveTotp(itemId);
  }

  Future<void> copy(
    String value, {
    CopyKind kind = CopyKind.generic,
    String? itemId,
  }) async {
    if (kind != CopyKind.otp) {
      cancelPendingTotpCopy();
    }
    const channel = MethodChannel('app.keyvault/clipboard');
    try {
      await channel.invokeMethod<void>('setSensitive', {'text': value});
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: value));
    }
    HapticFeedback.selectionClick();
    copyKind = kind;
    copyNotice++;
    _notify();
    if (kind == CopyKind.password && itemId != null) {
      _scheduleTotpCopy(itemId);
    }
    final seconds = settings.clipboardClearSeconds;
    if (seconds <= 0) {
      return;
    }
    final generation = ++_copyGeneration;
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(Duration(seconds: seconds), () async {
      if (generation != _copyGeneration) {
        return;
      }
      try {
        await channel.invokeMethod<void>('clear');
      } catch (_) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  void _scheduleTotpCopy(String itemId) {
    if (!settings.autoCopyTotp) {
      return;
    }
    final secret = readSecret(itemId, 'totp') ?? '';
    if (secret.isEmpty) {
      return;
    }
    totpCopyPending = true;
    _pendingTotpItemId = itemId;
    final generation = ++_totpCopyGeneration;
    _notify();
    _totpCopyTimer?.cancel();
    _totpCopyTimer = Timer(totpAutoCopyDelay, () {
      if (generation != _totpCopyGeneration) {
        return;
      }
      totpCopyPending = false;
      _pendingTotpItemId = null;
      unawaited(_copyLiveTotp(itemId));
    });
  }

  Future<void> _copyLiveTotp(String itemId) async {
    final secret = readSecret(itemId, 'totp') ?? '';
    if (secret.isEmpty) {
      return;
    }
    try {
      await copy(totp(secret).code, kind: CopyKind.otp);
    } catch (_) {}
  }

  Future<void> setAutoLock(int seconds) async {
    settings.autoLockSeconds = seconds;
    await settings.save();
    _notify();
  }

  Future<void> setLanguage(String? code) async {
    settings.languageCode = code;
    await settings.save();
    _notify();
  }

  Future<void> setTheme(AppThemeChoice choice) async {
    settings.theme = choice;
    await settings.save();
    _notify();
  }

  Future<void> setLiquidGlass(bool value) async {
    settings.liquidGlass = value;
    await settings.save();
    _notify();
  }

  Future<void> setReduceTransparency(bool value) async {
    settings.reduceTransparency = value;
    await settings.save();
    _notify();
  }

  Future<void> setUnlockSound(bool value) async {
    settings.unlockSound = value;
    await settings.save();
    _notify();
  }

  Future<void> setShowItemCounts(bool value) async {
    settings.showItemCounts = value;
    await settings.save();
    _notify();
  }

  Future<void> setShowSubtitles(bool value) async {
    settings.showSubtitles = value;
    await settings.save();
    _notify();
  }

  Future<void> setSwipeRightAction(String value) async {
    settings.swipeRightAction = SettingsStore.normalizeSwipeAction(
      value,
      'copyPassword',
    );
    await settings.save();
    _notify();
  }

  Future<void> setSwipeLeftAction(String value) async {
    settings.swipeLeftAction = SettingsStore.normalizeSwipeAction(
      value,
      'favorite',
    );
    await settings.save();
    _notify();
  }

  Future<void> setWebsiteIcons(bool value) async {
    settings.websiteIcons = value;
    await settings.save();
    if (!value) {
      icons.clearMemory();
    }
    iconEpoch++;
    _notify();
  }

  Future<void> clearIconCache() async {
    try {
      core.clearIconCache(iconCacheDir);
    } catch (_) {}
    icons.clearMemory();
    iconEpoch++;
    copyKind = CopyKind.cacheCleared;
    copyNotice++;
    _notify();
  }

  Future<void> setLockOnLeave(bool value) async {
    settings.lockOnLeave = value;
    await settings.save();
    _notify();
  }

  Future<void> setHideSensitiveFields(bool value) async {
    settings.hideSensitiveFields = value;
    await settings.save();
    _notify();
  }

  Future<void> setClipboardClear(int seconds) async {
    settings.clipboardClearSeconds = seconds;
    await settings.save();
    _notify();
  }

  Future<void> setAllowScreenshots(bool value) async {
    settings.allowScreenshots = value;
    await settings.save();
    await SecureWindow.setSecure(!value);
    _notify();
  }

  /// Deletes the vault file after the master password opens it.
  ///
  /// Once the file is gone, the open session is dropped even if clearing
  /// biometrics or saving settings fails. Otherwise the next edit would
  /// write the vault back.
  Future<bool> eraseEverything(String password) async {
    if (password.isEmpty) {
      errorToken = 'password_required';
      _notify();
      return false;
    }
    final id = sessionId;
    if (id == null) {
      errorToken = 'session_expired';
      _notify();
      return false;
    }
    busy = true;
    errorToken = null;
    _notify();
    try {
      await core.confirmMasterPassword(id, password);
    } catch (error) {
      busy = false;
      errorToken = errorTokenOf(error);
      _notify();
      return false;
    }
    final vault = File(vaultPath);
    final lockout = File('${vault.path}.lockout');
    try {
      if (vault.existsSync()) {
        vault.deleteSync();
      }
    } catch (error) {
      busy = false;
      errorToken = errorTokenOf(error);
      _notify();
      return false;
    }
    if (vault.existsSync()) {
      busy = false;
      errorToken = 'generic';
      _notify();
      return false;
    }
    try {
      if (lockout.existsSync()) {
        lockout.deleteSync();
      }
    } catch (_) {}
    try {
      await biometrics.clear();
    } catch (_) {}
    settings.biometricEnabled = false;
    try {
      await settings.save();
    } catch (_) {}
    busy = false;
    lock();
    showNotice(CopyKind.vaultErased);
    return true;
  }

  String? readSecret(String itemId, String key) {
    final id = sessionId;
    if (id == null) {
      return null;
    }
    try {
      return core.readSecret(id, itemId, key);
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      return null;
    }
  }

  Future<void> toggleFavoriteId(String itemId) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    final current = items.where((row) => row.id == itemId);
    if (current.isEmpty) {
      return;
    }
    try {
      core.setFavorite(id, itemId, !current.first.favorite);
      await _reload();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> setAuditAge(int days) async {
    settings.auditMaxAgeDays = days;
    await settings.save();
    await _reload();
    _notify();
  }

  Future<bool> setBiometric({
    required bool enabled,
    required String title,
    required String reason,
    required String cancel,
  }) async {
    if (!enabled) {
      await biometrics.clear();
      settings.biometricEnabled = false;
      await settings.save();
      _notify();
      return true;
    }
    if (!await biometrics.isAvailable) {
      errorToken = 'biometric_unavailable';
      _notify();
      return false;
    }
    final id = sessionId;
    if (id == null) {
      return false;
    }
    final key = core.copyVaultKey(id);
    suppressLock = true;
    try {
      final stored = await biometrics.protect(
        title: title,
        reason: reason,
        cancel: cancel,
        vaultKey: key,
      );
      if (!stored) {
        errorToken = 'generic';
        _notify();
        return false;
      }
      settings.biometricEnabled = true;
      await settings.save();
      errorToken = null;
      _notify();
      return true;
    } finally {
      _releaseBiometricDialog();
      wipeBytes(key);
    }
  }

  Future<bool> changeMasterPassword({
    required String current,
    required String password,
    required String confirm,
  }) async {
    if (current.isEmpty || password.isEmpty || confirm.isEmpty) {
      errorToken = 'password_required';
      _notify();
      return false;
    }
    if (password != confirm) {
      errorToken = 'mismatch';
      _notify();
      return false;
    }
    final id = sessionId;
    if (id == null) {
      errorToken = 'session_expired';
      _notify();
      return false;
    }
    await _run(() => core.changeMasterPassword(id, current, password));
    if (errorToken == null) {
      await _syncAfterWrite();
      showNotice(CopyKind.passwordUpdated);
      return true;
    }
    return false;
  }

  Future<void> exportTo(String dest) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async => core.exportVault(id, dest));
  }

  void refreshUi() => _notify();

  Future<void> exportKvbackupTo(String dest, String password) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async => core.exportKvbackup(id, dest, password));
  }

  Future<void> importFrom(String src) async {
    await _run(() async {
      core.importVault(src, vaultPath, '');
      lock();
    });
  }

  String? screenshotScreen;

  /// Bumped on unlock and vault switch so the list can replay its entrance.
  int listEntranceEpoch = 0;

  Future<void> _prepareScreenshot(String screen) async {
    screenshotScreen = screen;
    seedSharingPreview = true;
    prefillPassword = screen == 'create' ? 'Screenshot-demo-password-1' : null;
    if (screen == 'create' ||
        screen == 'welcome' ||
        screen == 'restore' ||
        screen == 'biometric' ||
        screen == 'biometric-restore') {
      if (screen == 'biometric' || screen == 'biometric-restore') {
        final info = await core.createVault(
          vaultPath,
          'Screenshot-demo-password-1',
        );
        sessionId = info.sessionId;
        phase = VaultPhase.biometric;
        pendingBiometricAfterRestore = screen == 'biometric-restore';
        _notify();
        return;
      }
      phase = switch (screen) {
        'create' => VaultPhase.create,
        'restore' => VaultPhase.restore,
        _ => VaultPhase.welcome,
      };
      _notify();
      return;
    }
    final info = await core.createVault(
      vaultPath,
      'Screenshot-demo-password-1',
    );
    sessionId = info.sessionId;
    try {
      vaults = core.migrateVaults(
        vaultPath,
        localeKo: settings.languageCode == 'ko',
      );
    } catch (_) {}
    _seedScreenshotItems();
    if (screen == 'unlock' ||
        screen == 'unlock-recovery' ||
        screen == 'hardware-tap') {
      lock();
      refreshVaultSecurity();
      if (screen == 'unlock-recovery') {
        beginRecoveryUnlock();
      }
      if (screen == 'hardware-tap') {
        phase = VaultPhase.unlock;
        hardwarePane = true;
        pendingHardwarePassword = 'Screenshot-demo-password-1';
        enforceSecureScreen();
        _notify();
      }
      return;
    }
    phase = VaultPhase.ready;
    listEntranceEpoch++;
    section = switch (screen) {
      'browse' => VaultSection.browse,
      'audit' ||
      'audit-expiring' ||
      'v271-duplicates' ||
      'v271-desktop' => VaultSection.audit,
      'settings' ||
      'v27-settings-vaults' ||
      'v27-vaults-sheet' ||
      'advanced' ||
      'about' ||
      'security' ||
      'hardware-keys' ||
      'security-v20' ||
      'recovery-key' ||
      'appearance' ||
      'settings-icons' ||
      'sync' ||
      'sync-off' ||
      'sync-connected' ||
      'sync-syncing' ||
      'sync-error' ||
      'sync-conflict' ||
      'v271-conflicts' ||
      'sync-restore' ||
      'sync-setup-solid' ||
      'sync-folder-setup' ||
      'sync-failed' ||
      'sharing' ||
      'autofill' ||
      'passkeys-settings' ||
      'import-sources' ||
      'import-unlock' ||
      'import-preview' ||
      'import-done' ||
      'backup-kit' ||
      'v280-backup-kit' ||
      'v280-autofill' ||
      'v280-import' ||
      'v280-swipe-settings' ||
      'desktop' ||
      'browser-extension' => VaultSection.settings,
      'fold-cover-2fa' || 'travel-banner' => VaultSection.items,
      _ => VaultSection.items,
    };
    if (screen == 'about') {
      settingsPage = SettingsPage.about;
    }
    if (screen == 'advanced') {
      settingsPage = SettingsPage.advanced;
    }
    if (screen == 'hardware-keys' ||
        screen == 'security' ||
        screen == 'security-v20' ||
        screen == 'recovery-key') {
      settingsPage = SettingsPage.security;
      refreshVaultSecurity();
      enforceSecureScreen();
      if (screen == 'security-v20') {
        settings.expiryReminders = true;
        settings.expiryLeadDays = 30;
      }
      if (screen == 'recovery-key') {
        openRecoveryKey();
        await generateRecoveryKey('preview');
      }
    }
    if (screen == 'appearance' ||
        screen == 'settings-icons' ||
        screen == 'v280-swipe-settings') {
      settingsPage = SettingsPage.general;
    }
    if (screen == 'autofill' ||
        screen == 'passkeys-settings' ||
        screen == 'v280-autofill') {
      settingsPage = SettingsPage.autofill;
    }
    if (screen == 'backup-kit' || screen == 'v280-backup-kit') {
      settingsPage = SettingsPage.backupKit;
    }
    if (screen == 'v280-import') {
      settingsPage = SettingsPage.importPasswords;
      importPane = ImportPane.preview;
      importPreviewSeeded = true;
      importPreview = const ImportPreviewView(
        source: 'bitwarden',
        toAdd: 12,
        duplicates: 3,
        skipped: 2,
        warnings: [],
        logins: 8,
        cards: 2,
        identities: 1,
        notes: 1,
      );
      importDuplicatePolicy = 'skip';
      importDetectedSource = 'bitwarden';
    }
    if (screen == 'desktop') {
      settingsPage = SettingsPage.desktop;
    }
    if (screen == 'browser-extension') {
      settingsPage = SettingsPage.browserExtension;
    }
    if (screen == 'passkeys') {
      chipCategory = 'passkey';
      enforceSecureScreen();
    }
    if (screen == 'sharing') {
      openSharing();
    }
    if (screen.startsWith('sync')) {
      settingsPage = SettingsPage.sync;
      folderSyncPreview = true;
      restoreFolderPreview = screen == 'sync-restore';
      folderStatus = switch (screen) {
        'sync-connected' => FolderSyncStatus.connected,
        'sync-syncing' => FolderSyncStatus.syncing,
        'sync-error' => FolderSyncStatus.error,
        'sync-conflict' => FolderSyncStatus.conflict,
        'sync-restore' => FolderSyncStatus.connected,
        _ => FolderSyncStatus.off,
      };
      cloudProvider =
          screen == 'sync' ||
              screen == 'sync-setup-solid' ||
              screen == 'sync-folder-setup'
          ? ''
          : screen == 'sync-failed'
          ? 'cloudfile'
          : 'webdav';
      cloudStatus = switch (screen) {
        'sync-conflict' => 'conflict',
        'sync-failed' => 'failed',
        'sync-connected' => 'connected',
        'sync-setup-solid' || 'sync-folder-setup' => 'not_configured',
        _ => cloudProvider.isEmpty ? 'not_configured' : 'synced',
      };
      cloudLastError = screen == 'sync-failed' ? 'sync_failed' : null;
      if (screen == 'sync-failed') {
        cloudFileName = 'keyvault.kvault';
      }
      cloudConflictCount = screen == 'sync-conflict' ? 1 : 0;
      cloudSetupPreview =
          screen == 'sync-setup-solid' || screen == 'sync-folder-setup';
      cloudSetupProvider = screen == 'sync-folder-setup'
          ? 'folder'
          : 'cloudfile';
      icloudSupported = false;
      autoSync = true;
      if (folderStatus != FolderSyncStatus.off) {
        folderName = 'Documents / Keyvault';
        settings.folderName = folderName;
        settings.autoSync = true;
      }
    }
    await _reload();
    if (screen == 'add') {
      adding = true;
      editing = false;
      openItemId = null;
      draftCategory = 'login';
      showGeneratorOptions = true;
      revealPassword = true;
      generatedDraft = generateUsingSettings();
    }
    if ((screen == 'detail' || screen == 'history') && items.isNotEmpty) {
      final withCode = items.where((row) => row.hasTotp);
      openItemId = (withCode.isEmpty ? items.last : withCode.last).id;
      _seedScreenshotHistory();
      await _reload();
    }
    if (screen == 'detail-v20' && items.isNotEmpty) {
      final visa = items.where(
        (row) => row.title == 'Visa' || row.title == '비자',
      );
      openItemId = visa.isEmpty ? items.first.id : visa.first.id;
      await _reload();
    }
    if (screen == 'travel-banner') {
      settings.travelMode = true;
      await _applyTravelMode();
      await _reload();
    }
    if (screen == 'import-sources' ||
        screen == 'import-unlock' ||
        screen == 'import-preview' ||
        screen == 'import-done') {
      settingsPage = SettingsPage.importPasswords;
      importPreviewSeeded = screen != 'import-unlock';
      if (screen == 'import-unlock') {
        importPane = ImportPane.unlock;
        importSource = 'enpass';
        importFileName = 'vault.enpassbackup';
        importSupportsKeyfile = true;
        importPreviewSeeded = false;
      }
      importPreview = const ImportPreviewView(
        source: 'chrome',
        toAdd: 12,
        duplicates: 3,
        skipped: 2,
        warnings: [],
        logins: 10,
        cards: 1,
        identities: 1,
        notes: 0,
      );
      importUpdateDuplicates = true;
      importDuplicatePolicy = 'replace';
      importDetectedSource = 'chrome';
      if (screen == 'import-preview') {
        importPane = ImportPane.preview;
      }
      if (screen == 'import-done') {
        importPane = ImportPane.done;
        importResult = const ImportResultView(
          added: 12,
          updated: 3,
          skipped: 2,
        );
        importFileDeleted = true;
      }
    }
    if (screen == 'fold-cover-2fa') {
      settings.coverTwoFactorGlance = true;
    }
    if (screen == 'generator') {
      section = VaultSection.audit;
      showingGenerator = true;
      generatedDraft = generateUsingSettings();
    }
    if (screen == 'items' ||
        screen == 'list' ||
        screen == 'list-custom-icon' ||
        screen == 'copy-toast' ||
        screen == 'detail' ||
        screen == 'edit-custom-icon' ||
        screen == 'edit-icon-menu') {
      settings.websiteIcons = true;
    }
    if ((screen == 'edit-custom-icon' || screen == 'edit-icon-menu') &&
        items.isNotEmpty) {
      final bank = items.where(
        (row) => row.title == 'Example Bank' || row.title == '예시 은행',
      );
      openItemId = bank.isEmpty ? items.first.id : bank.first.id;
      adding = true;
      editing = true;
      draftCategory = 'login';
    }
    if (screen == 'copy-toast') {
      copyKind = CopyKind.password;
      copyNotice++;
    }
    if (screen == 'v27-add') {
      adding = true;
      editing = false;
      openItemId = null;
      draftCategory = null;
    }
    if (screen == 'v27-switcher' ||
        screen == 'v27-custom' ||
        screen == 'v27-desktop' ||
        screen == 'v27-kit' ||
        screen == 'v27-kit-lock' ||
        screen == 'v27-add' ||
        screen == 'v27-settings-vaults' ||
        screen == 'v27-vaults-sheet') {
      if (screen == 'v27-settings-vaults' || screen == 'v27-vaults-sheet') {
        section = VaultSection.settings;
      }
      if (screen == 'v27-vaults-sheet') {
        settingsPage = SettingsPage.vaults;
      }
      selecting = screen == 'v27-desktop';
      if (screen == 'v27-desktop' && items.isNotEmpty) {
        selectedIds.add(items.first.id);
      }
      if (screen == 'v27-custom' || screen == 'v27-desktop') {
        final ssh = items.where(
          (row) => row.category == 'ssh' || row.category == 'api',
        );
        if (ssh.isNotEmpty) {
          openItemId = ssh.first.id;
        }
      }
      if (screen == 'v27-kit' || screen == 'v27-kit-lock') {
        settingsPage = SettingsPage.security;
        section = VaultSection.settings;
        openEmergencyKit();
        emergencyKitVerified = screen == 'v27-kit';
        if (screen != 'v27-kit') {
          emergencyPdfBytes = null;
        } else {
          emergencyPdfBytes = core.generateEmergencyKit(
            sessionId!,
            vaults.isEmpty ? 'Personal' : vaults.first.name,
            '2026-12-23',
            localeKo: settings.languageCode == 'ko',
            syncProvider: cloudProvider,
            syncLocation: folderName ?? '',
          );
        }
      }
    }
    if (screen == 'v271-trash') {
      section = VaultSection.browse;
      showingTrash = true;
    }
    if (screen == 'v271-duplicates') {
      section = VaultSection.audit;
      showingDuplicates = true;
    }
    if (screen == 'v271-conflicts') {
      section = VaultSection.settings;
      settingsPage = SettingsPage.sync;
      showingConflicts = true;
      cloudConflictCount = 1;
      cloudStatus = 'conflict';
    }
    if (screen == 'v271-wifi' || screen == 'v271-wifi-qr') {
      final wifi = items.where((row) => row.category == 'wifi');
      if (wifi.isNotEmpty) {
        openItemId = wifi.first.id;
      }
    }
    if (screen == 'v271-desktop') {
      section = VaultSection.audit;
    }
    _notify();
  }

  void _seedScreenshotItems() {
    final id = sessionId;
    if (id == null) {
      return;
    }
    final korean = settings.languageCode == 'ko';
    String saved(ItemInput input) => core.saveItem(id, input);
    final bank = saved(
      _login(
        title: korean ? '예시 은행' : 'Example Bank',
        username: 'ada@example.com',
        password: 'demo-bank-password',
        url: 'https://bank.example',
        notes: korean ? '예시 데이터' : 'Sample only',
        favorite: true,
        tags: ['work'],
        totp: 'JBSWY3DPEHPK3PXP',
      ),
    );
    try {
      core.setTravelSafe(id, bank, true);
    } catch (_) {}
    if (screenshotScreen == 'list-custom-icon' ||
        screenshotScreen == 'edit-custom-icon' ||
        screenshotScreen == 'edit-icon-menu') {
      try {
        final item = core.getItem(id, bank);
        core.saveItem(
          id,
          ItemInput(
            id: bank,
            category: item.category,
            favorite: item.favorite,
            auditExcluded: item.auditExcluded,
            tags: item.tags,
            expiresAt: item.expiresAt,
            travelSafe: item.travelSafe,
            customIcon: core.normalizeCustomIcon(kTestIconPng),
            customFields: item.customFields,
            fields: item.fields,
          ),
        );
      } catch (_) {}
    }
    saved(
      _login(
        title: korean ? '메일' : 'Mail',
        username: 'ada@example.com',
        password: 'demo-mail-password',
        url: 'https://mail.example',
        tags: ['personal'],
        favorite: true,
        totp: 'KRSXG5CTMVRXEZLU',
      ),
    );
    saved(
      _login(
        title: korean ? '업무 VPN' : 'Work VPN',
        username: 'ada',
        password: 'demo-vpn-password',
        url: 'https://vpn.example',
        notes: korean ? '일회용 코드 예시' : 'Sample one-time code',
        totp: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
        tags: ['work'],
      ),
    );
    final visa = saved(
      _item(
        category: 'card',
        favorite: false,
        tags: const [],
        expiresAt: '2027-01-01',
        travelSafe: true,
        fields: {
          'title': korean ? '비자' : 'Visa',
          'holder': 'Ada Lovelace',
          'number': '4111111111114242',
          'expiry': '12/30',
          'cvv': '123',
        },
      ),
    );
    saved(
      _item(
        category: 'identity',
        favorite: false,
        tags: const [],
        expiresAt: '2026-12-28',
        travelSafe: true,
        fields: {
          'title': korean ? '여권' : 'Passport',
          'first_name': 'Ada',
          'last_name': 'Lovelace',
          'email': 'ada@example.com',
        },
      ),
    );
    saved(
      _item(
        category: 'note',
        favorite: false,
        tags: const [],
        expiresAt: '2026-12-10',
        fields: {
          'title': korean ? '장보기' : 'Grocery list',
          'body': korean ? '우유, 쌀' : 'Milk, rice',
        },
      ),
    );
    try {
      core.addAttachment(id, visa, 'card-front.jpg', Uint8List(1260000));
      core.addAttachment(
        id,
        visa,
        'card-back.txt',
        Uint8List.fromList('Sample attachment'.codeUnits),
      );
    } catch (_) {}
    final locker = saved(
      _item(
        category: 'password',
        favorite: false,
        tags: const [],
        fields: {
          'title': korean ? '사물함' : 'Locker',
          'password': 'demo-locker-code-1',
        },
      ),
    );
    saved(
      _login(
        title: korean ? '체육관' : 'Gym',
        username: 'ada',
        password: 'password',
        tags: ['personal'],
      ),
    );
    saved(
      _login(
        title: korean ? '게시판' : 'Forum',
        username: 'ada',
        password: 'password',
      ),
    );
    core.setAuditExcluded(id, locker, true);
    if (screenshotScreen == null || !(screenshotScreen!.startsWith('v27'))) {
      return;
    }
    final ssh = saved(
      _item(
        category: 'ssh',
        favorite: false,
        tags: const ['dev'],
        fields: {
          'title': korean ? '배포 키' : 'Deploy key',
          'comment': 'ada@keyvault',
          'public_key': 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakePublicKeyForPreviewOnly0001 ada@keyvault',
          'private_key': '-----BEGIN OPENSSH PRIVATE KEY-----\nZmFrZQ==\n-----END OPENSSH PRIVATE KEY-----',
          'fingerprint': 'SHA256:FakeFingerprintForPreviewOnly000000000000',
        },
      ),
    );
    try {
      final item = core.getItem(id, ssh);
      core.saveItem(
        id,
        ItemInput(
          id: ssh,
          category: item.category,
          favorite: item.favorite,
          auditExcluded: item.auditExcluded,
          tags: item.tags,
          fields: item.fields,
          expiresAt: item.expiresAt,
          travelSafe: item.travelSafe,
          customIcon: item.customIcon,
          customFields: [
            CustomFieldValue(
              id: 'cf-note',
              label: korean ? '호스트' : 'Host',
              kind: 'text',
              value: 'git.example',
            ),
            CustomFieldValue(
              id: 'cf-hidden',
              label: korean ? '암호' : 'Passphrase',
              kind: 'hidden',
              value: 'demo-passphrase',
            ),
          ],
        ),
      );
    } catch (_) {}
    saved(
      _item(
        category: 'api',
        favorite: false,
        tags: const ['dev'],
        expiresAt: '2026-12-28',
        fields: {
          'title': korean ? '깃허브 토큰' : 'GitHub token',
          'provider': 'GitHub',
          'token': 'ghp_demo_token_value',
          'scopes': 'repo, read:org',
          'environment': 'production',
        },
      ),
    );
    if (screenshotScreen == null || !screenshotScreen!.startsWith('v271')) {
      return;
    }
    saved(
      _item(
        category: 'wifi',
        favorite: false,
        tags: const ['home'],
        fields: {
          'title': korean ? '집 Wi-Fi' : 'Home Wi-Fi',
          'ssid': 'Keyvault-Home',
          'password': 'correct-horse-battery',
          'security': 'WPA2/WPA3',
          'hidden': 'false',
          'notes': '',
        },
      ),
    );
    saved(
      _login(
        title: korean ? '메일 사본' : 'Mail copy',
        username: 'ada@example.com',
        password: 'another-secret',
        url: 'https://mail.example',
      ),
    );
    saved(
      _login(
        title: korean ? '메일' : 'Mail',
        username: 'ada@example.com',
        password: 'mail-secret',
        url: 'https://www.mail.example/login',
      ),
    );
    if (screenshotScreen == 'v271-trash') {
      for (final row in core.listItems(id)) {
        if (row.title == (korean ? '체육관' : 'Gym') ||
            row.title == (korean ? '게시판' : 'Forum')) {
          core.deleteItem(id, row.id);
        }
      }
    }
  }

  void _seedScreenshotHistory() {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    try {
      final item = core.getItem(id, itemId);
      String field(String key) {
        for (final value in item.fields) {
          if (value.key == key) {
            return value.value;
          }
        }
        return '';
      }

      for (final password in [
        'demo-vpn-password-2',
        'demo-vpn-password-3',
        'demo-vpn-password',
      ]) {
        core.saveItem(
          id,
          ItemInput(
            id: itemId,
            category: item.category,
            favorite: item.favorite,
            auditExcluded: item.auditExcluded,
            tags: item.tags,
            expiresAt: item.expiresAt,
            travelSafe: item.travelSafe,
            customIcon: item.customIcon,
            customFields: item.customFields,
            fields: [
              for (final value in item.fields)
                FieldValue(
                  key: value.key,
                  value: value.key == 'password' ? password : value.value,
                  sensitive: value.sensitive,
                ),
              if (item.fields.every((value) => value.key != 'username'))
                FieldValue(
                  key: 'username',
                  value: field('username'),
                  sensitive: false,
                ),
            ],
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _applyTravelMode() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    core.setTravelMode(id, settings.travelMode);
  }

  ExpiryStatus? expiryStatusOf(String expiresAt) {
    try {
      return core.expiryStatus(expiresAt, _nowMs);
    } catch (_) {
      return null;
    }
  }

  Future<void> setExpiryReminders({
    required bool enabled,
    required String title,
    required String body,
  }) async {
    if (enabled) {
      final granted = await requestExpiryPermission();
      if (!granted) {
        settings.expiryReminders = false;
        await settings.save();
        _notify();
        return;
      }
    }
    settings.expiryReminders = enabled;
    await settings.save();
    await _syncReminderSchedule(title: title, body: body);
    _notify();
  }

  Future<void> setExpiryLeadDays(int days) async {
    settings.expiryLeadDays = days;
    await settings.save();
    await _reload();
    _notify();
  }

  Future<void> _syncReminderSchedule({
    required String title,
    required String body,
  }) async {
    await scheduleExpiryReminders(
      enabled: settings.expiryReminders,
      notify: settings.expiryReminders && expiringRows.isNotEmpty,
      title: title,
      body: body,
    );
  }

  Future<void> setTravelModeEnabled({
    required bool enabled,
    required String title,
    required String reason,
    required String cancel,
    required Future<String?> Function(String? errorToken) askPassword,
  }) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    if (!enabled) {
      final ok = await confirmSharing(
        title: title,
        reason: reason,
        cancel: cancel,
        askPassword: askPassword,
      );
      if (!ok) {
        return;
      }
    }
    settings.travelMode = enabled;
    await settings.save();
    core.setTravelMode(id, enabled);
    if (openItemId != null) {
      try {
        core.getItem(id, openItemId!);
      } catch (_) {
        openItemId = null;
      }
    }
    await _reload();
    _notify();
    await _syncAfterWrite();
  }

  Future<void> toggleOpenTravelSafe(bool value) async {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    core.setTravelSafe(id, itemId, value);
    await _reload();
    _notify();
    await _syncAfterWrite();
  }

  Future<void> attachToOpenItem(String filename, Uint8List bytes) async {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    try {
      core.addAttachment(id, itemId, filename, bytes);
      await _reload();
      errorToken = null;
      await _syncAfterWrite();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  Future<void> deleteOpenAttachment(String attachmentId) async {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return;
    }
    core.deleteAttachment(id, itemId, attachmentId);
    await _reload();
    _notify();
    await _syncAfterWrite();
  }

  Uint8List? readOpenAttachment(String attachmentId) {
    final id = sessionId;
    final itemId = openItemId;
    if (id == null || itemId == null) {
      return null;
    }
    try {
      return core.readAttachment(id, itemId, attachmentId);
    } catch (error) {
      errorToken = errorTokenOf(error);
      return null;
    }
  }

  int get _nowMs => DateTime.now().millisecondsSinceEpoch;

  Future<void> _reload() async {
    final id = sessionId;
    if (id == null) {
      items = [];
      return;
    }
    items = core.listItemsSmart(id, smart: smartFilter, nowMs: _nowMs);
    refreshVaults();
    try {
      passkeys = core.listAllPasskeys(id);
    } catch (_) {
      passkeys = [];
    }
    _publishPasskeys();
    _applyQuery();
    audit = core.auditCounts(id, _nowMs, settings.auditMaxAgeDays);
    expiringRows = core.expiringItems(id, _nowMs, settings.expiryLeadDays);
    audit = AuditCounts(
      weak: audit.weak,
      reused: audit.reused,
      old: audit.old,
      totp: audit.totp,
      excluded: audit.excluded,
      expiring: expiringRows.length,
    );
    attachmentUsage = core.attachmentUsage(id);
    try {
      trashItems = core.listTrash(id, _nowMs);
    } catch (_) {
      trashItems = [];
    }
    try {
      duplicateGroups = core.findDuplicates(id);
    } catch (_) {
      duplicateGroups = [];
    }
    try {
      syncConflicts = core.listSyncConflicts(id);
    } catch (_) {
      syncConflicts = [];
    }
    final weak = core.auditItems(id, 'weak', _nowMs, settings.auditMaxAgeDays);
    final reused = core.auditItems(
      id,
      'identical',
      _nowMs,
      settings.auditMaxAgeDays,
    );
    weakIds = {for (final row in weak) row.id};
    reusedIds = {for (final row in reused) row.id};
    reusedWith = {};
    for (final row in reused) {
      final other = reused.where((item) => item.id != row.id);
      if (other.isNotEmpty) {
        reusedWith[row.id] = other.first.title;
      }
    }
    if (auditKind != null && countedAudits.contains(auditKind)) {
      auditRows = core.auditItems(
        id,
        auditKind!,
        _nowMs,
        settings.auditMaxAgeDays,
      );
    }
  }

  void refreshVaults() {
    try {
      vaults = core.listVaults(vaultPath);
    } catch (_) {}
  }

  /// Live count for the active vault. Other vaults use their own known count.
  /// Locked vaults with an unknown count return null so the UI hides the number.
  int? switcherItemCount(VaultInfo? vault) {
    if (vault == null) {
      return items.length;
    }
    final active = activeVault;
    if (active != null && vault.id == active.id) {
      return items.length;
    }
    if (vault.unlocked || vault.countKnown) {
      return vault.itemCount;
    }
    return null;
  }

  VaultInfo? get activeVault {
    if (vaults.isEmpty) {
      return null;
    }
    return vaults.cast<VaultInfo?>().firstWhere(
      (vault) =>
          vault!.path == vaultPath ||
          vault.unlocked && vault.sessionId == sessionId,
      orElse: () => vaults.first,
    );
  }

  Future<void> createNamedVault({
    required String name,
    required String password,
    String icon = 'lock',
    String color = '#14808D',
  }) async {
    await _run(() async {
      final info = await core.createExtraVault(
        vaultPath,
        name,
        password,
        icon,
        color,
        localeKo: settings.languageCode == 'ko',
      );
      sessionId = info.sessionId;
      vaultPath = core.vaultPathForId(
        vaultPath,
        core.activeVault(vaultPath).id,
      );
      refreshVaults();
      await _reload();
    });
  }

  Future<void> switchToVault(String id, {String? password}) async {
    final match = vaults.where((vault) => vault.id == id);
    if (match.isEmpty) {
      return;
    }
    final vault = match.first;
    if (vault.unlocked && vault.sessionId != BigInt.zero) {
      sessionId = vault.sessionId;
      vaultPath = vault.path;
      core.setActiveSession(vault.sessionId);
      core.switchActiveVault(vaultPath, id);
      await _reload();
      listEntranceEpoch++;
      _notify();
      return;
    }
    if (password == null || password.isEmpty) {
      pendingUnlockVaultId = id;
      _notify();
      return;
    }
    await _run(() async {
      final info = await core.unlockVault(vault.path, password);
      sessionId = info.sessionId;
      vaultPath = vault.path;
      core.setActiveSession(info.sessionId);
      core.switchActiveVault(vault.path, id);
      pendingUnlockVaultId = null;
      phase = VaultPhase.ready;
      await _reload();
      listEntranceEpoch++;
    });
  }

  void renameVaultEntry(String id, String name) {
    try {
      final current = vaults.firstWhere((vault) => vault.id == id);
      core.renameVault(vaultPath, id, name, current.icon, current.color);
      refreshVaults();
      _notify();
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
    }
  }

  void deleteVaultEntry(String id, String confirm) {
    try {
      core.deleteVault(vaultPath, id, confirm);
      refreshVaults();
      _notify();
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
    }
  }

  Future<void> transferOpenItem(
    String targetVaultId, {
    required bool copy,
  }) async {
    final from = sessionId;
    final itemId = openItemId;
    if (from == null || itemId == null) {
      return;
    }
    final target = vaults.where((vault) => vault.id == targetVaultId);
    if (target.isEmpty) {
      return;
    }
    if (!target.first.unlocked) {
      pendingUnlockVaultId = targetVaultId;
      _notify();
      return;
    }
    await _run(() async {
      core.transferItem(from, target.first.sessionId, itemId, copy: copy);
      if (!copy) {
        openItemId = null;
      }
      await _reload();
    });
  }

  void toggleSelecting([bool? value]) {
    selecting = value ?? !selecting;
    if (!selecting) {
      selectedIds.clear();
    }
    _notify();
  }

  /// Long-press starts selection with [id] already selected.
  void beginSelecting(String id) {
    selecting = true;
    selectedIds.add(id);
    _notify();
  }

  void toggleSelected(String id) {
    if (!selecting) {
      beginSelecting(id);
      return;
    }
    if (!selectedIds.add(id)) {
      selectedIds.remove(id);
    }
    if (selectedIds.isEmpty) {
      selecting = false;
    }
    _notify();
  }

  Future<void> bulkAddTag(String tag) async {
    final id = sessionId;
    if (id == null || tag.trim().isEmpty) {
      return;
    }
    await _run(() async {
      for (final itemId in selectedIds) {
        final item = core.getItem(id, itemId);
        final tags = {...item.tags, tag.trim()}.toList();
        core.saveItem(
          id,
          ItemInput(
            id: item.id,
            category: item.category,
            favorite: item.favorite,
            auditExcluded: item.auditExcluded,
            tags: tags,
            fields: item.fields,
            expiresAt: item.expiresAt,
            travelSafe: item.travelSafe,
            customIcon: item.customIcon,
            customFields: item.customFields,
          ),
        );
      }
      selectedIds.clear();
      selecting = false;
      await _reload();
    });
  }

  Future<void> bulkFavorite() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      for (final itemId in selectedIds.toList()) {
        core.setFavorite(id, itemId, true);
      }
      selectedIds.clear();
      selecting = false;
      await _reload();
    });
  }

  Future<void> bulkTravelSafe() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      for (final itemId in selectedIds) {
        final item = core.getItem(id, itemId);
        core.setTravelSafe(id, itemId, !item.travelSafe);
      }
      selectedIds.clear();
      selecting = false;
      await _reload();
    });
  }

  Future<void> bulkDelete() async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      for (final itemId in selectedIds.toList()) {
        core.deleteItem(id, itemId);
      }
      selectedIds.clear();
      selecting = false;
      openItemId = null;
      await _reload();
    });
  }

  Future<void> bulkMoveToVault(String targetVaultId) async {
    final from = sessionId;
    if (from == null) {
      return;
    }
    final target = vaults.where((vault) => vault.id == targetVaultId);
    if (target.isEmpty || !target.first.unlocked) {
      pendingUnlockVaultId = targetVaultId;
      _notify();
      return;
    }
    await _run(() async {
      for (final itemId in selectedIds.toList()) {
        core.transferItem(from, target.first.sessionId, itemId, copy: false);
      }
      selectedIds.clear();
      selecting = false;
      await _reload();
    });
  }

  void setSmartFilter(String? filter) {
    smartFilter = filter;
    chipCategory = null;
    _reload();
    _notify();
  }

  void openEmergencyKit() {
    emergencyKitOpen = true;
    emergencyKitVerified = false;
    emergencyPdfBytes = null;
    enforceSecureScreen();
    _notify();
  }

  Future<void> verifyEmergencyKit(String password) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async {
      await core.confirmMasterPassword(id, password);
      emergencyKitVerified = true;
      final name = activeVault?.name ?? 'Personal';
      final created = DateTime.now().toIso8601String().split('T').first;
      emergencyPdfBytes = core.generateEmergencyKit(
        id,
        name,
        created,
        localeKo: settings.languageCode == 'ko',
        syncProvider: cloudProvider.isEmpty ? '' : cloudProvider,
        syncLocation: folderName ?? settings.folderName ?? '',
      );
    });
  }

  void closeEmergencyKit() {
    emergencyKitOpen = false;
    emergencyKitVerified = false;
    emergencyPdfBytes = null;
    restoreSecureScreen();
    _notify();
  }

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    errorToken = null;
    _notify();
    try {
      await action();
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
      HapticFeedback.mediumImpact();
    } finally {
      busy = false;
      _notify();
    }
  }
}

ItemInput _login({
  required String title,
  required String username,
  required String password,
  String url = '',
  String notes = '',
  String? totp,
  bool favorite = false,
  List<String> tags = const [],
}) {
  return _item(
    category: 'login',
    favorite: favorite,
    tags: tags,
    fields: {
      'title': title,
      'username': username,
      'password': password,
      'url': url,
      'notes': notes,
      'totp': totp ?? '',
    },
  );
}

ItemInput _item({
  required String category,
  required bool favorite,
  required List<String> tags,
  required Map<String, String> fields,
  String? expiresAt,
  bool travelSafe = false,
  Uint8List? customIcon,
}) {
  return ItemInput(
    category: category,
    favorite: favorite,
    auditExcluded: false,
    tags: tags,
    expiresAt: expiresAt,
    travelSafe: travelSafe,
    customIcon: customIcon,
    customFields: const [],
    fields: [
      for (final entry in fields.entries)
        FieldValue(key: entry.key, value: entry.value, sensitive: false),
    ],
  );
}

String errorTokenOf(Object error) => errorToken(error);

String fieldValue(ItemDetail item, String key) {
  for (final field in item.fields) {
    if (field.key == key) {
      return field.value;
    }
  }
  return '';
}
