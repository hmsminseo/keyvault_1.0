import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_core.dart';

enum VaultPhase { loading, create, unlock, ready }

enum VaultTab { logins, generator, settings }

class VaultController {
  VaultController({
    required this.core,
    required this.settings,
    required this.biometrics,
    required this.vaultPath,
    this.trackIdle = true,
  });

  final bool trackIdle;

  final VaultCore core;
  final SettingsStore settings;
  final BiometricStore biometrics;
  final String vaultPath;

  final List<void Function()> _listeners = [];
  VaultPhase phase = VaultPhase.loading;
  VaultTab tab = VaultTab.logins;
  BigInt? sessionId;
  List<LoginSummary> logins = [];
  String query = '';
  String? errorToken;
  bool busy = false;
  String? openLoginId;
  bool editing = false;
  String? generatedDraft;
  bool autoLock = true;
  bool suppressLock = false;
  String? prefillPassword;
  DateTime _active = DateTime.now();
  Timer? _idle;
  int _copyGeneration = 0;

  void addListener(void Function() listener) => _listeners.add(listener);

  void removeListener(void Function() listener) => _listeners.remove(listener);

  void _notify() {
    for (final listener in List<void Function()>.from(_listeners)) {
      listener();
    }
  }

  Future<void> start({String? screenshot}) async {
    if (trackIdle) {
      _idle = Timer.periodic(const Duration(seconds: 1), (_) => _checkIdle());
    }
    if (screenshot != null) {
      autoLock = false;
      await _prepareScreenshot(screenshot);
      return;
    }
    phase = File(vaultPath).existsSync() ? VaultPhase.unlock : VaultPhase.create;
    _notify();
  }

  void dispose() {
    _idle?.cancel();
    final id = sessionId;
    sessionId = null;
    if (id != null) {
      core.lock(id);
    }
  }

  void bumpActivity() {
    _active = DateTime.now();
  }

