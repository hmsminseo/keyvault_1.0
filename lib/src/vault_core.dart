import 'dart:typed_data';

import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/rust/api/vault.dart' as rust;

/// The Dart view of the Rust core. Widget tests use a fake.
abstract class VaultCore {
  int get minMasterLength;

  int passwordStrength(String password);

  int passwordStrengthFor(String password, List<String> hints);

  Future<int> breachCount(String password);

  Future<List<String>> breachedItemTitles(BigInt sessionId);

  Future<rust.SessionInfo> createVault(String path, String password);

  Future<rust.SessionInfo> unlockVault(String path, String password);

  Future<rust.SessionInfo> unlockVaultWithHardware(
    String path,
    String password,
    Uint8List credentialId,
    Uint8List hmacSecret,
  );

  Future<void> enrollHardwareKey(
    BigInt sessionId,
    String password,
    String nickname,
    String transport,
    Uint8List credentialId,
    Uint8List salt,
    Uint8List hmacSecret,
  );

  Future<void> removeHardwareKey(
    BigInt sessionId,
    String password,
    String slotId,
  );

  Future<void> setHardwareRequired(
    BigInt sessionId,
    String password,
    bool required,
  );

  void rememberHardwareSecret(
    BigInt sessionId,
    Uint8List credentialId,
    Uint8List hmacSecret,
  );

  Uint8List hardwareCtapStart(
    String kind,
    Uint8List credentialId,
    Uint8List salt,
  );

  Uint8List hardwareCtapSalt();

  rust.CtapStepView hardwareCtapFeed(Uint8List response, String pin);

  Future<void> confirmMasterPassword(BigInt sessionId, String password);

  Future<rust.SessionInfo> unlockWithKey(String path, Uint8List vaultKey);

  void lock(BigInt sessionId);

  Uint8List copyVaultKey(BigInt sessionId);

  Future<void> changeMasterPassword(
    BigInt sessionId,
    String currentPassword,
    String newPassword,
  );

  Future<void> resetMasterPassword(BigInt sessionId, String newPassword);

