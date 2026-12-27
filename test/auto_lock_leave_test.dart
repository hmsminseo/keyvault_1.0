import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/rust/frb_generated.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultUnlocked;

const _master = 'correct horse battery staple';

Future<String> _vaultFile() async {
  final dir = Directory.systemTemp.createTempSync('kv-leave');
  final path = '${dir.path}${Platform.pathSeparator}vault.keyvault';
  final created = await createVault(path: path, password: _master);
  lockVault(sessionId: created.sessionId);
  return path;
}

Future<void> _unlock(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'right-password-ok');
  await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.text('All Items'), findsWidgets);
}

Future<void> _leave(
  WidgetTester tester, {
  required AppLifecycleState background,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pump();
}

Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await RustLib.init();
  });

  testWidgets('paused and hidden leaves lock the vault on resume', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await pumpKeyvaultUnlocked(tester);
    await _unlock(tester);
    await _leave(tester, background: AppLifecycleState.paused);
    expect(find.text('Unlock'), findsWidgets);
    expect(find.text('All Items'), findsNothing);
    await _resume(tester);
    expect(find.text('Unlock'), findsWidgets);
    expect(find.text('All Items'), findsNothing);

    await _unlock(tester);
    await _leave(tester, background: AppLifecycleState.hidden);
    expect(find.text('Unlock'), findsWidgets);
    await _resume(tester);
    expect(find.text('Unlock'), findsWidgets);
    expect(find.text('All Items'), findsNothing);
  });

  testWidgets('Immediately locks on any leave', (tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await pumpKeyvaultUnlocked(tester, lockOnLeave: false, autoLockSeconds: 0);
    await _unlock(tester);
    await _leave(tester, background: AppLifecycleState.paused);
    expect(find.text('Unlock'), findsWidgets);
    await _resume(tester);
    expect(find.text('Unlock'), findsWidgets);
    expect(find.text('All Items'), findsNothing);
  });

  test(
    'a leave during the biometric grace locks after the grace ends in the background',
    () async {
      final path = await _vaultFile();
      addTearDown(() => Directory(path).parent.deleteSync(recursive: true));
      final settings = SettingsStore.memory()
        ..lockOnLeave = true
        ..autoLockSeconds = 60;
      var now = DateTime(2026, 1, 1, 12);
      final controller = VaultController(
        core: RustVaultCore(),
        settings: settings,
        biometrics: UnavailableBiometric(),
        vaultPath: path,
        trackIdle: false,
        now: () => now,
      );
      final opened = await unlockVault(
        path: path,
        password: _master,
        wallMs: 0,
        elapsedMs: BigInt.zero,
        bootCount: 0,
      );
      controller.phase = VaultPhase.ready;
      controller.sessionId = opened.sessionId;
      controller.beginBiometricGrace();
      controller.noteBackgrounded();
      controller.noteLeaveDuringGrace();
      expect(controller.phase, VaultPhase.ready);

      now = now.add(const Duration(seconds: 2));
      controller.settleLeaveOnResume();
      expect(controller.phase, VaultPhase.unlock);
      expect(controller.sessionId, isNull);
      expect(
        () => listItems(
          sessionId: opened.sessionId,
          query: '',
          favoritesOnly: false,
        ),
        throwsA(anything),
      );
    },
  );

  test('returning during the biometric grace stays unlocked', () async {
    final path = await _vaultFile();
    addTearDown(() => Directory(path).parent.deleteSync(recursive: true));
    final settings = SettingsStore.memory()..lockOnLeave = true;
    var now = DateTime(2026, 1, 1, 12);
    final controller = VaultController(
      core: RustVaultCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: path,
      trackIdle: false,
      now: () => now,
    );
    final opened = await unlockVault(
      path: path,
      password: _master,
      wallMs: 0,
      elapsedMs: BigInt.zero,
      bootCount: 0,
    );
    controller.phase = VaultPhase.ready;
    controller.sessionId = opened.sessionId;
    controller.beginBiometricGrace();
    controller.noteBackgrounded();
    controller.noteLeaveDuringGrace();
    now = now.add(const Duration(milliseconds: 200));
    controller.settleLeaveOnResume();
    expect(controller.phase, VaultPhase.ready);
    expect(controller.sessionId, opened.sessionId);
    lockVault(sessionId: opened.sessionId);
  });

  test(
    'a system picker leave stays unlocked when the picker returns',
    () async {
      final path = await _vaultFile();
      addTearDown(() => Directory(path).parent.deleteSync(recursive: true));
      final settings = SettingsStore.memory()..lockOnLeave = true;
      var now = DateTime(2026, 1, 1, 12);
      final controller = VaultController(
        core: RustVaultCore(),
        settings: settings,
        biometrics: UnavailableBiometric(),
        vaultPath: path,
        trackIdle: false,
        now: () => now,
      );
      final opened = await unlockVault(
        path: path,
        password: _master,
        wallMs: 0,
        elapsedMs: BigInt.zero,
        bootCount: 0,
      );
      controller.phase = VaultPhase.ready;
      controller.sessionId = opened.sessionId;
      controller.beginExternalPicker();
      controller.noteBackgrounded();
      controller.noteLeaveDuringGrace();
      controller.settleLeaveOnResume();
      expect(controller.phase, VaultPhase.ready);
      controller.endExternalPicker();
      expect(controller.phase, VaultPhase.ready);
      now = now.add(const Duration(seconds: 2));
      expect(controller.finishPendingLeave(), isFalse);
      expect(controller.phase, VaultPhase.ready);
      expect(
        listItems(sessionId: opened.sessionId, query: '', favoritesOnly: false),
        isEmpty,
      );
      lockVault(sessionId: opened.sessionId);
    },
  );

  test(
    'resume after a paused leave that never locked still locks the vault',
    () async {
      final path = await _vaultFile();
      addTearDown(() => Directory(path).parent.deleteSync(recursive: true));
      final settings = SettingsStore.memory()
        ..lockOnLeave = true
        ..autoLockSeconds = 60;
      var now = DateTime(2026, 1, 1, 12);
      final controller = VaultController(
        core: RustVaultCore(),
        settings: settings,
        biometrics: UnavailableBiometric(),
        vaultPath: path,
        trackIdle: false,
        now: () => now,
      );
      final opened = await unlockVault(
        path: path,
        password: _master,
        wallMs: 0,
        elapsedMs: BigInt.zero,
        bootCount: 0,
      );
      controller.phase = VaultPhase.ready;
      controller.sessionId = opened.sessionId;
      controller.noteBackgrounded();
      expect(controller.phase, VaultPhase.ready);
      now = now.add(const Duration(seconds: 2));
      controller.settleLeaveOnResume();
      expect(controller.phase, VaultPhase.unlock);
      expect(controller.sessionId, isNull);
      expect(
        () => listItems(
          sessionId: opened.sessionId,
          query: '',
          favoritesOnly: false,
        ),
        throwsA(anything),
      );
    },
  );

  test(
    'returning after the idle timeout locks even when lock-on-leave is off',
    () async {
      final path = await _vaultFile();
      addTearDown(() => Directory(path).parent.deleteSync(recursive: true));
      final settings = SettingsStore.memory()
        ..lockOnLeave = false
        ..autoLockSeconds = 60;
      var now = DateTime(2026, 1, 1, 12);
      final controller = VaultController(
        core: RustVaultCore(),
        settings: settings,
        biometrics: UnavailableBiometric(),
        vaultPath: path,
        trackIdle: false,
        now: () => now,
      );
      final opened = await unlockVault(
        path: path,
        password: _master,
        wallMs: 0,
        elapsedMs: BigInt.zero,
        bootCount: 0,
      );
      controller.phase = VaultPhase.ready;
      controller.sessionId = opened.sessionId;
      controller.bumpActivity();
      controller.noteBackgrounded();
      now = now.add(const Duration(seconds: 61));
      controller.settleLeaveOnResume();
      expect(controller.phase, VaultPhase.unlock);
      expect(controller.sessionId, isNull);
    },
  );

  testWidgets('an open sheet is closed when leaving the app locks the vault', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await pumpKeyvaultUnlocked(tester);
    await _unlock(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-vaults')),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('setting-vaults')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('vault-sheet')), findsOneWidget);

    await _leave(tester, background: AppLifecycleState.paused);
    await tester.pump();
    await _resume(tester);
    expect(find.text('Unlock'), findsWidgets);
    expect(find.byKey(const Key('vault-sheet')), findsNothing);
    expect(find.text('All Items'), findsNothing);
  });

  test('locking clears the Rust vault session', () async {
    final dir = Directory.systemTemp.createTempSync('kv-rust-lock');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}${Platform.pathSeparator}vault.keyvault';
    final created = await createVault(path: path, password: _master);
    expect(
      listItems(sessionId: created.sessionId, query: '', favoritesOnly: false),
      isEmpty,
    );
    lockVault(sessionId: created.sessionId);
    expect(
      () => listItems(
        sessionId: created.sessionId,
        query: '',
        favoritesOnly: false,
      ),
      throwsA(anything),
    );
  });
}