  void _checkIdle() {
    if (!autoLock || sessionId == null || phase != VaultPhase.ready) {
      return;
    }
    final idle = DateTime.now().difference(_active);
    if (idle >= Duration(seconds: settings.autoLockSeconds)) {
      lock();
    }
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
      phase = VaultPhase.ready;
      await _reload();
    });
  }

  Future<void> unlock(String password) async {
    await _run(() async {
      final info = await core.unlockVault(vaultPath, password);
      sessionId = info.sessionId;
      phase = VaultPhase.ready;
      await _reload();
    });
  }

  Future<void> unlockWithBiometrics({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    suppressLock = true;
    final key = await biometrics.reveal(title: title, reason: reason, cancel: cancel);
    suppressLock = false;
    if (key == null) {
      errorToken = 'generic';
      _notify();
      return;
    }
    try {
      await _run(() async {
        final info = await core.unlockWithKey(vaultPath, key);
        sessionId = info.sessionId;
        phase = VaultPhase.ready;
        await _reload();
      });
    } finally {
      wipeBytes(key);
    }
  }

  void lock() {
    final id = sessionId;
    sessionId = null;
    logins = [];
    openLoginId = null;
    editing = false;
    generatedDraft = null;
    query = '';
    errorToken = null;
    if (id != null) {
      core.lock(id);
    }
    phase = File(vaultPath).existsSync() ? VaultPhase.unlock : VaultPhase.create;
    _notify();
  }

  Future<void> search(String value) async {
    query = value;
    final id = sessionId;
    if (id == null) {
      return;
    }
    try {
      logins = core.listLogins(id, value);
      errorToken = null;
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  void showTab(VaultTab next) {
    tab = next;
    openLoginId = null;
    editing = false;
    _notify();
  }

  void openLogin(String id) {
    openLoginId = id;
    editing = false;
    _notify();
  }

  void closeLogin() {
    openLoginId = null;
    editing = false;
    generatedDraft = null;
    _notify();
  }

  void beginEdit({String? id, String? password}) {
    openLoginId = id;
    editing = true;
    generatedDraft = password;
    tab = VaultTab.logins;
    _notify();
  }

  LoginDetail? readOpenLogin() {
    final id = sessionId;
    final loginId = openLoginId;
    if (id == null || loginId == null) {
      return null;
    }
    try {
      return core.getLogin(id, loginId);
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      return null;
    }
  }

  Future<bool> saveLogin(LoginInput input) async {
    final id = sessionId;
    if (id == null) {
      return false;
    }
    try {
      final saved = core.saveLogin(id, input);
      await _reload();
      openLoginId = saved;
      editing = false;
      generatedDraft = null;
      errorToken = null;
      _notify();
      return true;
    } catch (error) {
      errorToken = errorTokenOf(error);
      _notify();
      return false;
    }
  }

  Future<void> deleteOpenLogin() async {
    final id = sessionId;
    final loginId = openLoginId;
    if (id == null || loginId == null) {
      return;
    }
    try {
      core.deleteLogin(id, loginId);
      openLoginId = null;
      editing = false;
      await _reload();
    } catch (error) {
      errorToken = errorTokenOf(error);
    }
    _notify();
  }

  int strength(String password) => core.passwordStrength(password);

  String generatePassword(PasswordRequest request) => core.generatePassword(request);

  String generatePassphrase(int words, String separator) {
    return core.generatePassphrase(words, separator);
  }

  TotpView totp(String secret) {
    final seconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return core.totpNow(secret, seconds);
  }

  Future<void> copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    final generation = ++_copyGeneration;
    unawaited(
      Future<void>.delayed(const Duration(seconds: 30), () async {
        if (generation != _copyGeneration) {
          return;
        }
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == value) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      }),
    );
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
      suppressLock = false;
      wipeBytes(key);
    }
  }

  Future<void> changeMasterPassword(String password, String confirm) async {
    if (password != confirm) {
      errorToken = 'mismatch';
      _notify();
      return;
    }
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() => core.changeMasterPassword(id, password));
  }

  Future<void> exportTo(String dest) async {
    final id = sessionId;
    if (id == null) {
      return;
    }
    await _run(() async => core.exportVault(id, dest));
  }

  Future<void> importFrom(String src) async {
    await _run(() async {
      core.importVault(src, vaultPath);
      lock();
    });
  }

  Future<void> _prepareScreenshot(String screen) async {
    prefillPassword = screen == 'create' ? 'Screenshot-demo-password-1' : null;
    if (screen == 'create') {
      phase = VaultPhase.create;
      _notify();
      return;
    }
    final info = await core.createVault(vaultPath, 'Screenshot-demo-password-1');
    sessionId = info.sessionId;
    if (screen != 'unlock') {
      _seedScreenshotLogins();
    }
    if (screen == 'unlock') {
      lock();
      return;
    }
    phase = VaultPhase.ready;
    if (screen == 'generator') {
      tab = VaultTab.generator;
    } else if (screen == 'settings') {
      tab = VaultTab.settings;
    } else {
      tab = VaultTab.logins;
    }
    await _reload();
    if (screen == 'detail' && logins.isNotEmpty) {
      final withCode = logins.where((row) => row.hasTotp);
      openLoginId = (withCode.isEmpty ? logins.last : withCode.last).id;
    }
    if (screen == 'generator') {
      generatedDraft = core.generatePassword(
        const PasswordRequest(
          length: 20,
          lower: true,
          upper: true,
          digits: true,
          symbols: true,
          excludeAmbiguous: true,
        ),
      );
    }
    _notify();
  }

  void _seedScreenshotLogins() {
    final id = sessionId;
    if (id == null) {
      return;
    }
    final korean = settings.languageCode == 'ko';
    core.saveLogin(
      id,
      LoginInput(
        title: korean ? '예시 은행' : 'Example Bank',
        username: 'ada@example.com',
        password: 'demo-bank-password',
        url: 'https://bank.example',
        notes: korean ? '예시 데이터' : 'Sample only',
      ),
    );
    core.saveLogin(
      id,
      LoginInput(
        title: korean ? '메일' : 'Mail',
        username: 'ada@example.com',
        password: 'demo-mail-password',
        url: 'https://mail.example',
        notes: '',
      ),
    );
    core.saveLogin(
      id,
      LoginInput(
        title: korean ? '업무 VPN' : 'Work VPN',
        username: 'ada',
        password: 'demo-vpn-password',
        url: 'https://vpn.example',
        notes: korean ? '일회용 코드 예시' : 'Sample one-time code',
        totp: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      ),
    );
  }

  Future<void> _reload() async {
    final id = sessionId;
    if (id == null) {
      logins = [];
      return;
    }
    logins = core.listLogins(id, query);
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
    } finally {
      busy = false;
      _notify();
    }
  }
}

String errorTokenOf(Object error) => errorToken(error);