  List<rust.ItemSummary> listItems(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
  });

  List<String> listTags(BigInt sessionId);

  List<rust.FieldValue> fieldTemplate(String category);

  rust.ItemDetail getItem(BigInt sessionId, String id);

  String readSecret(BigInt sessionId, String id, String key);

  String saveItem(BigInt sessionId, rust.ItemInput input);

  void setFavorite(BigInt sessionId, String id, bool favorite);

  void setAuditExcluded(BigInt sessionId, String id, bool excluded);

  void deleteItem(BigInt sessionId, String id);

  rust.AuditCounts auditCounts(BigInt sessionId, int nowMs, int maxAgeDays);

  List<rust.ItemSummary> auditItems(
    BigInt sessionId,
    String kind,
    int nowMs,
    int maxAgeDays,
  );

  String generatePassword(rust.PasswordRequest request);

  String generatePassphrase(int words, String separator);

  rust.TotpView totpNow(String secret, int unixSeconds);

  void exportVault(BigInt sessionId, String dest);

  void importVault(String src, String dest, String password);

  /// Verifies [password] against the backup, then atomically replaces [dest].
  void restoreBackup(String src, String dest, String password);

  void exportKvbackup(BigInt sessionId, String dest, String password);

  void restoreKvbackup(
    String src,
    String dest,
    String backupPassword,
    String masterPassword,
  );

  bool looksLikeKvbackup(Uint8List bytes);

  rust.SharingKeyView sharingKey(BigInt sessionId);

  List<rust.ContactSummary> listSharingContacts(BigInt sessionId);

  String addSharingContact(BigInt sessionId, String name, Uint8List bytes);

  void setContactVerified(BigInt sessionId, String contactId, bool verified);

  rust.SharePackage sealItemForContact(
    BigInt sessionId,
    String itemId,
    String contactId,
    bool omitTotp,
  );

  rust.SharePreview previewSharedItem(BigInt sessionId, Uint8List bytes);

  String importSharedItem(BigInt sessionId, Uint8List bytes);

  List<rust.PasswordHistoryEntry> passwordHistory(BigInt sessionId, String id);

  void restorePasswordHistory(BigInt sessionId, String id, int index);

  void clearPasswordHistory(BigInt sessionId, String id);

  rust.ImportInspectResult inspectImportFile(String source, Uint8List bytes);

  rust.ImportPreviewView previewImport(
    BigInt sessionId,
    String source,
    Uint8List bytes,
  );

  rust.ImportPreviewView previewImportWithPassword(
    BigInt sessionId,
    String source,
    Uint8List bytes,
    String password,
    Uint8List keyfileBytes,
  );

  rust.ImportResultView commitImport(BigInt sessionId, bool updateDuplicates);

  rust.ImportResultView commitImportPolicy(BigInt sessionId, String policy);

  String detectImportFormat(Uint8List bytes, String filename);

  bool deleteExportFile(String path);

  bool travelModeEnabled(BigInt sessionId);

  void setTravelMode(BigInt sessionId, bool enabled);

  void setTravelSafe(BigInt sessionId, String id, bool travelSafe);

  List<rust.ItemSummary> expiringItems(
    BigInt sessionId,
    int nowMs,
    int leadDays,
  );

  rust.ExpiryStatus expiryStatus(String expiresAt, int nowMs);

  rust.AttachmentUsage attachmentUsage(BigInt sessionId);

  rust.AttachmentInfo addAttachment(
    BigInt sessionId,
    String itemId,
    String filename,
    Uint8List bytes,
  );

  void deleteAttachment(BigInt sessionId, String itemId, String attachmentId);

  Uint8List readAttachment(
    BigInt sessionId,
    String itemId,
    String attachmentId,
  );

  List<String> liveAttachmentIds(BigInt sessionId);

  void copyAttachments(BigInt sessionId, String destVault);

  Uint8List buildSyncManifest(BigInt sessionId, int nowMs);

  String? iconBareHost(String url);

  Future<Uint8List?> websiteIcon({
    required String url,
    required String cacheDir,
    required bool allowNetwork,
  });

  void clearIconCache(String cacheDir);

  Future<rust.SessionInfo> unlockVaultWithRecovery(
    String path,
    String recoveryKey,
  );

  VaultSecurityInfo vaultSecurity(BigInt sessionId);

  VaultSecurityInfo inspectVaultSecurity(String path);

  Future<RecoveryKeyReveal> generateRecoveryKey(
    BigInt sessionId,
    String password,
  );

  Future<void> upgradeVaultKdf(
    BigInt sessionId,
    String password,
    String preset,
  );

  Future<int> benchmarkKdf(String preset);

  RecoveryKeyReveal encodeRecoveryQr(String grouped);

  Uint8List normalizeCustomIcon(Uint8List bytes);

  List<PasskeyInfo> listAllPasskeys(BigInt sessionId);

  List<PasskeyInfo> listPasskeysForRp(BigInt sessionId, String rpId);

  List<PasskeyInfo> listPasskeysForItem(BigInt sessionId, String itemId);

  String createPasskey(
    BigInt sessionId,
    String requestJson,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  });

  String getPasskeyAssertion(
    BigInt sessionId,
    String requestJson,
    String credentialId,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  });

  void deletePasskey(BigInt sessionId, String credentialId);

  void linkPasskeyToItem(
    BigInt sessionId,
    String credentialId,
    String? itemId,
  );

  String cloudStatusJson(BigInt sessionId);

  void cloudSaveConfigJson(BigInt sessionId, String json);

  String cloudOauthStart(BigInt sessionId, String provider);

  Future<void> cloudOauthFinish(BigInt sessionId, String code);

  String cloudRefreshToken(BigInt sessionId);

  Future<void> cloudTestConnection(BigInt sessionId);

  Future<String> cloudSyncNow(BigInt sessionId, int nowMs);

  void cloudDisconnect(BigInt sessionId);

  Uint8List cloudMergeRemoteBytes(BigInt sessionId, Uint8List remote, int nowMs);

  Uint8List cloudReadMergedBytes(BigInt sessionId);

  bool icloudSyncSupported();

  List<rust.VaultInfo> migrateVaults(String path, {bool localeKo = false});

  List<rust.VaultInfo> listVaults(String path);

  rust.VaultInfo activeVault(String path);

  Future<rust.SessionInfo> createExtraVault(
    String path,
    String name,
    String password,
    String icon,
    String color, {
    bool localeKo = false,
  });

  rust.VaultInfo renameVault(
    String path,
    String id,
    String name,
    String icon,
    String color,
  );

  void deleteVault(String path, String id, String confirm);

  rust.VaultInfo switchActiveVault(String path, String id);

  void setActiveSession(BigInt sessionId);

  String transferItem(
    BigInt fromSession,
    BigInt toSession,
    String itemId, {
    required bool copy,
  });

  List<rust.ItemSummary> listItemsSmart(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
    String? smart,
    int nowMs = 0,
  });

  rust.SshKeyView generateSshEd25519(String comment);

  Uint8List generateEmergencyKit(
    BigInt sessionId,
    String vaultName,
    String created, {
    bool localeKo = false,
    String syncProvider = '',
    String syncLocation = '',
  });

  String vaultPathForId(String path, String id);

  rust.OtpAuthView parseOtpauthUri(String uri);

  rust.QrView wifiItemQr(BigInt sessionId, String id);

  List<rust.TrashItem> listTrash(BigInt sessionId, int nowMs);

  void restoreItem(BigInt sessionId, String id);

  void purgeItem(BigInt sessionId, String id);

  int emptyTrash(BigInt sessionId);

  List<rust.DuplicateGroupView> findDuplicates(BigInt sessionId);

  String mergeDuplicates(BigInt sessionId, List<String> ids);

  List<rust.ConflictView> listSyncConflicts(BigInt sessionId);

  void resolveSyncConflict(BigInt sessionId, String id, String choice);
}

class PasskeyInfo {
  const PasskeyInfo({
    required this.credentialId,
    required this.rpId,
    required this.rpName,
    required this.userName,
    required this.userDisplayName,
    required this.algorithm,
    required this.signCount,
    required this.discoverable,
    required this.backupEligible,
    required this.backupState,
    required this.createdAt,
    this.lastUsedAt,
    this.linkedItemId,
  });

  final String credentialId;
  final String rpId;
  final String rpName;
  final String userName;
  final String userDisplayName;
  final String algorithm;
  final int signCount;
  final bool discoverable;
  final bool backupEligible;
  final bool backupState;
  final int createdAt;
  final int? lastUsedAt;
  final String? linkedItemId;

  PasskeyInfo copyWith({String? linkedItemId, bool clearLink = false}) {
    return PasskeyInfo(
      credentialId: credentialId,
      rpId: rpId,
      rpName: rpName,
      userName: userName,
      userDisplayName: userDisplayName,
      algorithm: algorithm,
      signCount: signCount,
      discoverable: discoverable,
      backupEligible: backupEligible,
      backupState: backupState,
      createdAt: createdAt,
      lastUsedAt: lastUsedAt,
      linkedItemId: clearLink ? null : (linkedItemId ?? this.linkedItemId),
    );
  }
}

class VaultSecurityInfo {
  const VaultSecurityInfo({
    required this.formatV2,
    required this.kdfMKib,
    required this.kdfT,
    required this.kdfP,
    required this.kdfPreset,
    required this.hasRecoveryKey,
    this.hardwareRequired = false,
    this.hardwareKeys = const [],
  });

  final bool formatV2;
  final int kdfMKib;
  final int kdfT;
  final int kdfP;
  final String kdfPreset;
  final bool hasRecoveryKey;
  final bool hardwareRequired;
  final List<HardwareKeyInfo> hardwareKeys;
}

class HardwareKeyInfo {
  const HardwareKeyInfo({
    required this.id,
    required this.nickname,
    required this.transport,
    required this.createdAt,
    required this.credentialId,
    required this.salt,
  });

  final String id;
  final String nickname;
  final String transport;
  final int createdAt;
  final Uint8List credentialId;
  final Uint8List salt;
}

class RecoveryKeyReveal {
  const RecoveryKeyReveal({
    required this.grouped,
    required this.qrSize,
    required this.qrDark,
  });

  final String grouped;
  final int qrSize;
  final List<bool> qrDark;
}

class RustVaultCore implements VaultCore {
  @override
  int get minMasterLength => rust.minimumMasterLength();

  @override
  int passwordStrength(String password) =>
      rust.passwordStrength(password: password);

  @override
  int passwordStrengthFor(String password, List<String> hints) =>
      rust.passwordStrengthFor(password: password, hints: hints);

  @override
  Future<int> breachCount(String password) =>
      rust.breachCount(password: password);

  @override
  Future<List<String>> breachedItemTitles(BigInt sessionId) =>
      rust.breachedItemTitles(sessionId: sessionId);

  @override
  Future<rust.SessionInfo> createVault(String path, String password) {
    return rust.createVault(path: path, password: password);
  }

  @override
  Future<rust.SessionInfo> unlockVault(String path, String password) async {
    final clock = await AttemptSample.now();
    return rust.unlockVault(
      path: path,
      password: password,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<void> confirmMasterPassword(BigInt sessionId, String password) async {
    final clock = await AttemptSample.now();
    return rust.confirmMasterPassword(
      sessionId: sessionId,
      password: password,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<rust.SessionInfo> unlockWithKey(String path, Uint8List vaultKey) {
    return rust.unlockWithKey(path: path, vaultKey: vaultKey);
  }

  @override
  void lock(BigInt sessionId) => rust.lockVault(sessionId: sessionId);

  @override
  Uint8List copyVaultKey(BigInt sessionId) =>
      rust.copyVaultKey(sessionId: sessionId);

  @override
  Future<void> changeMasterPassword(
    BigInt sessionId,
    String currentPassword,
    String newPassword,
  ) async {
    final clock = await AttemptSample.now();
    return rust.changeMasterPassword(
      sessionId: sessionId,
      currentPassword: currentPassword,
      newPassword: newPassword,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<void> resetMasterPassword(BigInt sessionId, String newPassword) {
    return rust.resetMasterPassword(
      sessionId: sessionId,
      newPassword: newPassword,
    );
  }

  @override
  List<rust.ItemSummary> listItems(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
  }) {
    return rust.listItems(
      sessionId: sessionId,
      query: query,
      favoritesOnly: favoritesOnly,
      category: category,
      tag: tag,
    );
  }

  @override
  List<String> listTags(BigInt sessionId) =>
      rust.listTags(sessionId: sessionId);

  @override
  List<rust.FieldValue> fieldTemplate(String category) {
    return rust.fieldTemplate(category: category);
  }

  @override
  rust.ItemDetail getItem(BigInt sessionId, String id) {
    return rust.getItem(sessionId: sessionId, id: id);
  }

  @override
  String readSecret(BigInt sessionId, String id, String key) {
    return rust.readSecret(sessionId: sessionId, id: id, key: key);
  }

  @override
  String saveItem(BigInt sessionId, rust.ItemInput input) {
    return rust.saveItem(sessionId: sessionId, input: input);
  }

  @override
  void setFavorite(BigInt sessionId, String id, bool favorite) {
    rust.setFavorite(sessionId: sessionId, id: id, favorite: favorite);
  }

  @override
  void setAuditExcluded(BigInt sessionId, String id, bool excluded) {
    rust.setAuditExcluded(sessionId: sessionId, id: id, excluded: excluded);
  }

  @override
  void deleteItem(BigInt sessionId, String id) {
    rust.deleteItem(sessionId: sessionId, id: id);
  }

  @override
  rust.AuditCounts auditCounts(BigInt sessionId, int nowMs, int maxAgeDays) {
    return rust.auditCounts(
      sessionId: sessionId,
      nowMs: nowMs,
      maxAgeDays: maxAgeDays,
    );
  }

  @override
  List<rust.ItemSummary> auditItems(
    BigInt sessionId,
    String kind,
    int nowMs,
    int maxAgeDays,
  ) {
    return rust.auditItems(
      sessionId: sessionId,
      kind: kind,
      nowMs: nowMs,
      maxAgeDays: maxAgeDays,
    );
  }

  @override
  String generatePassword(rust.PasswordRequest request) {
    return rust.generatePassword(request: request);
  }

  @override
  String generatePassphrase(int words, String separator) {
    return rust.generatePassphrase(words: words, separator: separator);
  }

  @override
  rust.TotpView totpNow(String secret, int unixSeconds) {
    return rust.totpNow(secret: secret, unixSeconds: unixSeconds);
  }

  @override
  void exportVault(BigInt sessionId, String dest) {
    rust.exportVault(sessionId: sessionId, dest: dest);
  }

  @override
  void importVault(String src, String dest, String password) {
    rust.importVault(src: src, dest: dest, password: password);
  }

  @override
  void restoreBackup(String src, String dest, String password) {
    rust.restoreBackup(src: src, dest: dest, password: password);
  }

  @override
  void exportKvbackup(BigInt sessionId, String dest, String password) {
    rust.exportKvbackup(sessionId: sessionId, dest: dest, password: password);
  }

  @override
  void restoreKvbackup(
    String src,
    String dest,
    String backupPassword,
    String masterPassword,
  ) {
    rust.restoreKvbackup(
      src: src,
      dest: dest,
      backupPassword: backupPassword,
      masterPassword: masterPassword,
    );
  }

  @override
  bool looksLikeKvbackup(Uint8List bytes) => rust.looksLikeKvbackup(bytes: bytes);

  @override
  rust.SharingKeyView sharingKey(BigInt sessionId) =>
      rust.sharingKey(sessionId: sessionId);

  @override
  List<rust.ContactSummary> listSharingContacts(BigInt sessionId) =>
      rust.listSharingContacts(sessionId: sessionId);

  @override
  String addSharingContact(BigInt sessionId, String name, Uint8List bytes) =>
      rust.addSharingContact(sessionId: sessionId, name: name, bytes: bytes);

  @override
  void setContactVerified(BigInt sessionId, String contactId, bool verified) {
    rust.setContactVerified(
      sessionId: sessionId,
      contactId: contactId,
      verified: verified,
    );
  }

  @override
  rust.SharePackage sealItemForContact(
    BigInt sessionId,
    String itemId,
    String contactId,
    bool omitTotp,
  ) => rust.sealItemForContact(
    sessionId: sessionId,
    itemId: itemId,
    contactId: contactId,
    omitTotp: omitTotp,
  );

  @override
  rust.SharePreview previewSharedItem(BigInt sessionId, Uint8List bytes) =>
      rust.previewSharedItem(sessionId: sessionId, bytes: bytes);

  @override
  String importSharedItem(BigInt sessionId, Uint8List bytes) =>
      rust.importSharedItem(sessionId: sessionId, bytes: bytes);

  @override
  List<rust.PasswordHistoryEntry> passwordHistory(
    BigInt sessionId,
    String id,
  ) => rust.passwordHistory(sessionId: sessionId, id: id);

  @override
  void restorePasswordHistory(BigInt sessionId, String id, int index) {
    rust.restorePasswordHistory(sessionId: sessionId, id: id, index: index);
  }

  @override
  void clearPasswordHistory(BigInt sessionId, String id) {
    rust.clearPasswordHistory(sessionId: sessionId, id: id);
  }

  @override
  rust.ImportInspectResult inspectImportFile(String source, Uint8List bytes) =>
      rust.inspectImportFile(source: source, bytes: bytes);

  @override
  rust.ImportPreviewView previewImport(
    BigInt sessionId,
    String source,
    Uint8List bytes,
  ) => rust.previewImport(sessionId: sessionId, source: source, bytes: bytes);

  @override
  rust.ImportPreviewView previewImportWithPassword(
    BigInt sessionId,
    String source,
    Uint8List bytes,
    String password,
    Uint8List keyfileBytes,
  ) => rust.previewImportWithPassword(
    sessionId: sessionId,
    source: source,
    bytes: bytes,
    password: password,
    keyfileBytes: keyfileBytes,
  );

  @override
  rust.ImportResultView commitImport(BigInt sessionId, bool updateDuplicates) =>
      rust.commitImport(
        sessionId: sessionId,
        updateDuplicates: updateDuplicates,
      );

  @override
  rust.ImportResultView commitImportPolicy(BigInt sessionId, String policy) =>
      rust.commitImportPolicy(sessionId: sessionId, policy: policy);

  @override
  String detectImportFormat(Uint8List bytes, String filename) =>
      rust.detectImportFormat(bytes: bytes, filename: filename);

  @override
  bool deleteExportFile(String path) => rust.deleteExportFile(path: path);

  @override
  bool travelModeEnabled(BigInt sessionId) =>
      rust.travelModeEnabled(sessionId: sessionId);

  @override
  void setTravelMode(BigInt sessionId, bool enabled) {
    rust.setTravelMode(sessionId: sessionId, enabled: enabled);
  }

  @override
  void setTravelSafe(BigInt sessionId, String id, bool travelSafe) {
    rust.setTravelSafe(sessionId: sessionId, id: id, travelSafe: travelSafe);
  }

  @override
  List<rust.ItemSummary> expiringItems(
    BigInt sessionId,
    int nowMs,
    int leadDays,
  ) {
    return rust.expiringItems(
      sessionId: sessionId,
      nowMs: nowMs,
      leadDays: leadDays,
    );
  }

  @override
  rust.ExpiryStatus expiryStatus(String expiresAt, int nowMs) {
    return rust.expiryStatus(expiresAt: expiresAt, nowMs: nowMs);
  }

  @override
  rust.AttachmentUsage attachmentUsage(BigInt sessionId) {
    return rust.attachmentUsage(sessionId: sessionId);
  }

  @override
  rust.AttachmentInfo addAttachment(
    BigInt sessionId,
    String itemId,
    String filename,
    Uint8List bytes,
  ) {
    return rust.addAttachment(
      sessionId: sessionId,
      itemId: itemId,
      filename: filename,
      bytes: bytes,
    );
  }

  @override
  void deleteAttachment(BigInt sessionId, String itemId, String attachmentId) {
    rust.deleteAttachment(
      sessionId: sessionId,
      itemId: itemId,
      attachmentId: attachmentId,
    );
  }

  @override
  Uint8List readAttachment(
    BigInt sessionId,
    String itemId,
    String attachmentId,
  ) {
    return rust.readAttachment(
      sessionId: sessionId,
      itemId: itemId,
      attachmentId: attachmentId,
    );
  }

  @override
  List<String> liveAttachmentIds(BigInt sessionId) {
    return rust.liveAttachmentIds(sessionId: sessionId);
  }

  @override
  void copyAttachments(BigInt sessionId, String destVault) {
    rust.copyAttachments(sessionId: sessionId, destVault: destVault);
  }

  @override
  Uint8List buildSyncManifest(BigInt sessionId, int nowMs) {
    return rust.buildSyncManifest(sessionId: sessionId, nowMs: nowMs);
  }

  @override
  String? iconBareHost(String url) => rust.iconBareHost(url: url);

  @override
  Future<Uint8List?> websiteIcon({
    required String url,
    required String cacheDir,
    required bool allowNetwork,
  }) {
    return rust.websiteIcon(
      url: url,
      cacheDir: cacheDir,
      allowNetwork: allowNetwork,
    );
  }

  @override
  void clearIconCache(String cacheDir) {
    rust.clearIconCache(cacheDir: cacheDir);
  }

  @override
  Future<rust.SessionInfo> unlockVaultWithRecovery(
    String path,
    String recoveryKey,
  ) async {
    final clock = await AttemptSample.now();
    return rust.unlockVaultWithRecovery(
      path: path,
      recoveryKey: recoveryKey,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  VaultSecurityInfo vaultSecurity(BigInt sessionId) {
    final view = rust.vaultSecurity(sessionId: sessionId);
    return VaultSecurityInfo(
      formatV2: view.formatV2,
      kdfMKib: view.kdfMKib,
      kdfT: view.kdfT,
      kdfP: view.kdfP,
      kdfPreset: view.kdfPreset,
      hasRecoveryKey: view.hasRecoveryKey,
      hardwareRequired: view.hardwareRequired,
      hardwareKeys: [
        for (final key in view.hardwareKeys)
          HardwareKeyInfo(
            id: key.id,
            nickname: key.nickname,
            transport: key.transport,
            createdAt: key.createdAt.toInt(),
            credentialId: key.credentialId,
            salt: key.salt,
          ),
      ],
    );
  }

  @override
  VaultSecurityInfo inspectVaultSecurity(String path) {
    final view = rust.inspectVaultSecurity(path: path);
    return VaultSecurityInfo(
      formatV2: view.formatV2,
      kdfMKib: view.kdfMKib,
      kdfT: view.kdfT,
      kdfP: view.kdfP,
      kdfPreset: view.kdfPreset,
      hasRecoveryKey: view.hasRecoveryKey,
      hardwareRequired: view.hardwareRequired,
      hardwareKeys: [
        for (final key in view.hardwareKeys)
          HardwareKeyInfo(
            id: key.id,
            nickname: key.nickname,
            transport: key.transport,
            createdAt: key.createdAt.toInt(),
            credentialId: key.credentialId,
            salt: key.salt,
          ),
      ],
    );
  }

  @override
  Future<rust.SessionInfo> unlockVaultWithHardware(
    String path,
    String password,
    Uint8List credentialId,
    Uint8List hmacSecret,
  ) async {
    final clock = await AttemptSample.now();
    return rust.unlockVaultWithHardware(
      path: path,
      password: password,
      credentialId: credentialId,
      hmacSecret: hmacSecret,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<void> enrollHardwareKey(
    BigInt sessionId,
    String password,
    String nickname,
    String transport,
    Uint8List credentialId,
    Uint8List salt,
    Uint8List hmacSecret,
  ) async {
    final clock = await AttemptSample.now();
    return rust.enrollHardwareKey(
      sessionId: sessionId,
      password: password,
      nickname: nickname,
      transport: transport,
      credentialId: credentialId,
      salt: salt,
      hmacSecret: hmacSecret,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<void> removeHardwareKey(
    BigInt sessionId,
    String password,
    String slotId,
  ) async {
    final clock = await AttemptSample.now();
    return rust.removeHardwareKey(
      sessionId: sessionId,
      password: password,
      slotId: slotId,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<void> setHardwareRequired(
    BigInt sessionId,
    String password,
    bool required,
  ) async {
    final clock = await AttemptSample.now();
    return rust.setHardwareRequired(
      sessionId: sessionId,
      password: password,
      required_: required,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  void rememberHardwareSecret(
    BigInt sessionId,
    Uint8List credentialId,
    Uint8List hmacSecret,
  ) {
    rust.rememberHardwareSecret(
      sessionId: sessionId,
      credentialId: credentialId,
      hmacSecret: hmacSecret,
    );
  }

  @override
  Uint8List hardwareCtapStart(
    String kind,
    Uint8List credentialId,
    Uint8List salt,
  ) {
    return rust.hardwareCtapStart(
      kind: kind,
      credentialId: credentialId,
      salt: salt,
    );
  }

  @override
  Uint8List hardwareCtapSalt() => rust.hardwareCtapSalt();

  @override
  rust.CtapStepView hardwareCtapFeed(Uint8List response, String pin) {
    return rust.hardwareCtapFeed(response: response, pin: pin);
  }

  @override
  Future<RecoveryKeyReveal> generateRecoveryKey(
    BigInt sessionId,
    String password,
  ) async {
    final clock = await AttemptSample.now();
    final view = await rust.generateRecoveryKey(
      sessionId: sessionId,
      password: password,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
    return RecoveryKeyReveal(
      grouped: view.grouped,
      qrSize: view.qrSize,
      qrDark: view.qrDark,
    );
  }

  @override
  Future<void> upgradeVaultKdf(
    BigInt sessionId,
    String password,
    String preset,
  ) async {
    final clock = await AttemptSample.now();
    return rust.upgradeVaultKdf(
      sessionId: sessionId,
      password: password,
      preset: preset,
      wallMs: clock.wallMs,
      elapsedMs: clock.elapsedMs,
      bootCount: clock.bootCount,
    );
  }

  @override
  Future<int> benchmarkKdf(String preset) async {
    final millis = await rust.benchmarkKdf(preset: preset);
    return millis.toInt();
  }

  @override
  RecoveryKeyReveal encodeRecoveryQr(String grouped) {
    final qr = rust.encodeQrText(text: grouped);
    return RecoveryKeyReveal(
      grouped: grouped,
      qrSize: qr.size,
      qrDark: qr.dark,
    );
  }

  @override
  Uint8List normalizeCustomIcon(Uint8List bytes) {
    return rust.normalizeCustomIcon(bytes: bytes);
  }

  PasskeyInfo _passkey(rust.PasskeyInfo row) {
    return PasskeyInfo(
      credentialId: row.credentialId,
      rpId: row.rpId,
      rpName: row.rpName,
      userName: row.userName,
      userDisplayName: row.userDisplayName,
      algorithm: row.algorithm,
      signCount: row.signCount,
      discoverable: row.discoverable,
      backupEligible: row.backupEligible,
      backupState: row.backupState,
      createdAt: row.createdAt.toInt(),
      lastUsedAt: row.lastUsedAt?.toInt(),
      linkedItemId: row.linkedItemId,
    );
  }

  @override
  List<PasskeyInfo> listAllPasskeys(BigInt sessionId) {
    return [
      for (final row in rust.listAllPasskeys(sessionId: sessionId))
        _passkey(row),
    ];
  }

  @override
  List<PasskeyInfo> listPasskeysForRp(BigInt sessionId, String rpId) {
    return [
      for (final row in rust.listPasskeysForRp(
        sessionId: sessionId,
        rpId: rpId,
      ))
        _passkey(row),
    ];
  }

  @override
  List<PasskeyInfo> listPasskeysForItem(BigInt sessionId, String itemId) {
    return [
      for (final row in rust.listPasskeysForItem(
        sessionId: sessionId,
        itemId: itemId,
      ))
        _passkey(row),
    ];
  }

  @override
  String createPasskey(
    BigInt sessionId,
    String requestJson,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  }) {
    return rust.createPasskey(
      sessionId: sessionId,
      requestJson: requestJson,
      origin: origin,
      callingPackageSigHash: callingPackageSigHash,
      clientDataHash: clientDataHash,
    );
  }

  @override
  String getPasskeyAssertion(
    BigInt sessionId,
    String requestJson,
    String credentialId,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  }) {
    return rust.getPasskeyAssertion(
      sessionId: sessionId,
      requestJson: requestJson,
      credentialId: credentialId,
      origin: origin,
      callingPackageSigHash: callingPackageSigHash,
      clientDataHash: clientDataHash,
    );
  }

  @override
  void deletePasskey(BigInt sessionId, String credentialId) {
    rust.deletePasskey(sessionId: sessionId, credentialId: credentialId);
  }

  @override
  void linkPasskeyToItem(
    BigInt sessionId,
    String credentialId,
    String? itemId,
  ) {
    rust.linkPasskeyToItem(
      sessionId: sessionId,
      credentialId: credentialId,
      itemId: itemId,
    );
  }

  @override
  String cloudStatusJson(BigInt sessionId) {
    return rust.cloudStatusJson(sessionId: sessionId);
  }

  @override
  void cloudSaveConfigJson(BigInt sessionId, String json) {
    rust.cloudSaveConfigJson(sessionId: sessionId, json: json);
  }

  @override
  String cloudOauthStart(BigInt sessionId, String provider) {
    return rust.cloudOauthStart(sessionId: sessionId, provider: provider);
  }

  @override
  Future<void> cloudOauthFinish(BigInt sessionId, String code) {
    return rust.cloudOauthFinish(sessionId: sessionId, code: code);
  }

  @override
  String cloudRefreshToken(BigInt sessionId) {
    return rust.cloudRefreshToken(sessionId: sessionId);
  }

  @override
  Future<void> cloudTestConnection(BigInt sessionId) {
    return rust.cloudTestConnection(sessionId: sessionId);
  }

  @override
  Future<String> cloudSyncNow(BigInt sessionId, int nowMs) {
    return rust.cloudSyncNow(sessionId: sessionId, nowMs: nowMs);
  }

  @override
  void cloudDisconnect(BigInt sessionId) {
    rust.cloudDisconnect(sessionId: sessionId);
  }

  @override
  Uint8List cloudMergeRemoteBytes(
    BigInt sessionId,
    Uint8List remote,
    int nowMs,
  ) {
    return rust.cloudMergeRemoteBytes(
      sessionId: sessionId,
      remote: remote,
      nowMs: nowMs,
    );
  }

  @override
  Uint8List cloudReadMergedBytes(BigInt sessionId) {
    return rust.cloudReadMergedBytes(sessionId: sessionId);
  }

  @override
  bool icloudSyncSupported() => rust.icloudSyncSupported();

  @override
  List<rust.VaultInfo> migrateVaults(String path, {bool localeKo = false}) {
    return rust.migrateVaults(path: path, localeKo: localeKo);
  }

  @override
  List<rust.VaultInfo> listVaults(String path) => rust.listVaults(path: path);

  @override
  rust.VaultInfo activeVault(String path) => rust.activeVault(path: path);

  @override
  Future<rust.SessionInfo> createExtraVault(
    String path,
    String name,
    String password,
    String icon,
    String color, {
    bool localeKo = false,
  }) {
    return rust.createExtraVault(
      path: path,
      name: name,
      password: password,
      icon: icon,
      color: color,
      localeKo: localeKo,
    );
  }

  @override
  rust.VaultInfo renameVault(
    String path,
    String id,
    String name,
    String icon,
    String color,
  ) {
    return rust.renameVault(
      path: path,
      id: id,
      name: name,
      icon: icon,
      color: color,
    );
  }

  @override
  void deleteVault(String path, String id, String confirm) {
    rust.deleteVault(path: path, id: id, confirm: confirm);
  }

  @override
  rust.VaultInfo switchActiveVault(String path, String id) {
    return rust.switchActiveVault(path: path, id: id);
  }

  @override
  void setActiveSession(BigInt sessionId) {
    rust.setActiveSession(sessionId: sessionId);
  }

  @override
  String transferItem(
    BigInt fromSession,
    BigInt toSession,
    String itemId, {
    required bool copy,
  }) {
    return rust.transferItem(
      fromSession: fromSession,
      toSession: toSession,
      itemId: itemId,
      copy: copy,
    );
  }

  @override
  List<rust.ItemSummary> listItemsSmart(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
    String? smart,
    int nowMs = 0,
  }) {
    return rust.listItemsSmart(
      sessionId: sessionId,
      query: query,
      favoritesOnly: favoritesOnly,
      category: category,
      tag: tag,
      smart: smart,
      nowMs: nowMs,
    );
  }

  @override
  rust.SshKeyView generateSshEd25519(String comment) {
    return rust.generateSshEd25519(comment: comment);
  }

  @override
  Uint8List generateEmergencyKit(
    BigInt sessionId,
    String vaultName,
    String created, {
    bool localeKo = false,
    String syncProvider = '',
    String syncLocation = '',
  }) {
    return rust.generateEmergencyKit(
      sessionId: sessionId,
      vaultName: vaultName,
      created: created,
      localeKo: localeKo,
      syncProvider: syncProvider,
      syncLocation: syncLocation,
    );
  }

  @override
  String vaultPathForId(String path, String id) {
    return rust.vaultPathForId(path: path, id: id);
  }

  @override
  rust.OtpAuthView parseOtpauthUri(String uri) => rust.parseOtpauthUri(uri: uri);

  @override
  rust.QrView wifiItemQr(BigInt sessionId, String id) =>
      rust.wifiItemQr(sessionId: sessionId, id: id);

  @override
  List<rust.TrashItem> listTrash(BigInt sessionId, int nowMs) =>
      rust.listTrash(sessionId: sessionId, nowMs: nowMs);

  @override
  void restoreItem(BigInt sessionId, String id) =>
      rust.restoreItem(sessionId: sessionId, id: id);

  @override
  void purgeItem(BigInt sessionId, String id) =>
      rust.purgeItem(sessionId: sessionId, id: id);

  @override
  int emptyTrash(BigInt sessionId) => rust.emptyTrash(sessionId: sessionId);

  @override
  List<rust.DuplicateGroupView> findDuplicates(BigInt sessionId) =>
      rust.findDuplicates(sessionId: sessionId);

  @override
  String mergeDuplicates(BigInt sessionId, List<String> ids) =>
      rust.mergeDuplicates(sessionId: sessionId, ids: ids);

  @override
  List<rust.ConflictView> listSyncConflicts(BigInt sessionId) =>
      rust.listSyncConflicts(sessionId: sessionId);

  @override
  void resolveSyncConflict(BigInt sessionId, String id, String choice) =>
      rust.resolveSyncConflict(sessionId: sessionId, id: id, choice: choice);
}

String errorToken(Object error) {
  final text = error.toString();
  const tokens = [
    'locked_out:',
    'wrong_password',
    'hardware_required',
    'hardware_unsupported',
    'hardware_pin_required',
    'hardware_pin_invalid',
    'hardware_cancelled',
    'hardware_nfc_disabled',
    'hardware_usb_denied',
    'damaged',
    'tampered',
    'unsupported_version',
    'weak_password',
    'repeated_password',
    'breached_password',
    'breach_unavailable',
    'invalid_input',
    'not_found',
    'permission',
    'session_expired',
    'too_large',
    'already_imported',
    'share_expired',
    'share_not_yet_valid',
    'encrypted_bitwarden',
    'bitwarden_account_encrypted',
    'needs_password',
    'not_found',
  ];
  final staged = RegExp(r'invalid_input:[A-Za-z0-9_:=]+').firstMatch(text);
  if (staged != null) {
    return staged.group(0)!;
  }
  for (final token in tokens) {
    final index = text.indexOf(token);
    if (index < 0) {
      continue;
    }
    if (token == 'locked_out:') {
      final match = RegExp(r'locked_out:(\d+)').firstMatch(text);
      return 'locked_out:${match?.group(1) ?? '1'}';
    }
    return token;
  }
  return 'generic';
}
