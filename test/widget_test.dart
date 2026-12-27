import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:flutter/foundation.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_pages.dart';
import 'package:keyvault/src/rust/api/vault.dart' hide PasskeyInfo;
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:keyvault/src/website_icon.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clean MH_2 artwork is the chosen polygon and the trace is unused', () {
    final clean = File('assets/brand/mh2_mark_clean.svg')
        .readAsStringSync()
        .trim();
    expect(
      clean,
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 405.5 468"><path fill="currentColor" d="$kMh2MarkSvgPath"/></svg>',
    );
    expect(kMh2ViewWidth, 405.5);
    expect(kMh2ViewHeight, 468);
    expect(kMh2MarkPath.getBounds().width, greaterThan(400));
    expect(kMh2MarkMetrics, isNotEmpty);
    final traced = File('assets/brand/mh2_mark.svg').readAsStringSync();
    expect(traced.contains(kMh2MarkSvgPath), isFalse);
    expect(mh2StrokeOpacity(1), 0);
    expect(mh2SheenOpacity(1), 0);
    expect(mh2FillOpacity(1), 1);
    expect(mh2StrokeOpacity(0.2), 1);
    expect(mh2FillOpacity(0), 0);
    expect(mh2SheenOpacity(0.78), greaterThan(0));
    expect(mh2SheenOpacity(0.95), 0);
    expect(kMh2MarkDuration, const Duration(milliseconds: 1200));
  });

  testWidgets(
    'the MH_2 mark draws once and stays still when motion is reduced',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: Mh2Mark(height: 40))),
        ),
      );
      expect(find.bySemanticsLabel('MH_2'), findsOneWidget);
      expect(find.text('MH_2'), findsNothing);
      expect(find.text('by MH_2'), findsNothing);
      expect(find.text('MH_2 제작'), findsNothing);
      expect(tester.getSize(find.byType(Mh2Mark)), const Size(35, 40));
      final moving = tester.state<Mh2MarkState>(find.byType(Mh2Mark));
      expect(moving.progress, lessThan(1));
      await tester.pump(kMh2MarkDuration);
      expect(moving.progress, 1);
      await tester.pump(const Duration(milliseconds: 800));
      expect(moving.progress, 1);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: Mh2Mark(height: 40))),
        ),
      );
      await tester.pump();
      expect(tester.state<Mh2MarkState>(find.byType(Mh2Mark)).progress, 1);
      expect(find.text('by MH_2'), findsNothing);
    },
  );

  testWidgets('welcome, unlock, and about show the mark without a caption', (
    tester,
  ) async {
    await _pump(tester, screenshot: 'welcome');
    expect(find.text('by MH_2'), findsNothing);
    expect(find.text('MH_2'), findsNothing);
    expect(find.text('MH_2 제작'), findsNothing);
    expect(find.bySemanticsLabel('MH_2'), findsOneWidget);
    expect(tester.getSize(find.byType(Mh2Mark)).height, closeTo(40, 0.6));
    final button = tester.getRect(find.text('I already have a vault'));
    final mark = tester.getRect(find.byType(Mh2Mark));
    expect(mark.top, greaterThanOrEqualTo(button.bottom + 24));
    expect(mark.center.dx, closeTo(412 / 2, 1));

    await _pump(tester, locale: const Locale('ko'), screenshot: 'welcome');
    expect(find.text('MH_2 제작'), findsNothing);
    expect(find.text('by MH_2'), findsNothing);
    expect(find.text('MH_2'), findsNothing);

    await _pump(tester, screenshot: 'unlock', lightOnly: false);
    expect(find.text('by MH_2'), findsNothing);
    expect(find.text('MH_2'), findsNothing);
    expect(tester.getSize(find.byType(Mh2Mark)).height, closeTo(40, 0.6));
    expect(tester.getRect(find.byType(Mh2Mark)).center.dx, closeTo(412 / 2, 1));

    await _pump(tester, screenshot: 'about', lightOnly: false);
    expect(find.text('MH_2'), findsNothing);
    expect(find.text('by MH_2'), findsNothing);
    expect(find.bySemanticsLabel('MH_2'), findsOneWidget);
    expect(tester.getSize(find.byType(Mh2Mark)).height, closeTo(64, 0.6));
  });

  testWidgets('light status bar is transparent and matches #F4F6FA', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPadding();
      tester.view.resetViewPadding();
    });
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    await _pump(tester, screenshot: 'welcome', lightOnly: true);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byKey(const Key('keyvault-system-bars')),
    );
    expect(region.value.statusBarColor, Colors.transparent);
    expect(region.value.systemNavigationBarColor, Colors.transparent);
    expect(region.value.statusBarIconBrightness, Brightness.dark);
    expect(region.value.systemStatusBarContrastEnforced, isFalse);
    final top = await _pixel(tester, 206, 6);
    final below = await _pixel(tester, 206, 80);
    expect(top, const Color(0xFFF4F6FA));
    expect(below, const Color(0xFFF4F6FA));

    await _pump(tester, screenshot: 'welcome', lightOnly: false);
    final dark = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byKey(const Key('keyvault-system-bars')),
    );
    expect(dark.value.statusBarColor, Colors.transparent);
    expect(dark.value.statusBarIconBrightness, Brightness.light);
  });

  testWidgets(
    'writes the mark screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      Future<void> settle(String screen, {required bool light}) async {
        await _pump(
          tester,
          screenshot: screen,
          lightOnly: false,
          liquidGlass: true,
          light: light,
          locale: const Locale('en'),
        );
        final context = tester.element(find.byType(MaterialApp));
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/brand/c3_key_shield.png'),
            context,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }

      await settle('welcome', light: false);
      await _savePng(tester, '$dir/welcome-dark.png');
      await _saveLogoCrop(tester, '$dir/logo-dark-3x.png');
      await settle('welcome', light: true);
      await _savePng(tester, '$dir/welcome-light.png');
      final vaultFile = File('/tmp/keyvault-widget-test-missing.keyvault');
      vaultFile.writeAsStringSync('present');
      addTearDown(() {
        if (vaultFile.existsSync()) {
          vaultFile.deleteSync();
        }
      });
      await settle('unlock', light: false);
      await _savePng(tester, '$dir/unlock-dark.png');
      await settle('about', light: false);
      await _savePng(tester, '$dir/about-dark.png');

      for (final name in [
        'welcome-dark.png',
        'welcome-light.png',
        'unlock-dark.png',
        'about-dark.png',
      ]) {
        final bytes = File('$dir/$name').readAsBytesSync();
        final width =
            (bytes[16] << 24) |
            (bytes[17] << 16) |
            (bytes[18] << 8) |
            bytes[19];
        final height =
            (bytes[20] << 24) |
            (bytes[21] << 16) |
            (bytes[22] << 8) |
            bytes[23];
        expect(width, 412, reason: name);
        expect(height, 915, reason: name);
      }
    },
    skip: (Platform.environment['KEYVAULT_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('launcher name matches the single app-name constant', () {
    final xml = File('android/app/src/main/res/values/strings.xml')
        .readAsStringSync();
    expect(xml.contains('<string name="app_name">$kAppName</string>'), isTrue);
  });

  testWidgets('create vault screen is localized and shows the strength meter', (
    tester,
  ) async {
    await _pump(tester, locale: const Locale('en'));
    expect(find.text("I'm new"), findsOneWidget);
    await tester.tap(find.text("I'm new"));
    await tester.pump();
    expect(find.text('Create a vault'), findsOneWidget);
    expect(find.text(kAppName), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'Screenshot-demo-password-1',
    );
    await tester.pump();
    expect(find.text('Strong'), findsOneWidget);

    await _pump(tester, locale: const Locale('ko'));
    await tester.tap(find.text('새로 시작'));
    await tester.pump();
    expect(find.text('보관함 만들기'), findsWidgets);
    expect(find.text('마스터 비밀번호'), findsOneWidget);
  });

  testWidgets('welcome is shown when no vault exists', (tester) async {
    await _pump(tester);
    expect(find.text("I'm new"), findsOneWidget);
    expect(find.text('I already have a vault'), findsOneWidget);
    expect(find.text(kAppName), findsWidgets);
    await tester.tap(find.text('I already have a vault'));
    await tester.pump();
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Coming soon'), findsWidgets);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(find.text("I'm new"), findsOneWidget);
  });

  testWidgets('restore keeps the device empty when the password is wrong', (
    tester,
  ) async {
    final core = _RestoreCore();
    await _pump(tester, core: core, stagedRestore: '/tmp/backup.keyvault');
    await tester.enterText(find.byType(TextField).first, 'wrong-password');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    expect(find.text('That master password is not correct.'), findsOneWidget);
    expect(core.wrote, isFalse);
    expect(find.text('Unlock'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'right-password-ok');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    expect(core.wrote, isTrue);
    expect(find.text('Unlock'), findsWidgets);
  });

  testWidgets('unlocked list, detail, generator, and settings render', (
    tester,
  ) async {
    final core = _FakeCore();
    await _pump(tester, core: core, screenshot: 'list');
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('Mail'), findsOneWidget);

    final list = find.descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is ListView && widget.scrollDirection == Axis.vertical,
      ),
      matching: find.byType(Scrollable),
    );
    final workVpn = find.text('Work VPN');
    await tester.scrollUntilVisible(workVpn, 400, scrollable: list);
    for (var step = 0; step < 8; step++) {
      final dy = tester.getTopLeft(workVpn).dy;
      if (dy > 100 && dy < 420) {
        break;
      }
      // Drag the list so a row sitting under the floating bar moves up.
      await tester.drag(list, Offset(0, dy > 420 ? -220 : 80));
      await tester.pump();
    }
    await tester.tap(workVpn);
    await tester.pump();
    expect(find.byTooltip('Add item'), findsNothing);
    expect(find.text('demo-vpn-password'), findsNothing);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.text('demo-vpn-password'), findsOneWidget);
    expect(find.text('287 082'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Audit'));
    await tester.pump();
    final auditList = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Password Generator'),
      200,
      scrollable: auditList,
    );
    await tester.ensureVisible(find.text('Password Generator'));
    await tester.pump();
    await tester.tap(find.text('Password Generator'));
    await tester.pump();
    await tester.pump();
    expect(find.text('correct-horse'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.tap(find.text('Security').last);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Biometric unlock'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Biometric unlock'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Advanced'));
    await tester.pump();
    expect(find.text('Backup'), findsOneWidget);
  });

  testWidgets('large text and right-to-left layout do not overflow', (
    tester,
  ) async {
    await _pump(
      tester,
      locale: const Locale('en'),
      textScale: 2,
      direction: TextDirection.rtl,
      size: const Size(412, 915),
    );
    expect(tester.takeException(), isNull);
    expect(find.text("I'm new"), findsOneWidget);

    await _pump(
      tester,
      screenshot: 'list',
      textScale: 2,
      direction: TextDirection.rtl,
      size: const Size(412, 915),
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Add item'), findsOneWidget);

    await _pump(
      tester,
      screenshot: 'settings',
      locale: const Locale('ko'),
      textScale: 1.6,
      direction: TextDirection.rtl,
      size: const Size(1280, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('설정'), findsWidgets);
    await tester.tap(find.text('보안').last);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('생체 인증 잠금 해제'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('생체 인증 잠금 해제'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add login generates a password from the last settings', (
    tester,
  ) async {
    await _pump(tester, core: _FakeCore(), screenshot: 'list');
    await tester.tap(find.byTooltip('Add item'));
    await tester.pump();
    await tester.pump(KvMotion.pageEnter);
    await tester.tap(find.text('Login'));
    await tester.pump();
    await tester.pump(KvMotion.pageEnter);
    await tester.scrollUntilVisible(
      find.text('Save'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.byTooltip('Generate password'));
    await tester.pump();
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.text('correct-horse'), findsOneWidget);
    expect(find.text('Fair'), findsOneWidget);

    await tester.tap(find.text('Generator options'));
    await tester.pump();
    expect(find.textContaining('Length'), findsOneWidget);
    expect(find.text('Lowercase'), findsOneWidget);
    await tester.tap(find.text('Passphrase'));
    await tester.pump();
    expect(find.text('word-word-word-word-word-word'), findsOneWidget);

    await _pump(tester, locale: const Locale('ko'), screenshot: 'add');
    expect(find.text('로그인 추가'), findsWidgets);
    expect(find.text('생성기 옵션 숨기기'), findsOneWidget);
    expect(find.byTooltip('비밀번호 생성'), findsOneWidget);
    expect(find.text('correct-horse'), findsOneWidget);
    expect(find.text('보통'), findsOneWidget);
  });

  testWidgets('biometric prompt fires once per lock and then falls back', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-bio');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/vault.keyvault';
    File(path).writeAsStringSync('present');
    final bio = _ScriptedBiometric([
      BiometricOutcome.cancelled,
      BiometricOutcome.invalidated,
    ]);
    final settings = SettingsStore.memory()
      ..languageCode = 'en'
      ..biometricEnabled = true;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: _FakeCore(),
        settings: settings,
        biometrics: bio,
        vaultPath: path,
        lightOnly: true,
        trackIdle: false,
        motion: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(bio.reveals, 0, reason: 'a background lock must not prompt');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(bio.reveals, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(bio.reveals, 1, reason: 'cancel must not start another prompt');

    expect(find.byTooltip('Retry biometric unlock'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byType(TextField).first)
          .focusNode
          ?.hasFocus,
      isTrue,
    );

    await tester.tap(find.byTooltip('Retry biometric unlock'));
    await tester.pump();
    await tester.pump();
    expect(bio.reveals, 2);
    expect(settings.biometricEnabled, isFalse);
    expect(bio.clears, 1);
    expect(find.textContaining('Biometrics changed'), findsOneWidget);
    expect(find.byTooltip('Retry biometric unlock'), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    expect(bio.reveals, 2);
  });

  testWidgets(
    'a successful scan stays unlocked through the prompt pause and resume',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('kv-bio-ok');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/vault.keyvault';
      File(path).writeAsStringSync('present');
      final bio = _ScriptedBiometric([
        BiometricOutcome.success,
        BiometricOutcome.cancelled,
      ]);
      final settings = SettingsStore.memory()
        ..languageCode = 'en'
        ..biometricEnabled = true;
      var now = DateTime(2026, 1, 1, 12);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.binding.setSurfaceSize(const Size(412, 915));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(
        KeyvaultApp(
          key: UniqueKey(),
          core: _FakeCore(),
          settings: settings,
          biometrics: bio,
          vaultPath: path,
          lightOnly: true,
          trackIdle: false,
          motion: Duration.zero,
          clock: () => now,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(bio.reveals, 1);
      expect(find.text('All Items'), findsWidgets);
      expect(find.byTooltip('Add item'), findsOneWidget);

      Future<void> leave() async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
      }

      Future<void> comeBack() async {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump();
      }

      now = now.add(const Duration(milliseconds: 200));
      await leave();
      await comeBack();
      expect(find.text('All Items'), findsWidgets);
      expect(find.byTooltip('Add item'), findsOneWidget);
      expect(
        bio.reveals,
        1,
        reason: 'the prompt resume must not lock or prompt',
      );

      now = now.add(const Duration(seconds: 2));
      await leave();
      expect(find.text('Unlock'), findsWidgets);
      expect(bio.reveals, 1);

      await comeBack();
      expect(bio.reveals, 2, reason: 'a real return prompts once');
      expect(find.byTooltip('Retry biometric unlock'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(bio.reveals, 2);
    },
  );

  testWidgets('biometric unlock restores a saved Cloud Sync connection', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-sync-restore');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/vault.keyvault';
    File(path).writeAsStringSync('present');
    final bio = _ScriptedBiometric([BiometricOutcome.success]);
    final settings = SettingsStore.memory()
      ..languageCode = 'en'
      ..biometricEnabled = true
      ..folderUri = 'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FKeyVault'
      ..folderName = 'Internal storage/Documents/KeyVault';
    final core = _FakeCore()
      ..cloudProvider = 'folder'
      ..cloudStatus = 'synced'
      ..cloudFolderPath = 'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FKeyVault'
      ..cloudAccountLabel = 'Internal storage/Documents/KeyVault'
      ..cloudLastSyncedMs = DateTime(2026, 12, 23, 12).millisecondsSinceEpoch;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: core,
        settings: settings,
        biometrics: bio,
        vaultPath: path,
        lightOnly: true,
        trackIdle: false,
        motion: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(bio.reveals, 1);
    expect(find.text('All Items'), findsWidgets);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.tap(find.text('Cloud Sync'));
    await tester.pump();
    expect(find.text('Local Folder'), findsWidgets);
    expect(find.text('Internal storage/Documents/KeyVault'), findsWidgets);
    expect(find.text('Synced'), findsWidgets);
    expect(find.text('Not synced yet'), findsNothing);
  });

  testWidgets('a system picker does not lock the vault when leaving', (
    tester,
  ) async {
    final settings = SettingsStore.memory()..lockOnLeave = true;
    var now = DateTime(2026, 1, 1, 12);
    final controller = VaultController(
      core: _FakeCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: '/tmp/keyvault-picker-missing.keyvault',
      trackIdle: false,
      now: () => now,
    );
    controller.phase = VaultPhase.ready;
    final gate = Completer<void>();
    final picker = controller.runWithAutoLockSuppressed(() => gate.future);
    controller.noteLeaveDuringGrace();
    expect(controller.finishPendingLeave(), isFalse);
    expect(controller.phase, VaultPhase.ready);
    gate.complete();
    await picker;
    expect(controller.phase, VaultPhase.ready);
    now = now.add(const Duration(seconds: 2));
    expect(controller.finishPendingLeave(), isTrue);
    expect(controller.phase, isNot(VaultPhase.ready));
    controller.cancelPendingLeave();
  });

  testWidgets('a background during the biometric pause locks when it ends', (
    tester,
  ) async {
    final settings = SettingsStore.memory()..lockOnLeave = true;
    var now = DateTime(2026, 1, 1, 12);
    final controller = VaultController(
      core: _FakeCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: '/tmp/keyvault-grace-missing.keyvault',
      trackIdle: false,
      now: () => now,
    );
    controller.phase = VaultPhase.ready;
    controller.beginBiometricGrace();
    controller.noteLeaveDuringGrace();
    expect(controller.finishPendingLeave(), isFalse);
    expect(controller.phase, VaultPhase.ready);
    now = now.add(const Duration(seconds: 2));
    expect(controller.finishPendingLeave(), isTrue);
    expect(controller.phase, isNot(VaultPhase.ready));
    controller.cancelPendingLeave();
    controller.phase = VaultPhase.ready;
    controller.beginBiometricGrace();
    controller.noteLeaveDuringGrace();
    now = now.add(const Duration(milliseconds: 200));
    controller.cancelPendingLeave();
    expect(controller.phase, VaultPhase.ready);
  });

  testWidgets('a biometric lockout keeps the key and stops auto-prompting', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-bio-lockout');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/vault.keyvault';
    File(path).writeAsStringSync('present');
    final bio = _ScriptedBiometric([
      BiometricOutcome.lockout,
      BiometricOutcome.cancelled,
    ]);
    final settings = SettingsStore.memory()
      ..languageCode = 'en'
      ..biometricEnabled = true;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: _FakeCore(),
        settings: settings,
        biometrics: bio,
        vaultPath: path,
        lightOnly: true,
        trackIdle: false,
        motion: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(bio.reveals, 1);
    expect(settings.biometricEnabled, isTrue);
    expect(bio.clears, 0);
    expect(find.byTooltip('Retry biometric unlock'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    await tester.pump(const Duration(milliseconds: 400));
    expect(bio.reveals, 1);
  });

  testWidgets('immediate auto-lock waits one idle tick after unlock', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-idle');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/vault.keyvault';
    File(path).writeAsStringSync('present');
    final settings = SettingsStore.memory()
      ..languageCode = 'en'
      ..autoLockSeconds = 0;
    var now = DateTime(2026, 1, 1, 12);

    await tester.binding.setSurfaceSize(const Size(412, 915));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: _FakeCore(),
        settings: settings,
        biometrics: UnavailableBiometric(),
        vaultPath: path,
        lightOnly: true,
        motion: Duration.zero,
        clock: () => now,
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'right-password-ok');
    await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
    await tester.pump();
    expect(find.text('All Items'), findsWidgets);
    expect(find.byTooltip('Add item'), findsOneWidget);

    now = now.add(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('All Items'), findsWidgets);
    expect(find.byTooltip('Add item'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Unlock'), findsWidgets);
    expect(find.text('All Items'), findsNothing);
  });

  testWidgets('erase deletes the vault even when biometric cleanup fails', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('kv-erase');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/vault.keyvault';
    final vault = File(path)..writeAsStringSync('present');
    File('$path.lockout').writeAsStringSync('{"failures":6}');
    final settings = SettingsStore.memory()
      ..languageCode = 'en'
      ..biometricEnabled = true;

    await tester.binding.setSurfaceSize(const Size(412, 915));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      KeyvaultApp(
        key: UniqueKey(),
        core: _CheckingCore(),
        settings: settings,
        biometrics: _ThrowingClearBiometric(),
        vaultPath: path,
        lightOnly: true,
        trackIdle: false,
        motion: Duration.zero,
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'right-password-ok');
    await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
    await tester.pump();
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.tap(find.text('Advanced'));
    await tester.pump();
    final list = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Erase everything'),
      200,
      scrollable: list,
    );
    await tester.tap(find.text('Erase everything'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'wrong-password');
    await tester.tap(find.widgetWithText(TextButton, 'Erase'));
    await tester.pump();
    expect(vault.existsSync(), isTrue);
    expect(File('$path.lockout').existsSync(), isTrue);
    expect(settings.biometricEnabled, isTrue);
    expect(find.text("I'm new"), findsNothing);
    expect(find.text('Erase everything?'), findsOneWidget);
    expect(find.byKey(const Key('erase-vault-error')), findsOneWidget);
    expect(find.text('That master password is not correct.'), findsWidgets);

    await tester.enterText(find.byType(TextField).last, 'right-password-ok');
    await tester.tap(find.widgetWithText(TextButton, 'Erase'));
    await tester.pump();
    expect(vault.existsSync(), isFalse);
    expect(File('$path.lockout').existsSync(), isFalse);
    expect(settings.biometricEnabled, isFalse);
    expect(find.text("I'm new"), findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Vault erased'), findsOneWidget);
  });

  testWidgets('a clipboard read error does not escape the clear timer', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(
      tester,
      screenshot: 'detail',
      lightOnly: true,
      clipboardClearSeconds: 1,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          throw PlatformException(code: 'clipboard');
        }
        return null;
      },
    );
    await tester.tap(find.byTooltip('Copy password'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Copy password'), findsOneWidget);
  });

  testWidgets('settings switches to liquid glass and can turn the blur off', (
    tester,
  ) async {
    await _pump(tester, screenshot: 'settings', lightOnly: false);
    await _scrollTap(tester, 'Appearance');
    await tester.pump();
    expect(find.text('Reduce transparency'), findsOneWidget);
    expect(find.textContaining('70%'), findsNothing);
    final reduce = tester.getSemantics(
      find.bySemanticsLabel('Reduce transparency'),
    );
    expect(
      reduce,
      matchesSemantics(
        label: 'Reduce transparency',
        hint: 'Blur the glass much more (70%) so the background still shows through. List rows skip the blur. High contrast does this too.',
        hasToggledState: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Liquid Glass'));
    await tester.pump();
    expect(find.byKey(const Key('vault-glass')), findsOneWidget);

    await tester.tap(find.text('Reduce transparency'));
    await tester.pump();
    expect(find.byKey(const Key('vault-glass')), findsOneWidget);
    expect(find.text('Liquid Glass'), findsWidgets);

    await tester.tap(find.text('Dark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Light').last);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );
    expect(
      Theme.of(tester.element(find.byKey(const Key('vault-glass')))).brightness,
      Brightness.light,
    );
  });

  testWidgets('the add button floats in a notched bar and keeps its place', (
    tester,
  ) async {
    Future<void> check() async {
      expect(find.byKey(const Key('vault-bar')), findsOneWidget);
      final add = tester.getRect(find.byTooltip('Add item'));
      final bar = tester.getRect(find.byKey(const Key('vault-bar')));
      expect(add.width, closeTo(kAddButtonSize, 1));
      expect(add.height, closeTo(kAddButtonSize, 1));
      expect(add.center.dx, closeTo(bar.center.dx, 1));
      expect(add.top, closeTo(bar.top + kAddButtonTop, 1));
      final path = notchedPillPath(Rect.fromLTWH(0, 0, bar.width, bar.height));
      final localX = add.center.dx - bar.left;
      final gapY = add.bottom - bar.top + 3;
      expect(path.contains(Offset(localX, gapY)), isFalse);
      expect(path.contains(Offset(localX, add.bottom - bar.top + 14)), isTrue);
      expect(path.contains(Offset(bar.width * 0.15, 12)), isTrue);
    }

    await _pump(tester, screenshot: 'list', lightOnly: false);
    await check();
    await _pump(
      tester,
      screenshot: 'list',
      lightOnly: false,
      liquidGlass: true,
    );
    await check();
  });

  test('glass strength constants stay easy to tune', () {
    expect(kGlassTintOpacity, inInclusiveRange(0.05, 0.15));
    expect(kGlassBlurSigmaFull, 30);
    expect(kGlassBlurPercentNormal, inInclusiveRange(0.10, 0.15));
    expect(kGlassBlurPercentReduced, 0.70);
    expect(kGlassBlurSigma, 4);
    expect(kGlassBlurSigmaReduced, 21);
    expect(
      kGlassBlurSigma / kGlassBlurSigmaFull,
      closeTo(kGlassBlurPercentNormal, 0.0001),
    );
    expect(
      kGlassBlurSigmaReduced / kGlassBlurSigmaFull,
      closeTo(kGlassBlurPercentReduced, 0.0001),
    );
    expect(glassBlurSigma(reduced: false), kGlassBlurSigma);
    expect(glassBlurSigma(reduced: true), kGlassBlurSigmaReduced);
    expect(
      glassSurfaceColor(kGlassTint, brightness: Brightness.dark),
      kDarkGlassFill,
    );
    expect(kDarkGlassFill, const Color(0xFF101012));
    expect(
      glassSurfaceColor(kGlassTintLight, brightness: Brightness.light).a,
      closeTo(1.0, 0.001),
    );
    expect(kGlassTint, const Color(0xFFFFFFFF));
    expect(kGlassTintLight, const Color(0xFFFFFFFF));
    for (final color in [
      kGlassTint,
      kDarkGlass.onSurface,
      kDarkGlass.onSurfaceVariant,
      kDarkGlass.rimLight,
      kDarkGlass.rimShade,
      ...kDarkGlass.backdrop,
    ]) {
      expect(color.r, color.g);
      expect(color.g, color.b);
    }
    for (final stop in kDarkGlass.backdrop) {
      expect(stop, const Color(0xFF000000));
    }
    expect(kGlassLightTintOpacity, inInclusiveRange(0.55, 1.0));
    for (final stop in kLightGlass.backdrop) {
      expect(stop.g, lessThanOrEqualTo(math.max(stop.r, stop.b) + 0.004));
    }
    for (final shadow in kLightGlass.shadows) {
      expect(shadow.color.r, shadow.color.g);
      expect(shadow.color.g, shadow.color.b);
    }
  });

  test('glass text stays at WCAG AA in both modes and both strengths', () {
    final blends = <(GlassPalette, Color)>[
      (
        kDarkGlass,
        glassSurfaceColor(kDarkGlass.tint, brightness: Brightness.dark),
      ),
      (
        kLightGlass,
        glassSurfaceColor(kLightGlass.tint, brightness: Brightness.light),
      ),
    ];
    for (final (palette, overlay) in blends) {
      for (final stop in palette.backdrop) {
        final surface = Color.alphaBlend(overlay, stop);
        for (final ink in [
          palette.onSurface,
          palette.onSurfaceVariant,
          palette.primary,
        ]) {
          expect(
            contrastRatio(ink, surface),
            greaterThanOrEqualTo(4.5),
            reason: '${ink.toARGB32()} on ${surface.toARGB32()}',
          );
        }
      }
    }
  });

  testWidgets('reduce transparency keeps the normal tint and a heavier blur', (
    tester,
  ) async {
    await _pump(
      tester,
      screenshot: 'list',
      lightOnly: false,
      liquidGlass: true,
      reduceTransparency: true,
    );
    final chrome = Theme.of(
      tester.element(find.byKey(const Key('vault-glass'))),
    ).extension<VaultChrome>()!;
    expect(chrome.glass, isTrue);
    expect(chrome.reduced, isTrue);
    expect(glassBlurSigma(reduced: chrome.reduced), kGlassBlurSigmaReduced);
    expect(glassBlurSigma(reduced: false), kGlassBlurSigma);
  });

  testWidgets('sharing asks for a fingerprint or the master password', (
    tester,
  ) async {
    final core = _FakeCore();
    final bio = _ScriptedBiometric([
      BiometricOutcome.cancelled,
      BiometricOutcome.success,
      BiometricOutcome.cancelled,
    ]);
    await _pump(
      tester,
      screenshot: 'settings',
      lightOnly: false,
      liquidGlass: true,
      locale: const Locale('en'),
      core: core,
      biometrics: bio,
      biometric: true,
    );
    await tester.tap(find.text('Sharing keys'));
    await tester.pump(const Duration(milliseconds: 400));
    await _scrollTap(tester, 'Share an item');
    await tester.tap(find.text('Example Bank'));
    await tester.pump();
    await _reveal(tester, find.text('Bo'));
    await tester.tap(find.text('Bo'));
    await tester.pump();
    await _reveal(tester, find.text('Create share'));
    await tester.tap(find.text('Create share'));
    await tester.pump();
    expect(core.seals, 0);
    expect(find.text('Master password'), findsNothing);

    await tester.tap(find.text('Create share'));
    await tester.pump();
    expect(core.seals, 1);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await _scrollTap(tester, 'Import a shared item');
    await tester.tap(find.text('Add to vault'));
    await tester.pump();
    expect(core.imports, 0);

    final picker = _SavePicker();
    final previous = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previous);
    await _pump(
      tester,
      screenshot: 'settings',
      lightOnly: false,
      liquidGlass: true,
      locale: const Locale('en'),
      core: core,
    );
    await tester.tap(find.text('Sharing keys'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Export as file'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).last, 'nope');
    await tester.tap(find.widgetWithText(TextButton, 'Unlock').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('That master password is not correct.'), findsOneWidget);
    expect(picker.saves, 0);
    await tester.enterText(find.byType(TextField).last, 'right-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(picker.saves, 1);
    expect(find.text('Master password'), findsNothing);
  });

  testWidgets(
    'writes the product glass screenshots',
    (tester) async {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      final dir = Platform.environment['KEYVAULT_GLASS_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await _loadPreviewFonts(tester);

      Future<void> shootList({
        required String name,
        required bool light,
        required bool reduced,
      }) async {
        await _pump(
          tester,
          screenshot: 'list',
          lightOnly: false,
          liquidGlass: true,
          light: light,
          reduceTransparency: reduced,
          locale: const Locale('en'),
        );
        await tester.pump();
        await _savePng(tester, '$dir/$name');
        _expectPngSize(File('$dir/$name'), 412, 915);
      }

      await shootList(name: 'all-items-dark.png', light: false, reduced: false);
      await shootList(name: 'all-items-light.png', light: true, reduced: false);
      await shootList(
        name: 'all-items-dark-reduced.png',
        light: false,
        reduced: true,
      );
      await shootList(
        name: 'all-items-light-reduced.png',
        light: true,
        reduced: true,
      );

      Future<void> shootSettings({
        required String name,
        bool light = false,
      }) async {
        await _pump(
          tester,
          screenshot: 'settings',
          lightOnly: false,
          liquidGlass: true,
          light: light,
          locale: const Locale('en'),
        );
        await tester.pump();
        await _savePng(tester, '$dir/$name');
        _expectPngSize(File('$dir/$name'), 412, 915);
      }

      await shootSettings(name: 'settings-home-dark.png');
      await shootSettings(name: 'settings-home-light.png', light: true);

      Future<void> openPage(String title) async {
        await _pump(
          tester,
          screenshot: 'settings',
          lightOnly: false,
          liquidGlass: true,
          locale: const Locale('en'),
        );
        await tester.tap(find.text(title).last);
        await tester.pump();
      }

      await openPage('Appearance');
      expect(find.text('Reduce transparency'), findsOneWidget);
      expect(find.textContaining('70%'), findsNothing);
      await _savePng(tester, '$dir/general-dark.png');
      _expectPngSize(File('$dir/general-dark.png'), 412, 915);

      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
      );
      await _scrollTap(tester, 'Appearance');
      await _savePng(tester, '$dir/general-light.png');
      _expectPngSize(File('$dir/general-light.png'), 412, 915);

      await openPage('Security');
      expect(find.text('PIN'), findsNothing);
      expect(find.text('Change PIN'), findsNothing);
      final securityList = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Privacy'),
        120,
        scrollable: securityList,
      );
      await tester.drag(securityList, const Offset(0, 80));
      await tester.pump();
      await _savePng(tester, '$dir/security-dark.png');
      await tester.scrollUntilVisible(
        find.text('Clear clipboard after'),
        200,
        scrollable: securityList,
      );
      await tester.pump();
      await _savePng(tester, '$dir/security-dark-2.png');

      await openPage('Autofill');
      expect(find.text('Keyvault keyboard'), findsNothing);
      expect(find.text('Clear keyboard suggestions after'), findsNothing);
      expect(find.text('Auto-copy one-time codes'), findsOneWidget);
      expect(find.text('Autofill using accessibility'), findsNothing);
      expect(find.text('Coming soon'), findsNothing);
      await _savePng(tester, '$dir/autofill-dark.png');
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Autofill'));
      await tester.pump();
      await _savePng(tester, '$dir/autofill-light.png');
      _expectPngSize(File('$dir/autofill-light.png'), 412, 915);

      await openPage('Cloud Sync');
      expect(find.text('Google Drive'), findsOneWidget);
      await _savePng(tester, '$dir/sync-dark.png');
      _expectPngSize(File('$dir/sync-dark.png'), 412, 915);

      await openPage('Advanced');
      expect(find.text('Sharing keys'), findsNothing);
      expect(find.text('Lock now'), findsNothing);
      await _savePng(tester, '$dir/advanced-dark.png');
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      expect(find.text('My sharing key'), findsOneWidget);
      _expectSixWordRows(tester);
      await _savePng(tester, '$dir/sharing-mine-dark.png');
      await _scrollTap(tester, 'Export as file');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Master password'), findsOneWidget);
      expect(find.text('Unlock'), findsWidgets);
      await _savePngOf(
        tester,
        find.text('Master password'),
        '$dir/sharing-confirm-dark.png',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pump();
      await _scrollTap(tester, 'Add a contact');
      await tester.pump();
      expect(find.text('Add a contact'), findsWidgets);
      await _savePng(tester, '$dir/sharing-add-dark.png');
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await _scrollTap(tester, 'Share an item');
      await _reveal(tester, find.text('Bo'));
      await tester.tap(find.text('Bo'));
      await tester.pump();
      await _reveal(tester, find.text('Create share'));
      expect(find.text('Not verified'), findsWidgets);
      expect(find.textContaining('Compare the fingerprint'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create share'),
            )
            .onPressed,
        isNull,
      );
      await _savePng(tester, '$dir/sharing-share-unverified-dark.png');
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await _scrollTap(tester, 'Import a shared item');
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Verified'), findsWidgets);
      await _savePng(tester, '$dir/sharing-import-dark.png');
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      await _savePng(tester, '$dir/sharing-mine-light.png');
      await _scrollTap(tester, 'Share an item');
      await _reveal(tester, find.text('Create share'));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create share'),
            )
            .onPressed,
        isNull,
      );
      await _savePng(tester, '$dir/sharing-share-disabled-light.png');
      await _reveal(tester, find.text('Forum'));
      await tester.tap(find.text('Forum'));
      await tester.pump();
      await _reveal(tester, find.text('Ada'));
      await tester.tap(find.text('Ada'));
      await tester.pump();
      await tester.ensureVisible(find.text('Forum'));
      await tester.pump();
      expect(find.textContaining('Compare the fingerprint'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create share'),
            )
            .onPressed,
        isNotNull,
      );
      await _savePng(tester, '$dir/sharing-share-verified-light.png');
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        locale: const Locale('en'),
        textScale: 1.3,
      );
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      _expectSixWordRows(tester);
      expect(tester.takeException(), isNull);
      await _savePng(tester, '$dir/sharing-mine-1_3-dark.png');
      final expired = _FakeCore()..previewError = 'share_expired';
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        locale: const Locale('en'),
        core: expired,
      );
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      await _scrollTap(tester, 'Import a shared item');
      expect(
        find.text('This share has expired. Ask the sender for a new one.'),
        findsOneWidget,
      );
      await _savePng(tester, '$dir/sharing-expired-dark.png');
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        locale: const Locale('en'),
        core: _CheckingCore(),
      );
      await tester.tap(find.text('Advanced'));
      await tester.pump();
      final eraseList = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Erase everything'),
        200,
        scrollable: eraseList,
      );
      await tester.tap(find.text('Erase everything'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'wrong-password');
      await tester.tap(find.widgetWithText(TextButton, 'Erase'));
      await tester.pump();
      expect(find.text('Erase everything?'), findsOneWidget);
      expect(find.byKey(const Key('erase-vault-error')), findsOneWidget);
      await _savePng(tester, '$dir/advanced-erase-error-dark.png');
      _expectPngSize(File('$dir/advanced-erase-error-dark.png'), 412, 915);

      await openPage('Advanced');
      await tester.tap(find.text('Erase everything'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Erase everything?'), findsOneWidget);
      await _savePngOf(
        tester,
        find.text('Erase everything?'),
        '$dir/erase-confirm-dark.png',
      );

      await openPage('About');
      expect(find.byType(Mh2Mark), findsOneWidget);
      expect(find.text('by MH_2'), findsNothing);
      await _savePng(tester, '$dir/about-dark.png');
      for (final name in [
        'settings-home-dark.png',
        'settings-home-light.png',
        'general-dark.png',
        'security-dark.png',
        'security-dark-2.png',
        'autofill-dark.png',
        'advanced-dark.png',
        'about-dark.png',
        'erase-confirm-dark.png',
      ]) {
        _expectPngSize(File('$dir/$name'), 412, 915);
      }
      await _writeSettingsSheet(tester, dir);

      final device = const MethodChannel('app.keyvault/device');
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          device,
          null,
        ),
      );

      await _pump(
        tester,
        screenshot: 'create',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      await tester.enterText(find.byType(TextField).at(0), 'aaaaaaaaaaaa');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), 'aaaaaaaaaaaa');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create vault'),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.text(
          'This password repeats the same characters. Use a longer mix.',
        ),
        findsOneWidget,
      );
      await _savePng(tester, '$dir/weak-master-dark.png');
      _expectPngSize(File('$dir/weak-master-dark.png'), 412, 915);

      await _pump(
        tester,
        screenshot: 'create',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Create vault'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Check for known breaches?'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      await _savePngOf(
        tester,
        find.text('Check for known breaches?'),
        '$dir/breach-offer-dark.png',
      );
      _expectPngSize(File('$dir/breach-offer-dark.png'), 412, 915);

      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Advanced'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Check compromised passwords'),
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('Check compromised passwords'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Example Bank'), findsOneWidget);
      expect(find.text('Mail'), findsOneWidget);
      expect(
        find.text('2 saved passwords appeared in known breaches.'),
        findsOneWidget,
      );
      await _savePngOf(
        tester,
        find.text('2 saved passwords appeared in known breaches.'),
        '$dir/breach-results-light.png',
      );
      _expectPngSize(File('$dir/breach-results-light.png'), 412, 915);

      await _pump(
        tester,
        screenshot: 'list',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      final itemScroll = find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is ListView && widget.scrollDirection == Axis.vertical,
        ),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Visa'),
        300,
        scrollable: itemScroll,
      );
      await tester.drag(itemScroll.first, const Offset(0, -360));
      await tester.pump();
      await tester.tap(find.text('Visa'));
      await tester.pump();
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('•••• 4242'), findsOneWidget);
      expect(find.text('•••'), findsOneWidget);
      await _savePng(tester, '$dir/card-masked-dark.png');
      _expectPngSize(File('$dir/card-masked-dark.png'), 412, 915);

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        device,
        (call) async => call.method == 'keystore' ? 'strongbox' : null,
      );
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Advanced'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('StrongBox'), findsOneWidget);
      await _savePng(tester, '$dir/advanced-strongbox-dark.png');
      _expectPngSize(File('$dir/advanced-strongbox-dark.png'), 412, 915);

      final unverified = _FakeCore()..previewVerified = false;
      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        locale: const Locale('en'),
        core: unverified,
      );
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      await _scrollTap(tester, 'Import a shared item');
      await tester.tap(find.text('Add to vault'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text(
          'This sender is not verified. Read these six words together before you import.',
        ),
        findsOneWidget,
      );
      expect(find.text('amber'), findsWidgets);
      await _savePngOf(
        tester,
        find.text(
          'This sender is not verified. Read these six words together before you import.',
        ),
        '$dir/sharing-unverified-import-dark.png',
      );
      _expectPngSize(File('$dir/sharing-unverified-import-dark.png'), 412, 915);

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(device, (
        call,
      ) async {
        if (call.method == 'integrity') {
          return {
            'cert': '00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF',
            'root': ['test-keys'],
          };
        }
        return null;
      });
      await _pump(
        tester,
        screenshot: 'list',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text('This copy of Keyvault may have been changed'),
        findsOneWidget,
      );
      expect(
        find.text('The app signature does not match the release build.'),
        findsOneWidget,
      );
      expect(
        find.text('This device shows signs of root access.'),
        findsOneWidget,
      );
      await _savePng(tester, '$dir/tamper-warning-dark.png');
      _expectPngSize(File('$dir/tamper-warning-dark.png'), 412, 915);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        device,
        null,
      );

      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
      );
      await tester.tap(find.text('Sharing keys'));
      await tester.pump();
      await tester.pump();
      await _scrollTap(tester, 'Share an item');
      await _reveal(tester, find.text('Create share'));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create share'),
            )
            .onPressed,
        isNull,
      );
      await _savePng(tester, '$dir/sharing-share-disabled-dark.png');
      await _reveal(tester, find.text('Forum'));
      await tester.tap(find.text('Forum'));
      await tester.pump();
      await _reveal(tester, find.text('Ada'));
      await tester.tap(find.text('Ada'));
      await tester.pump();
      await tester.ensureVisible(find.text('Forum'));
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Create share'),
            )
            .onPressed,
        isNotNull,
      );
      await _savePng(tester, '$dir/sharing-share-verified-dark.png');
    },
    skip: (Platform.environment['KEYVAULT_GLASS_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    'writes the v16 phone screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_PHONE_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      const logical = Size(412, 893);
      const ratio = 1080 / 412;

      Future<void> phone(String name) async {
        await _savePng(tester, '$dir/$name', pixelRatio: ratio);
      }

      await _pump(
        tester,
        screenshot: 'settings',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
        size: logical,
      );
      await tester.tap(find.text('Advanced'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Check compromised passwords'),
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('Check compromised passwords'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Example Bank'), findsOneWidget);
      await _savePngOf(
        tester,
        find.text('Known breaches'),
        '$dir/breach-results-light-phone.png',
        pixelRatio: ratio,
      );

      Future<void> weakCreate({
        required String name,
        required bool light,
        required bool glass,
      }) async {
        await _pump(
          tester,
          screenshot: 'create',
          lightOnly: false,
          liquidGlass: glass,
          light: light,
          locale: const Locale('en'),
          size: logical,
        );
        await tester.enterText(find.byType(TextField).at(0), 'aaaaaaaaaaaa');
        await tester.pump();
        await tester.enterText(find.byType(TextField).at(1), 'aaaaaaaaaaaa');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Create vault'),
              )
              .onPressed,
          isNull,
        );
        await phone(name);
      }

      await weakCreate(
        name: 'create-weak-light-phone.png',
        light: true,
        glass: true,
      );
      await weakCreate(
        name: 'create-weak-dark-phone.png',
        light: false,
        glass: true,
      );
      await weakCreate(
        name: 'create-weak-light-flat-phone.png',
        light: true,
        glass: false,
      );
      await weakCreate(
        name: 'create-weak-dark-flat-phone.png',
        light: false,
        glass: false,
      );

      await _pump(
        tester,
        screenshot: 'create',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
        size: logical,
      );
      expect(find.text('Strong'), findsOneWidget);
      await phone('strength-strong-light-phone.png');

      await _pump(
        tester,
        screenshot: 'list',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
        size: logical,
      );
      expect(find.text('All Items'), findsWidgets);
      await phone('all-items-dark-phone.png');
    },
    skip: (Platform.environment['KEYVAULT_PHONE_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'writes the welcome and about logo screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_AUTOFILL_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await _loadPreviewFonts(tester);
      const logical = Size(412, 893);
      const ratio = 1080 / 412;
      await _pump(
        tester,
        screenshot: 'welcome',
        lightOnly: false,
        liquidGlass: true,
        light: false,
        locale: const Locale('en'),
        size: logical,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(Mh2Mark), findsOneWidget);
      await _savePng(tester, '$dir/welcome-dark.png', pixelRatio: ratio);
      await _pump(
        tester,
        screenshot: 'about',
        lightOnly: false,
        liquidGlass: true,
        light: true,
        locale: const Locale('en'),
        size: logical,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(Mh2Mark), findsOneWidget);
      expect(find.text('Privacy policy'), findsOneWidget);
      await _savePng(tester, '$dir/about-light.png', pixelRatio: ratio);
    },
    skip: (Platform.environment['KEYVAULT_AUTOFILL_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'writes the v17 settings autofill screenshots',
    (tester) async {
      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      final dir = Platform.environment['KEYVAULT_V17_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await _loadPreviewFonts(tester);
      const logical = Size(412, 893);
      const ratio = 1080 / 412;
      const channel = MethodChannel('app.keyvault/autofill');

      Future<void> shoot({
        required bool light,
        required bool enabled,
        required String name,
      }) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            if (call.method == 'status') {
              return enabled;
            }
            return null;
          },
        );
        await _pump(
          tester,
          screenshot: 'settings',
          lightOnly: false,
          liquidGlass: true,
          light: light,
          locale: const Locale('en'),
          size: logical,
        );
        await tester.tap(find.text('Autofill'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Set as autofill service'), findsOneWidget);
        expect(find.text(enabled ? 'On' : 'Off'), findsOneWidget);
        expect(find.text('Auto-copy one-time codes'), findsOneWidget);
        expect(find.text('Autofill using accessibility'), findsNothing);
        expect(find.text('Coming soon'), findsNothing);
        await _savePng(tester, '$dir/$name', pixelRatio: ratio);
      }

      await shoot(
        light: true,
        enabled: false,
        name: 'settings-autofill-light.png',
      );
      await shoot(
        light: false,
        enabled: true,
        name: 'settings-autofill-dark.png',
      );
    },
    skip: (Platform.environment['KEYVAULT_V17_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets('the add sheet keeps notes behind more fields', (tester) async {
    await _pump(tester, screenshot: 'list', size: const Size(412, 900));
    final controller = tester
        .widget<VaultBody>(find.byType(VaultBody))
        .controller;
    showModalBottomSheet<void>(
      context: tester.element(find.byType(VaultBody)),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          AddItemSheet(controller: controller, initialCategory: 'login'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Website or app'), findsOneWidget);
    expect(find.text('Notes'), findsNothing);
    expect(find.byTooltip('Generate password'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('More fields'));
    await tester.pump();
    expect(find.text('Notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the add sheet fits large text', (tester) async {
    await _pump(
      tester,
      screenshot: 'list',
      textScale: 2,
      size: const Size(412, 900),
    );
    final controller = tester
        .widget<VaultBody>(find.byType(VaultBody))
        .controller;
    showModalBottomSheet<void>(
      context: tester.element(find.byType(VaultBody)),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddItemSheet(controller: controller),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Secure note'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'writes the add sheet screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_ADD_SHEET']!;
      Directory(dir).createSync(recursive: true);
      await _loadPreviewFonts(tester);
      const logical = Size(412, 893);
      const ratio = 1080 / 412;

      Future<void> shoot(
        String name, {
        required bool light,
        String? category,
        bool more = false,
        bool discard = false,
        bool keyboard = false,
        bool generator = false,
      }) async {
        await _pump(
          tester,
          screenshot: 'list',
          lightOnly: false,
          liquidGlass: true,
          light: light,
          locale: const Locale('en'),
          size: logical,
        );
        final controller = tester
            .widget<VaultBody>(find.byType(VaultBody))
            .controller;
        if (generator) {
          controller.showGeneratorOptions = true;
          controller.revealPassword = true;
          controller.generatedDraft = controller.generateUsingSettings();
        }
        showModalBottomSheet<void>(
          context: tester.element(find.byType(VaultBody)),
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          barrierColor: const Color(0xA6000000),
          builder: (_) => AddItemSheet(
            controller: controller,
            initialCategory: category,
            startWithMore: more,
            showDiscard: discard,
            previewKeyboard: keyboard,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await _saveView(tester, '$dir/$name', ratio);
      }

      await shoot('types-light.png', light: true);
      await shoot('types-dark.png', light: false);
      await shoot('login-light.png', light: true, category: 'login');
      await shoot('login-dark.png', light: false, category: 'login');
      await shoot(
        'login-keyboard-dark.png',
        light: false,
        category: 'login',
        keyboard: true,
        generator: true,
      );
      await shoot(
        'login-more-dark.png',
        light: false,
        category: 'login',
        more: true,
      );
      await shoot(
        'discard-dark.png',
        light: false,
        category: 'login',
        discard: true,
      );
      await shoot('card-dark.png', light: false, category: 'card');
    },
    skip: (Platform.environment['KEYVAULT_ADD_SHEET'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  group('system back', () {
    final systemPops = <MethodCall>[];

    void recordSystemPops() {
      systemPops.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'SystemNavigator.pop') {
              systemPops.add(call);
            }
            return null;
          });
    }

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> systemBack(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pump();
      // Dialogs, menus, and licence pages animate on the navigator.
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder barTitle(String text) {
      return find.descendant(
        of: find.byType(AppBar),
        matching: find.text(text),
      );
    }

    testWidgets('returns from every settings page, then to All Items', (
      tester,
    ) async {
      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      await _pump(tester, screenshot: 'settings');
      recordSystemPops();
      const pages = [
        'Appearance',
        'Security',
        'Autofill',
        'Cloud Sync',
        'Import from another app',
        'Backup and Emergency Kit',
        'Advanced',
        'About',
      ];
      for (final page in pages) {
        final finder = find.text(page);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            300,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await _reveal(tester, finder.last);
        await tester.tap(finder.last);
        await tester.pump();
        expect(
          barTitle(
            page == 'Import from another app'
                ? 'Import passwords'
                : page == 'Backup and Emergency Kit'
                ? 'Backup and Emergency Kit'
                : page,
          ),
          findsOneWidget,
        );
        await systemBack(tester);
        expect(barTitle('Settings'), findsOneWidget);
        expect(barTitle(page), findsNothing);
      }
      await systemBack(tester);
      expect(barTitle('All Items'), findsOneWidget);
      expect(systemPops, isEmpty);
      await systemBack(tester);
      expect(barTitle('All Items'), findsOneWidget);
      expect(find.text('Unlock'), findsNothing);
      expect(systemPops, hasLength(1));
    });

    testWidgets(
      'the in-app arrow and system back leave Advanced the same way',
      (tester) async {
        await _pump(tester, screenshot: 'settings');
        recordSystemPops();
        await tester.tap(find.text('Advanced'));
        await tester.pump();
        await tester.tap(find.byTooltip('Back'));
        await tester.pump();
        expect(barTitle('Settings'), findsOneWidget);
        await tester.tap(find.text('Advanced'));
        await tester.pump();
        await systemBack(tester);
        expect(barTitle('Settings'), findsOneWidget);
        expect(systemPops, isEmpty);
      },
    );

    testWidgets('steps out of sharing, including add and import', (
      tester,
    ) async {
      await _pump(tester, screenshot: 'settings');
      recordSystemPops();
      await _scrollTap(tester, 'Sharing keys');
      expect(barTitle('My sharing key'), findsOneWidget);
      await _scrollTap(tester, 'Add a contact');
      expect(barTitle('Add a contact'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('My sharing key'), findsOneWidget);
      await _scrollTap(tester, 'Import a shared item');
      expect(barTitle('Import a shared item'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('My sharing key'), findsOneWidget);
      await _scrollTap(tester, 'Share an item');
      expect(barTitle('Share an item'), findsOneWidget);
      await systemBack(tester);
      await systemBack(tester);
      expect(barTitle('Settings'), findsOneWidget);
      expect(systemPops, isEmpty);
    });

    testWidgets('detail shows password history and import lives in settings', (
      tester,
    ) async {
      await _pump(tester, screenshot: 'history');
      expect(find.text('History'), findsOneWidget);
      expect(find.text('3 previous passwords'), findsOneWidget);
      await tester.tap(find.text('History'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PasswordHistorySheet), findsOneWidget);
      expect(find.text('Clear history'), findsOneWidget);
      await systemBack(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PasswordHistorySheet), findsNothing);

      await _pump(tester, screenshot: 'import-sources');
      expect(find.text('Chrome / Google Password Manager'), findsOneWidget);
      expect(find.text('Bitwarden'), findsOneWidget);
      expect(find.text('Enpass'), findsOneWidget);
      expect(find.text('1Password'), findsOneWidget);
      expect(find.text('KeePass / KeePassXC'), findsOneWidget);
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('Encrypted or plain JSON, CSV'), findsOneWidget);
      expect(find.text('Coming soon'), findsNothing);

      await _pump(tester, screenshot: 'import-unlock');
      expect(find.text('Unlock backup'), findsOneWidget);
      expect(find.text('Enpass'), findsOneWidget);
      expect(find.text('vault.enpassbackup'), findsOneWidget);
      expect(find.text('Add keyfile (optional)'), findsOneWidget);
      expect(find.text('Decrypt and preview'), findsOneWidget);

      await _pump(
        tester,
        screenshot: 'import-unlock',
        locale: const Locale('ko'),
      );
      expect(find.text('백업 잠금 해제'), findsOneWidget);
      expect(find.text('키 파일 추가(선택)'), findsOneWidget);

      await _pump(
        tester,
        screenshot: 'import-sources',
        locale: const Locale('ko'),
      );
      expect(find.text('KeePass / KeePassXC'), findsOneWidget);
      expect(find.text('암호화된 보관함(.kdbx)'), findsOneWidget);

      await _pump(tester, screenshot: 'sync-off');
      expect(find.text('Google Drive'), findsOneWidget);
      expect(find.text('Local Folder'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
      await _pump(tester, screenshot: 'sync-connected');
      expect(
        find.text('Cloud File Sync (Google Drive or Device)'),
        findsOneWidget,
      );
      expect(find.text('Sync now'), findsOneWidget);
    });

    testWidgets('closes an item, then its edit form, one level at a time', (
      tester,
    ) async {
      await _pump(tester, screenshot: 'detail');
      recordSystemPops();
      expect(barTitle('Work VPN'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Edit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Edit'));
      await tester.pump();
      expect(barTitle('Edit'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('Work VPN'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('All Items'), findsOneWidget);
      expect(systemPops, isEmpty);
    });

    testWidgets(
      'leaves the generator and an audit list for their tab, then items',
      (tester) async {
        await _pump(tester, screenshot: 'generator');
        recordSystemPops();
        expect(barTitle('Password Generator'), findsOneWidget);
        await systemBack(tester);
        expect(barTitle('Audit'), findsOneWidget);
        await systemBack(tester);
        expect(barTitle('All Items'), findsOneWidget);

        await tester.tap(find.text('Audit'));
        await tester.pump();
        await tester.tap(find.text('Weak'));
        await tester.pump();
        expect(barTitle('Weak'), findsOneWidget);
        await systemBack(tester);
        expect(barTitle('Audit'), findsOneWidget);
        await systemBack(tester);
        expect(barTitle('All Items'), findsOneWidget);
        expect(systemPops, isEmpty);
      },
    );

    testWidgets('clears a browse filter before leaving the tab', (
      tester,
    ) async {
      await _pump(tester, screenshot: 'browse');
      recordSystemPops();
      await tester.tap(find.text('Login'));
      await tester.pump();
      expect(barTitle('Login'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('Browse'), findsOneWidget);
      await systemBack(tester);
      expect(barTitle('All Items'), findsOneWidget);
      expect(systemPops, isEmpty);
    });

    testWidgets('steps back through the add flow', (tester) async {
      await _pump(tester, screenshot: 'items');
      recordSystemPops();
      await tester.tap(find.byTooltip('Add item'));
      await tester.pump();
      await tester.pump(KvMotion.pageEnter);
      expect(find.text('Login'), findsWidgets);
      await tester.tap(find.text('Login'));
      await tester.pump();
      await tester.pump(KvMotion.pageEnter);
      expect(find.text('Save'), findsOneWidget);
      await systemBack(tester);
      await tester.pump();
      await tester.pump(KvMotion.pageEnter);
      expect(find.text('Save'), findsNothing);
      expect(barTitle('All Items'), findsOneWidget);
      expect(systemPops, isEmpty);
    });

    testWidgets('closes a dialog, a menu, and a licence page without leaving', (
      tester,
    ) async {
      await _pump(tester, screenshot: 'settings');
      recordSystemPops();
      await tester.tap(find.text('Advanced'));
      await tester.pump();
      await _scrollTap(tester, 'Erase everything');
      expect(find.text('Erase everything?'), findsOneWidget);
      await systemBack(tester);
      expect(find.text('Erase everything?'), findsNothing);
      expect(barTitle('Advanced'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await _scrollTap(tester, 'About');
      await _scrollTap(tester, 'Release notes');
      expect(find.text('Release notes'), findsWidgets);
      await systemBack(tester);
      expect(barTitle('About'), findsOneWidget);

      await _scrollTap(tester, 'Open source licences');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LicensePage), findsOneWidget);
      await systemBack(tester);
      // The licence page's route keeps its child until the pop transition ends.
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LicensePage), findsNothing);
      expect(barTitle('About'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await systemBack(tester);
      await tester.tap(find.byTooltip('Sort'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Recently changed'), findsOneWidget);
      await systemBack(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Recently changed'), findsNothing);
      expect(barTitle('All Items'), findsOneWidget);
      expect(systemPops, isEmpty);
    });

    testWidgets('system back closes only an open add sheet', (tester) async {
      final controller = VaultController(
        core: _FakeCore(),
        settings: SettingsStore.memory()..languageCode = 'en',
        biometrics: UnavailableBiometric(),
        vaultPath: '/tmp/keyvault-sheet-back.keyvault',
        trackIdle: false,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => AddItemSheet(controller: controller),
                  );
                },
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AddItemSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AddItemSheet), findsNothing);
      expect(find.text('Open sheet'), findsOneWidget);
    });

    testWidgets('lock, welcome, create, and restore', (tester) async {
      final vaultFile = File('/tmp/keyvault-widget-test-missing.keyvault');
      vaultFile.writeAsStringSync('locked');
      addTearDown(() {
        if (vaultFile.existsSync()) {
          vaultFile.deleteSync();
        }
      });
      await _pump(tester, screenshot: 'unlock');
      recordSystemPops();
      expect(find.text('Unlock'), findsWidgets);
      await systemBack(tester);
      expect(find.text('Unlock'), findsWidgets);
      expect(find.text('All Items'), findsNothing);
      expect(systemPops, hasLength(1));
      vaultFile.deleteSync();

      await _pump(tester);
      recordSystemPops();
      expect(find.text("I'm new"), findsOneWidget);
      await systemBack(tester);
      expect(find.text("I'm new"), findsOneWidget);
      expect(systemPops, hasLength(1));

      await _pump(tester, screenshot: 'create');
      recordSystemPops();
      expect(find.text('Create a vault'), findsOneWidget);
      await systemBack(tester);
      expect(find.text("I'm new"), findsOneWidget);
      expect(systemPops, isEmpty);

      await _pump(tester, screenshot: 'restore');
      recordSystemPops();
      expect(find.text('Restore a vault'), findsOneWidget);
      await systemBack(tester);
      expect(find.text("I'm new"), findsOneWidget);
      expect(systemPops, isEmpty);
    });
  });
}

RenderRepaintBoundary _fullBoundary(WidgetTester tester) {
  RenderRepaintBoundary? boundary;
  var best = 0.0;
  for (final object in tester.allRenderObjects) {
    if (object is RenderRepaintBoundary) {
      final area = object.size.width * object.size.height;
      if (area > best) {
        boundary = object;
        best = area;
      }
    }
  }
  if (boundary == null) {
    throw StateError('no repaint boundary');
  }
  return boundary;
}

Future<Color> _pixel(WidgetTester tester, int x, int y) async {
  final boundary = _fullBoundary(tester);
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  final bytes = data!.buffer.asUint8List();
  final i = (y * image!.width + x) * 4;
  final color = Color.fromARGB(
    bytes[i + 3],
    bytes[i],
    bytes[i + 1],
    bytes[i + 2],
  );
  image.dispose();
  return color;
}

Future<({int width, int height, Uint8List rgba})> _rgba(
  WidgetTester tester,
  RenderRepaintBoundary boundary, {
  double pixelRatio = 1,
}) async {
  final image = await tester.runAsync(
    () => boundary.toImage(pixelRatio: pixelRatio),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  final rgba = Uint8List.fromList(data!.buffer.asUint8List());
  final size = (width: image!.width, height: image.height, rgba: rgba);
  image.dispose();
  return size;
}

Uint8List _encodePng(int width, int height, Uint8List rgba) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * width * 4, (y + 1) * width * 4));
  }
  final compressed = ZLibEncoder(level: 1).convert(raw.takeBytes());
  final out = BytesBuilder(copy: false);
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String tag, List<int> data) {
    final name = ascii.encode(tag);
    final body = BytesBuilder(copy: false)
      ..add(name)
      ..add(data);
    final bytes = body.toBytes();
    out.add(_u32(data.length));
    out.add(bytes);
    out.add(_u32(crc32(bytes)));
  }

  final header = BytesBuilder(copy: false)
    ..add(_u32(width))
    ..add(_u32(height))
    ..add(const [8, 6, 0, 0, 0]);
  chunk('IHDR', header.toBytes());
  chunk('IDAT', compressed);
  chunk('IEND', const []);
  return out.toBytes();
}

Uint8List _u32(int value) {
  final data = ByteData(4)..setUint32(0, value);
  return data.buffer.asUint8List();
}

int crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      final mask = -(crc & 1);
      crc = (crc >> 1) ^ (0xEDB88320 & mask);
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

Uint8List _cropRgba({
  required Uint8List rgba,
  required int width,
  required int left,
  required int top,
  required int cropWidth,
  required int cropHeight,
}) {
  final out = Uint8List(cropWidth * cropHeight * 4);
  for (var y = 0; y < cropHeight; y++) {
    final src = ((top + y) * width + left) * 4;
    final dst = y * cropWidth * 4;
    out.setRange(dst, dst + cropWidth * 4, rgba, src);
  }
  return out;
}

Future<void> _saveView(
  WidgetTester tester,
  String path,
  double pixelRatio,
) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer;
  if (layer is! OffsetLayer) {
    throw StateError('render view has no layer');
  }
  final image = await tester.runAsync(
    () => layer.toImage(Offset.zero & view.size, pixelRatio: pixelRatio),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  image!.dispose();
}

Future<void> _savePng(
  WidgetTester tester,
  String path, {
  double pixelRatio = 1,
}) async {
  final shot = await _rgba(
    tester,
    _fullBoundary(tester),
    pixelRatio: pixelRatio,
  );
  File(path).writeAsBytesSync(_encodePng(shot.width, shot.height, shot.rgba));
}

/// Captures the outermost repaint boundary that contains [finder], so a
/// dialog drawn above the page is included.
Future<void> _savePngOf(
  WidgetTester tester,
  Finder finder,
  String path, {
  double pixelRatio = 1,
}) async {
  var node = tester.renderObject(finder).parent;
  RenderRepaintBoundary? boundary;
  while (node != null) {
    if (node is RenderRepaintBoundary) {
      boundary = node;
    }
    node = node.parent;
  }
  final shot = await _rgba(
    tester,
    boundary ?? _fullBoundary(tester),
    pixelRatio: pixelRatio,
  );
  File(path).writeAsBytesSync(_encodePng(shot.width, shot.height, shot.rgba));
}

Future<void> _saveLogoCrop(WidgetTester tester, String path) async {
  const pixelRatio = 3.0;
  final boundary = _fullBoundary(tester);
  final mark = tester.renderObject<RenderBox>(find.byType(Mh2Mark));
  final origin = mark.localToGlobal(Offset.zero, ancestor: boundary);
  final heightPx = (mark.size.height * pixelRatio).round();
  final widthPx = (heightPx * kMh2ViewWidth / kMh2ViewHeight).round();
  final centerX = (origin.dx + mark.size.width / 2) * pixelRatio;
  final top = origin.dy * pixelRatio;
  const pad = 8.0 * pixelRatio;
  final shot = await _rgba(tester, boundary, pixelRatio: pixelRatio);
  final srcLeft = (centerX - widthPx / 2 - pad).round().clamp(
    0,
    shot.width - 1,
  );
  final srcTop = (top - pad).round().clamp(0, shot.height - 1);
  final srcRight = (centerX + widthPx / 2 + pad).round().clamp(
    srcLeft + 1,
    shot.width,
  );
  final srcBottom = (top + heightPx + pad).round().clamp(
    srcTop + 1,
    shot.height,
  );
  final cropWidth = srcRight - srcLeft;
  final cropHeight = srcBottom - srcTop;
  final cropped = _cropRgba(
    rgba: shot.rgba,
    width: shot.width,
    left: srcLeft,
    top: srcTop,
    cropWidth: cropWidth,
    cropHeight: cropHeight,
  );
  File(path).writeAsBytesSync(_encodePng(cropWidth, cropHeight, cropped));
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  final list = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 400, scrollable: list);
  }
  await tester.ensureVisible(finder);
  await tester.pump();
}

Future<void> _scrollTap(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pump();
}

void _expectSixWordRows(WidgetTester tester) {
  const words = ['river', 'stone', 'cedar', 'maple', 'brook', 'dune'];
  final rects = [for (final word in words) tester.getRect(find.text(word))];
  for (var i = 1; i < 3; i++) {
    expect(rects[i].top, closeTo(rects[0].top, 1));
  }
  for (var i = 4; i < 6; i++) {
    expect(rects[i].top, closeTo(rects[3].top, 1));
  }
  expect(rects[3].top, greaterThan(rects[0].bottom - 1));
}

Future<void> pumpKeyvaultUnlocked(
  WidgetTester tester, {
  bool light = false,
  bool liquidGlass = false,
  bool lockOnLeave = true,
  int autoLockSeconds = 60,
  Size size = const Size(412, 915),
  DateTime Function()? clock,
}) async {
  final vaultFile = File(
    '/tmp/keyvault-leave-${identityHashCode(tester)}.keyvault',
  );
  vaultFile.writeAsStringSync('present');
  addTearDown(() {
    if (vaultFile.existsSync()) {
      vaultFile.deleteSync();
    }
  });
  await tester.binding.setSurfaceSize(size);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final settings = SettingsStore.memory()
    ..languageCode = 'en'
    ..liquidGlass = liquidGlass
    ..theme = light ? AppThemeChoice.light : AppThemeChoice.dark
    ..lockOnLeave = lockOnLeave
    ..autoLockSeconds = autoLockSeconds;
  await tester.pumpWidget(
    KeyvaultApp(
      key: UniqueKey(),
      core: _FakeCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: vaultFile.path,
      lightOnly: false,
      trackIdle: false,
      motion: Duration.zero,
      clock: clock,
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> pumpKeyvaultForPreview(
  WidgetTester tester, {
  required String screenshot,
  required bool light,
  Locale locale = const Locale('en'),
  Size size = const Size(412, 915),
  List<ui.DisplayFeature> displayFeatures = const [],
  bool liquidGlass = true,
  Duration motion = Duration.zero,
}) {
  final vaultFile = File('/tmp/keyvault-widget-test-missing.keyvault');
  if (screenshot == 'unlock' ||
      screenshot == 'unlock-recovery' ||
      screenshot == 'hardware-tap' ||
      screenshot == 'fold-cover-locked') {
    vaultFile.writeAsStringSync('lock');
  } else if (vaultFile.existsSync()) {
    vaultFile.deleteSync();
  }
  return _pump(
    tester,
    screenshot: screenshot == 'fold-cover-locked' ? 'unlock' : screenshot,
    lightOnly: false,
    liquidGlass: liquidGlass,
    light: light,
    locale: locale,
    size: size,
    displayFeatures: displayFeatures,
    motion: motion,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  Locale? locale,
  _FakeCore? core,
  String? screenshot,
  double textScale = 1,
  TextDirection? direction,
  Size size = const Size(412, 915),
  List<ui.DisplayFeature> displayFeatures = const [],
  bool lightOnly = true,
  bool liquidGlass = false,
  bool light = false,
  bool reduceTransparency = false,
  String? stagedRestore,
  int? clipboardClearSeconds,
  BiometricStore? biometrics,
  bool biometric = false,
  Duration motion = Duration.zero,
}) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.displayFeatures = displayFeatures;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetDisplayFeatures();
    tester.binding.setSurfaceSize(null);
  });
  final vaultFile = File('/tmp/keyvault-widget-test-missing.keyvault');
  if (screenshot == null && vaultFile.existsSync()) {
    vaultFile.deleteSync();
  }
  final settings = SettingsStore.memory()
    ..languageCode = locale?.languageCode
    ..liquidGlass = liquidGlass
    ..reduceTransparency = reduceTransparency
    ..theme = light ? AppThemeChoice.light : AppThemeChoice.dark
    ..biometricEnabled = biometric;
  if (clipboardClearSeconds != null) {
    settings.clipboardClearSeconds = clipboardClearSeconds;
  }
  final fake = core ?? _FakeCore();
  if (screenshot == 'v271-conflicts') {
    fake.seedPreviewConflict();
  }
  if (screenshot == 'hardware-keys' || screenshot == 'hardware-tap') {
    fake.hardwareRequired = true;
    fake.hardwareKeys = [
      HardwareKeyInfo(
        id: 'hw-1',
        nickname: 'YubiKey 5 NFC',
        transport: 'nfc',
        createdAt: DateTime.utc(2026, 12, 21).millisecondsSinceEpoch,
        credentialId: Uint8List.fromList(const [1, 2, 3, 4]),
        salt: Uint8List(32),
      ),
      HardwareKeyInfo(
        id: 'hw-2',
        nickname: 'Backup USB-C',
        transport: 'usb',
        createdAt: DateTime.utc(2026, 12, 21).millisecondsSinceEpoch,
        credentialId: Uint8List.fromList(const [5, 6, 7, 8]),
        salt: Uint8List(32),
      ),
    ];
  }
  await tester.pumpWidget(
    KeyvaultApp(
      key: UniqueKey(),
      core: fake,
      settings: settings,
      biometrics: biometrics ?? UnavailableBiometric(),
      vaultPath: '/tmp/keyvault-widget-test-missing.keyvault',
      screenshot: screenshot,
      lightOnly: lightOnly,
      trackIdle: false,
      motion: motion,
      textScale: textScale,
      forcedDirection: direction,
      stagedRestore: stagedRestore,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

class _ScriptedBiometric implements BiometricStore {
  _ScriptedBiometric(this.outcomes);

  final List<BiometricOutcome> outcomes;
  int reveals = 0;
  int clears = 0;

  @override
  Future<bool> get isAvailable async => true;

  @override
  Future<void> clear() async {
    clears++;
  }

  @override
  Future<bool> protect({
    required String title,
    required String reason,
    required String cancel,
    required Uint8List vaultKey,
  }) async {
    return true;
  }

  @override
  Future<BiometricAttempt> reveal({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    final outcome = outcomes[reveals.clamp(0, outcomes.length - 1)];
    reveals++;
    if (outcome == BiometricOutcome.success) {
      return BiometricAttempt(outcome, Uint8List(32));
    }
    return BiometricAttempt(outcome);
  }
}

class _Stored {
  _Stored({
    required this.id,
    required this.category,
    required this.favorite,
    required this.auditExcluded,
    required this.tags,
    required this.fields,
    this.expiresAt,
    this.travelSafe = false,
    this.customIcon,
    List<AttachmentInfo>? attachments,
    List<CustomFieldValue>? customFields,
  }) : attachments = attachments ?? [],
       customFields = customFields ?? [];

  final String id;
  String category;
  bool favorite;
  bool auditExcluded;
  List<String> tags;
  List<FieldValue> fields;
  String? expiresAt;
  bool travelSafe;
  Uint8List? customIcon;
  List<AttachmentInfo> attachments;
  List<CustomFieldValue> customFields;
}

class _CheckingCore extends _FakeCore {
  _CheckingCore() {
    acceptedPassword = 'right-password-ok';
  }

  @override
  Future<SessionInfo> unlockVault(String path, String password) async {
    if (password != 'right-password-ok') {
      throw Exception('wrong_password');
    }
    return super.unlockVault(path, password);
  }
}

class _ThrowingClearBiometric extends UnavailableBiometric {
  @override
  Future<void> clear() async {
    throw Exception('storage');
  }
}

class _RestoreCore extends _FakeCore {
  bool wrote = false;

  @override
  void restoreBackup(String src, String dest, String password) {
    if (password != 'right-password-ok') {
      throw Exception('wrong_password');
    }
    wrote = true;
  }
}

class _FakeCore implements VaultCore {
  final Map<String, _Stored> _items = {};
  final Map<String, _Stored> _trash = {};
  final Map<String, int> _trashAt = {};
  final List<ConflictView> _conflicts = [];
  final Map<String, List<PasswordHistoryEntry>> _history = {};
  var _seq = 0;
  var seals = 0;
  var imports = 0;
  String? previewError;
  bool previewVerified = true;
  String acceptedPassword = 'right-password';
  bool travelMode = false;
  String cloudProvider = '';
  String cloudStatus = 'not_configured';
  String cloudFolderPath = '';
  String cloudAccountLabel = '';
  int cloudLastSyncedMs = 0;
  final Map<String, Uint8List> _blobs = {};

  @override
  int get minMasterLength => 12;

  @override
  int passwordStrengthFor(String password, List<String> hints) {
    final score = passwordStrength(password);
    final lower = password.toLowerCase();
    for (final hint in hints) {
      final needle = hint.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (needle.length >= 4 &&
          lower.replaceAll(RegExp(r'[^a-z0-9]'), '').contains(needle)) {
        return score < 2 ? score : 2;
      }
    }
    return score;
  }

  @override
  int passwordStrength(String password) {
    if (password.isEmpty || repeatedPassword(password)) {
      return 0;
    }
    if (password.length >= 20) {
      return 4;
    }
    if (password.length >= 16) {
      return 3;
    }
    if (password.length >= 12) {
      return 2;
    }
    return 1;
  }

  @override
  Future<int> breachCount(String password) async =>
      password.contains('pwned') ? 4 : 0;

  @override
  Future<List<String>> breachedItemTitles(BigInt sessionId) async => const [
    'Example Bank',
    'Mail',
  ];

  @override
  Future<SessionInfo> createVault(String path, String password) async {
    if (repeatedPassword(password)) {
      throw Exception('repeated_password');
    }
    if (passwordStrength(password) < 3) {
      throw Exception('weak_password');
    }
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  Future<SessionInfo> unlockVault(String path, String password) async {
    if (hardwareRequired) {
      throw Exception('hardware_required');
    }
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  Future<SessionInfo> unlockWithKey(String path, Uint8List vaultKey) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  void lock(BigInt sessionId) {}

  @override
  Uint8List copyVaultKey(BigInt sessionId) => Uint8List(32);

  @override
  Future<void> changeMasterPassword(
    BigInt sessionId,
    String currentPassword,
    String newPassword,
  ) async {
    if (currentPassword != acceptedPassword) {
      throw Exception('wrong_password');
    }
  }

  @override
  Future<void> resetMasterPassword(
    BigInt sessionId,
    String newPassword,
  ) async {}

  @override
  List<ItemSummary> listItems(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
  }) {
    return [
      for (final item in _items.values)
        if (!travelMode || item.travelSafe) _summary(item),
    ];
  }

  @override
  List<String> listTags(BigInt sessionId) {
    final tags = <String>{};
    for (final item in _items.values) {
      tags.addAll(item.tags);
    }
    return tags.toList()..sort();
  }

  @override
  List<FieldValue> fieldTemplate(String category) {
    final keys = switch (category) {
      'login' => ['title', 'username', 'password', 'url', 'notes', 'totp'],
      'card' => ['title', 'holder', 'number', 'expiry', 'cvv', 'notes'],
      'password' => ['title', 'password', 'notes'],
      'note' => ['title', 'body'],
      'identity' => [
        'title',
        'first_name',
        'last_name',
        'email',
        'phone',
        'address',
        'id_number',
        'notes',
      ],
      'ssh' => [
        'title',
        'comment',
        'public_key',
        'private_key',
        'fingerprint',
        'notes',
      ],
      'api' => ['title', 'provider', 'token', 'scopes', 'environment', 'notes'],
      'wifi' => ['title', 'ssid', 'password', 'security', 'hidden', 'notes'],
      _ => <String>[],
    };
    return [
      for (final key in keys) FieldValue(key: key, value: '', sensitive: false),
    ];
  }

  @override
  String readSecret(BigInt sessionId, String id, String key) {
    final item = _items[id];
    if (item == null) {
      return '';
    }
    for (final field in item.fields) {
      if (field.key == key) {
        return field.value;
      }
    }
    return '';
  }

  @override
  ItemDetail getItem(BigInt sessionId, String id) {
    final item = _items[id]!;
    return ItemDetail(
      id: item.id,
      category: item.category,
      favorite: item.favorite,
      auditExcluded: item.auditExcluded,
      tags: item.tags,
      fields: item.fields,
      revision: BigInt.one,
      modifiedMs: 0,
      expiresAt: item.expiresAt,
      travelSafe: item.travelSafe,
      customIcon: item.customIcon,
      attachments: item.attachments,
      customFields: item.customFields,
    );
  }

  @override
  String saveItem(BigInt sessionId, ItemInput input) {
    final id = input.id ?? 'id-${_seq++}';
    final previous = _items[id];
    String passwordOf(List<FieldValue> fields) {
      for (final field in fields) {
        if (field.key == 'password') {
          return field.value;
        }
      }
      return '';
    }

    if (previous != null) {
      final oldPassword = passwordOf(previous.fields);
      final nextPassword = passwordOf(input.fields);
      if (oldPassword.isNotEmpty && oldPassword != nextPassword) {
        final entries = [...?_history[id]];
        entries.insert(
          0,
          PasswordHistoryEntry(
            replacedMs: DateTime.now().millisecondsSinceEpoch,
            password: oldPassword,
          ),
        );
        if (entries.length > 5) {
          entries.removeRange(5, entries.length);
        }
        _history[id] = entries;
      }
    }
    _items[id] = _Stored(
      id: id,
      category: input.category,
      favorite: input.favorite,
      auditExcluded: input.auditExcluded,
      tags: input.tags,
      fields: input.fields,
      expiresAt: input.expiresAt,
      travelSafe: input.travelSafe,
      customIcon: input.customIcon,
      attachments: previous?.attachments,
      customFields: input.customFields,
    );
    return id;
  }

  @override
  void setFavorite(BigInt sessionId, String id, bool favorite) {
    _items[id]?.favorite = favorite;
  }

  @override
  void setAuditExcluded(BigInt sessionId, String id, bool excluded) {
    _items[id]?.auditExcluded = excluded;
  }

  @override
  void deleteItem(BigInt sessionId, String id) {
    final item = _items.remove(id);
    if (item != null) {
      _trash[id] = item;
      _trashAt[id] = DateTime.now().toUtc().millisecondsSinceEpoch;
    }
  }

  @override
  AuditCounts auditCounts(BigInt sessionId, int nowMs, int maxAgeDays) {
    return const AuditCounts(
      weak: 2,
      reused: 2,
      old: 0,
      totp: 1,
      excluded: 1,
      expiring: 2,
    );
  }

  @override
  List<ItemSummary> auditItems(
    BigInt sessionId,
    String kind,
    int nowMs,
    int maxAgeDays,
  ) {
    String passwordOf(_Stored item) {
      for (final field in item.fields) {
        if (field.key == 'password') {
          return field.value;
        }
      }
      return '';
    }

    final rows = _items.values.where((item) => !item.auditExcluded).toList();
    if (kind == 'weak') {
      return [
        for (final item in rows)
          if (passwordOf(item) == 'password' ||
              (passwordOf(item).isNotEmpty && passwordOf(item).length < 12))
            _summary(item),
      ];
    }
    if (kind == 'identical') {
      final counts = <String, int>{};
      for (final item in rows) {
        final password = passwordOf(item);
        if (password.isEmpty) {
          continue;
        }
        counts[password] = (counts[password] ?? 0) + 1;
      }
      return [
        for (final item in rows)
          if ((counts[passwordOf(item)] ?? 0) > 1) _summary(item),
      ];
    }
    if (kind == 'totp') {
      return [
        for (final item in rows)
          if (item.fields.any(
            (field) => field.key == 'totp' && field.value.isNotEmpty,
          ))
            _summary(item),
      ];
    }
    if (kind == 'excluded') {
      return [
        for (final item in _items.values)
          if (item.auditExcluded) _summary(item),
      ];
    }
    return listItems(sessionId);
  }

  ItemSummary _summary(_Stored item) {
    String value(String key) {
      for (final field in item.fields) {
        if (field.key == key) {
          return field.value;
        }
      }
      return '';
    }

    final subtitle = switch (item.category) {
      'login' => value('username'),
      'identity' => value('email'),
      'wifi' => value('ssid'),
      _ => '',
    };
    return ItemSummary(
      id: item.id,
      title: value('title'),
      subtitle: subtitle,
      url: value('url'),
      category: item.category,
      favorite: item.favorite,
      hasTotp: value('totp').isNotEmpty,
      tags: item.tags,
      revision: BigInt.one,
      modifiedMs: 0,
      expiresAt: item.expiresAt,
      travelSafe: item.travelSafe,
      customIcon: item.customIcon,
      hasAttachments: item.attachments.isNotEmpty,
      expiryBadge: item.expiresAt == null
          ? null
          : (item.category == 'api' || item.category == 'card' ? 'soon' : null),
    );
  }

  @override
  String generatePassword(PasswordRequest request) => 'correct-horse';

  @override
  String generatePassphrase(int words, String separator) =>
      List.filled(words, 'word').join(separator);

  @override
  TotpView totpNow(String secret, int unixSeconds) {
    if (secret.startsWith('GEZDGNBV')) {
      return const TotpView(code: '287082', period: 30, secondsRemaining: 12);
    }
    final hash = secret.codeUnits.fold<int>(
      17,
      (sum, unit) => (sum * 33 + unit) & 0x7fffffff,
    );
    final code = (hash % 1000000).toString().padLeft(6, '0');
    return TotpView(code: code, period: 30, secondsRemaining: 12);
  }

  @override
  void exportVault(BigInt sessionId, String dest) {}

  @override
  void importVault(String src, String dest, String password) {}

  @override
  void restoreBackup(String src, String dest, String password) {}

  @override
  SharingKeyView sharingKey(BigInt sessionId) {
    // Modules from the Rust `qrcode` crate for encode_card([0x11; 32]).
    // `known_card_qr_is_a_real_code` checks that this kind of matrix scans.
    const raw = '''
11111110111111000001101111111
10000010010101101011001000001
10111010011100111110001011101
10111010110000010100101011101
10111010101000100001101011101
10000010101010001011001000001
11111110101010101010101111111
00000000101111011110000000000
10001011101101001011011111001
11001000011011100001110011000
01101110001010010100111001101
00101001000010111110001100011
11101111111011101011000111100
10001001001000000001110011110
00001010111101110100111001001
01100001010111011110001100010
11000010101101001011000110110
10001101000101100001110011110
00011110000010010100111001001
00000100111000111110001100000
11110010000001101011111110101
00000000101100000000100011100
11111110101001110100101011001
10000010010101011110100010001
10111010101111001011111110110
10111010001110100000100111101
10111010010001010100001101011
10000010011001011111011000011
11111110111011001011110010110
''';
    final dark = [
      for (final row in raw.trim().split('\n'))
        for (final cell in row.split('')) cell == '1',
    ];
    return SharingKeyView(
      publicKey: Uint8List.fromList(List<int>.filled(32, 0x11)),
      card: Uint8List.fromList(const [75, 86, 80, 75, 1]),
      hexGroups: 'A1B2 C3D4 E5F6 7890 ABCD EF01 2345 6789',
      words: const ['river', 'stone', 'cedar', 'maple', 'brook', 'dune'],
      qrSize: 29,
      qrDark: dark,
    );
  }

  @override
  List<ContactSummary> listSharingContacts(BigInt sessionId) {
    return const [
      ContactSummary(
        id: 'ada',
        name: 'Ada',
        verified: true,
        hexGroups: '1111 2222 3333 4444 5555 6666 7777 8888',
        words: ['amber', 'iris', 'kelp', 'lotus', 'mango', 'nectar'],
      ),
      ContactSummary(
        id: 'bo',
        name: 'Bo',
        verified: false,
        hexGroups: '9999 AAAA BBBB CCCC DDDD EEEE FFFF 0000',
        words: ['ember', 'flint', 'grove', 'haze', 'quartz', 'willow'],
      ),
    ];
  }

  @override
  String addSharingContact(BigInt sessionId, String name, Uint8List bytes) =>
      'new-contact';

  @override
  void setContactVerified(BigInt sessionId, String contactId, bool verified) {}

  @override
  Future<void> confirmMasterPassword(BigInt sessionId, String password) async {
    if (password != acceptedPassword) {
      throw Exception('wrong_password');
    }
  }

  @override
  SharePackage sealItemForContact(
    BigInt sessionId,
    String itemId,
    String contactId,
    bool omitTotp,
  ) {
    seals++;
    if (itemId == 'huge') {
      return SharePackage(bytes: Uint8List(20), qrSize: 0, qrDark: const []);
    }
    final dark = List<bool>.generate(21 * 21, (i) => i.isEven);
    return SharePackage(bytes: Uint8List(16), qrSize: 21, qrDark: dark);
  }

  @override
  SharePreview previewSharedItem(BigInt sessionId, Uint8List bytes) {
    if (previewError != null) {
      throw Exception(previewError);
    }
    return SharePreview(
      senderName: 'Ada',
      verified: previewVerified,
      known: true,
      alreadyImported: false,
      hexGroups: '1111 2222 3333 4444 5555 6666 7777 8888',
      words: const ['amber', 'iris', 'kelp', 'lotus', 'mango', 'nectar'],
      category: 'login',
      fields: const [
        FieldValue(key: 'title', value: 'Example Bank', sensitive: false),
        FieldValue(key: 'username', value: 'ada@example.com', sensitive: false),
        FieldValue(key: 'password', value: 'secret', sensitive: true),
      ],
    );
  }

  @override
  String importSharedItem(BigInt sessionId, Uint8List bytes) {
    imports++;
    return 'imported';
  }

  @override
  List<PasswordHistoryEntry> passwordHistory(BigInt sessionId, String id) {
    return List<PasswordHistoryEntry>.from(_history[id] ?? const []);
  }

  @override
  void restorePasswordHistory(BigInt sessionId, String id, int index) {
    final entries = [...?_history[id]];
    if (index < 0 || index >= entries.length) {
      throw Exception('not_found');
    }
    final restored = entries.removeAt(index);
    final item = _items[id];
    if (item == null) {
      throw Exception('not_found');
    }
    String current = '';
    for (final field in item.fields) {
      if (field.key == 'password') {
        current = field.value;
      }
    }
    if (current.isNotEmpty) {
      entries.insert(
        0,
        PasswordHistoryEntry(
          replacedMs: DateTime.now().millisecondsSinceEpoch,
          password: current,
        ),
      );
    }
    _history[id] = entries;
    item.fields = [
      for (final field in item.fields)
        if (field.key == 'password')
          FieldValue(key: 'password', value: restored.password, sensitive: true)
        else
          field,
    ];
  }

  @override
  void clearPasswordHistory(BigInt sessionId, String id) {
    _history.remove(id);
  }

  @override
  ImportInspectResult inspectImportFile(String source, Uint8List bytes) {
    final encrypted =
        source == 'keepass' ||
        (bytes.isNotEmpty && bytes.first == 0x03) ||
        String.fromCharCodes(bytes.take(2)) == 'PK';
    return ImportInspectResult(
      encrypted: encrypted,
      needsPassword: encrypted,
      supportsKeyfile: source == 'enpass' || source == 'keepass',
    );
  }

  @override
  ImportPreviewView previewImport(
    BigInt sessionId,
    String source,
    Uint8List bytes,
  ) {
    return ImportPreviewView(
      source: source,
      toAdd: 12,
      duplicates: 3,
      skipped: 2,
      warnings: const [],
      logins: 10,
      cards: 1,
      identities: 1,
      notes: 0,
    );
  }

  @override
  ImportPreviewView previewImportWithPassword(
    BigInt sessionId,
    String source,
    Uint8List bytes,
    String password,
    Uint8List keyfileBytes,
  ) {
    if (password != 'right-password') {
      throw Exception('wrong_password');
    }
    return previewImport(sessionId, source, bytes);
  }

  @override
  ImportResultView commitImport(BigInt sessionId, bool updateDuplicates) {
    return commitImportPolicy(
      sessionId,
      updateDuplicates ? 'replace' : 'skip',
    );
  }

  @override
  ImportResultView commitImportPolicy(BigInt sessionId, String policy) {
    return ImportResultView(
      added: policy == 'keep' ? 15 : 12,
      updated: policy == 'replace' ? 3 : 0,
      skipped: policy == 'skip' ? 5 : 2,
    );
  }

  @override
  String detectImportFormat(Uint8List bytes, String filename) {
    final name = filename.toLowerCase();
    if (name.contains('samsung')) return 'samsung';
    if (name.contains('bitwarden')) return 'bitwarden';
    if (name.contains('1password') || name.endsWith('.1pux')) {
      return 'onepassword';
    }
    return 'chrome';
  }

  @override
  void exportKvbackup(BigInt sessionId, String dest, String password) {
    File(dest).writeAsBytesSync(const [0x4b, 0x56, 0x42, 0x4b]);
  }

  @override
  void restoreKvbackup(
    String src,
    String dest,
    String backupPassword,
    String masterPassword,
  ) {
    if (backupPassword != 'backup-password-1' ||
        masterPassword != 'Screenshot-demo-password-1') {
      throw Exception('wrong_password');
    }
  }

  @override
  bool looksLikeKvbackup(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x4b &&
      bytes[1] == 0x56 &&
      bytes[2] == 0x42 &&
      bytes[3] == 0x4b;

  @override
  bool deleteExportFile(String path) => false;

  @override
  bool travelModeEnabled(BigInt sessionId) => travelMode;

  @override
  void setTravelMode(BigInt sessionId, bool enabled) {
    travelMode = enabled;
  }

  @override
  void setTravelSafe(BigInt sessionId, String id, bool travelSafe) {
    _items[id]?.travelSafe = travelSafe;
  }

  @override
  List<ItemSummary> expiringItems(BigInt sessionId, int nowMs, int leadDays) {
    final rows = [
      for (final item in _items.values)
        if ((!travelMode || item.travelSafe) &&
            item.expiresAt != null &&
            item.expiresAt!.isNotEmpty)
          _summary(item),
    ];
    rows.sort((a, b) => (a.expiresAt ?? '').compareTo(b.expiresAt ?? ''));
    return rows;
  }

  @override
  ExpiryStatus expiryStatus(String expiresAt, int nowMs) {
    final date = DateTime.tryParse(expiresAt);
    if (date == null) {
      throw Exception('invalid_input');
    }
    final today = DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true);
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return ExpiryStatus(
      expiresAt: expiresAt,
      daysRemaining: days,
      expired: days < 0,
    );
  }

  @override
  AttachmentUsage attachmentUsage(BigInt sessionId) {
    var used = 0;
    for (final item in _items.values) {
      for (final attachment in item.attachments) {
        used += attachment.sizeBytes.toInt();
      }
    }
    return AttachmentUsage(
      usedBytes: BigInt.from(used),
      limitBytes: BigInt.from(100 * 1024 * 1024),
    );
  }

  @override
  AttachmentInfo addAttachment(
    BigInt sessionId,
    String itemId,
    String filename,
    Uint8List bytes,
  ) {
    final item = _items[itemId]!;
    final info = AttachmentInfo(
      id: 'att-${_seq++}',
      filename: filename,
      mimeType: filename.endsWith('.png')
          ? 'image/png'
          : filename.endsWith('.jpg') || filename.endsWith('.jpeg')
          ? 'image/jpeg'
          : 'text/plain',
      sizeBytes: BigInt.from(bytes.length),
      sha256: '00',
      createdAt: 0,
    );
    item.attachments.add(info);
    _blobs[info.id] = bytes;
    return info;
  }

  @override
  void deleteAttachment(BigInt sessionId, String itemId, String attachmentId) {
    _items[itemId]?.attachments.removeWhere((row) => row.id == attachmentId);
    _blobs.remove(attachmentId);
  }

  @override
  Uint8List readAttachment(
    BigInt sessionId,
    String itemId,
    String attachmentId,
  ) {
    return _blobs[attachmentId] ?? Uint8List(0);
  }

  @override
  List<String> liveAttachmentIds(BigInt sessionId) {
    return [
      for (final item in _items.values)
        for (final attachment in item.attachments) attachment.id,
    ];
  }

  @override
  void copyAttachments(BigInt sessionId, String destVault) {}

  @override
  Uint8List buildSyncManifest(BigInt sessionId, int nowMs) {
    return Uint8List.fromList(const [0x4b, 0x56, 0x53, 0x4d, 2, 0]);
  }

  @override
  String? iconBareHost(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    var rest = trimmed;
    final scheme = rest.indexOf('://');
    if (scheme >= 0) {
      rest = rest.substring(scheme + 3);
    }
    final at = rest.indexOf('@');
    if (at >= 0) {
      rest = rest.substring(at + 1);
    }
    rest = rest.split(RegExp(r'[/?#]')).first;
    final colon = rest.lastIndexOf(':');
    if (colon > 0 && int.tryParse(rest.substring(colon + 1)) != null) {
      rest = rest.substring(0, colon);
    }
    rest = rest.toLowerCase();
    if (!rest.contains('.') ||
        rest == 'localhost' ||
        rest.endsWith('.local') ||
        rest.endsWith('.internal') ||
        rest.endsWith('.lan')) {
      return null;
    }
    return rest;
  }

  @override
  Future<Uint8List?> websiteIcon({
    required String url,
    required String cacheDir,
    required bool allowNetwork,
  }) async {
    if (!allowNetwork) {
      return websiteIconCache[url] ?? websiteIconCache[iconBareHost(url) ?? ''];
    }
    return websiteIconCache[url] ??
        websiteIconCache[iconBareHost(url) ?? ''] ??
        kTestIconPng;
  }

  @override
  void clearIconCache(String cacheDir) {
    websiteIconCache.clear();
    clearedIconCache = true;
  }

  bool hasRecovery = false;

  @override
  Future<SessionInfo> unlockVaultWithRecovery(
    String path,
    String recoveryKey,
  ) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  VaultSecurityInfo vaultSecurity(BigInt sessionId) {
    return VaultSecurityInfo(
      formatV2: true,
      kdfMKib: 65536,
      kdfT: 3,
      kdfP: 4,
      kdfPreset: 'standard',
      hasRecoveryKey: hasRecovery,
      hardwareRequired: hardwareRequired,
      hardwareKeys: hardwareKeys,
    );
  }

  bool hardwareRequired = false;
  List<HardwareKeyInfo> hardwareKeys = [];

  @override
  Future<SessionInfo> unlockVaultWithHardware(
    String path,
    String password,
    Uint8List credentialId,
    Uint8List hmacSecret,
  ) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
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
    if (password != acceptedPassword) {
      throw Exception('wrong_password');
    }
    hardwareRequired = true;
    hardwareKeys = [
      ...hardwareKeys,
      HardwareKeyInfo(
        id: 'hw-${hardwareKeys.length + 1}',
        nickname: nickname,
        transport: transport,
        createdAt: 1,
        credentialId: credentialId,
        salt: salt,
      ),
    ];
  }

  @override
  Future<void> removeHardwareKey(
    BigInt sessionId,
    String password,
    String slotId,
  ) async {
    if (password != acceptedPassword) {
      throw Exception('wrong_password');
    }
    hardwareKeys = [
      for (final key in hardwareKeys)
        if (key.id != slotId) key,
    ];
    hardwareRequired = hardwareKeys.isNotEmpty;
  }

  @override
  Future<void> setHardwareRequired(
    BigInt sessionId,
    String password,
    bool required,
  ) async {
    hardwareRequired = required;
  }

  @override
  void rememberHardwareSecret(
    BigInt sessionId,
    Uint8List credentialId,
    Uint8List hmacSecret,
  ) {}

  @override
  Uint8List hardwareCtapStart(
    String kind,
    Uint8List credentialId,
    Uint8List salt,
  ) => Uint8List(0);

  @override
  Uint8List hardwareCtapSalt() => Uint8List(32);

  @override
  CtapStepView hardwareCtapFeed(Uint8List response, String pin) {
    return CtapStepView(
      done: true,
      command: Uint8List(0),
      credentialId: Uint8List.fromList(const [1, 2, 3]),
      hmacSecret: Uint8List(32),
      transportHint: '',
    );
  }

  @override
  VaultSecurityInfo inspectVaultSecurity(String path) =>
      vaultSecurity(_session);

  @override
  Future<RecoveryKeyReveal> generateRecoveryKey(
    BigInt sessionId,
    String password,
  ) async {
    if (password != acceptedPassword && password != 'preview') {
      throw Exception('wrong_password');
    }
    hasRecovery = true;
    return encodeRecoveryQr(
      'D6R4-0N3S-7K2M-9QWP-H4TX-B8YJ-C5VA-E1FG-2N6R-K9MD-3QWH-P7TX-B4YJ-C8',
    );
  }

  @override
  Uint8List normalizeCustomIcon(Uint8List bytes) {
    if (bytes.length < 8 || bytes[0] != 0x89 || bytes[1] != 0x50) {
      throw Exception('invalid_input');
    }
    return bytes;
  }

  @override
  RecoveryKeyReveal encodeRecoveryQr(String grouped) {
    const bits =
        '111111101111100000000110101111111100000101100101011000011101000001101110100100011010110010001011101101110101110000100100101001011101101110100111000011100110101011101100000100001111110000001001000001111111101010101010101010101111111000000001001100110010100100000000101101110010000100100000001001011101000011010011011000101101100001111000111110110000101101101100000111101011111000011001011000110100100110110100101010011101110010110101110001001101001001001011100010110111110111000001111010111001101010001011000100101000101010110100101101101000010001101110010101111010111001000100000111010111011000101000111100110010101100001001011101110011100011111101000101100101001000111110111010010011011100000101100000000011111001000011000101000010100101000100111000101000000010011001011000101001101100101000100100100101100010111110111110100000000001001010000011110100010100111111101011011001110100101011010100000101001110011100000100011110101110100110000111100010111111110101110101101101010010011101100011101110101011011111001010100001000100000100100011001001011010000000111111101011101010010001111010110';
    return RecoveryKeyReveal(
      grouped: grouped,
      qrSize: 33,
      qrDark: [for (final bit in bits.split('')) bit == '1'],
    );
  }

  @override
  Future<void> upgradeVaultKdf(
    BigInt sessionId,
    String password,
    String preset,
  ) async {}

  @override
  Future<int> benchmarkKdf(String preset) async => 42;

  final Map<String, Uint8List> websiteIconCache = {};
  bool clearedIconCache = false;
  final List<PasskeyInfo> _passkeys = [
    PasskeyInfo(
      credentialId: 'cGFzc2tleS1iYW5r',
      rpId: 'bank.example',
      rpName: 'Example Bank',
      userName: 'ada@example.com',
      userDisplayName: 'Ada',
      algorithm: 'ES256',
      signCount: 3,
      discoverable: true,
      backupEligible: true,
      backupState: true,
      createdAt: DateTime.utc(2026, 11, 2).millisecondsSinceEpoch,
      lastUsedAt: DateTime.utc(2026, 12, 20).millisecondsSinceEpoch,
    ),
    PasskeyInfo(
      credentialId: 'cGFzc2tleS1tYWls',
      rpId: 'mail.example',
      rpName: 'Mail',
      userName: 'ada@example.com',
      userDisplayName: 'Ada',
      algorithm: 'EdDSA',
      signCount: 1,
      discoverable: true,
      backupEligible: true,
      backupState: true,
      createdAt: DateTime.utc(2026, 12, 1).millisecondsSinceEpoch,
    ),
    PasskeyInfo(
      credentialId: 'cGFzc2tleS12cG4',
      rpId: 'vpn.example',
      rpName: 'Work VPN',
      userName: 'ada',
      userDisplayName: 'Ada',
      algorithm: 'ES256',
      signCount: 0,
      discoverable: true,
      backupEligible: true,
      backupState: true,
      createdAt: DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
    ),
  ];

  final Set<String> _unlinkedPasskeys = {};

  void _autoLinkPasskeys() {
    for (var i = 0; i < _passkeys.length; i++) {
      final row = _passkeys[i];
      if (row.linkedItemId != null ||
          _unlinkedPasskeys.contains(row.credentialId)) {
        continue;
      }
      for (final item in _items.values) {
        if (item.category != 'login') {
          continue;
        }
        String url = '';
        String username = '';
        for (final field in item.fields) {
          if (field.key == 'url') {
            url = field.value;
          }
          if (field.key == 'username') {
            username = field.value;
          }
        }
        final host = url
            .replaceFirst('https://', '')
            .replaceFirst('http://', '')
            .split('/')
            .first;
        if (host == row.rpId || host.endsWith('.${row.rpId}')) {
          if (username == row.userName || row.linkedItemId == null) {
            _passkeys[i] = row.copyWith(linkedItemId: item.id);
            if (username == row.userName) {
              break;
            }
          }
        }
      }
    }
  }

  @override
  List<PasskeyInfo> listAllPasskeys(BigInt sessionId) {
    _autoLinkPasskeys();
    return List<PasskeyInfo>.from(_passkeys);
  }

  @override
  List<PasskeyInfo> listPasskeysForRp(BigInt sessionId, String rpId) => [
    for (final row in _passkeys)
      if (row.rpId == rpId) row,
  ];

  @override
  List<PasskeyInfo> listPasskeysForItem(BigInt sessionId, String itemId) {
    final item = _items[itemId];
    if (item == null) {
      return const [];
    }
    String url = '';
    for (final field in item.fields) {
      if (field.key == 'url') {
        url = field.value;
      }
    }
    final host = url
        .replaceFirst('https://', '')
        .replaceFirst('http://', '')
        .split('/')
        .first;
    return [
      for (final row in _passkeys)
        if (row.linkedItemId == itemId ||
            (host.isNotEmpty &&
                (host == row.rpId || host.endsWith('.${row.rpId}'))))
          row,
    ];
  }

  @override
  String createPasskey(
    BigInt sessionId,
    String requestJson,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  }) => '{"id":"preview"}';

  @override
  String getPasskeyAssertion(
    BigInt sessionId,
    String requestJson,
    String credentialId,
    String origin, {
    String? callingPackageSigHash,
    Uint8List? clientDataHash,
  }) => '{"id":"$credentialId"}';

  @override
  void deletePasskey(BigInt sessionId, String credentialId) {
    _passkeys.removeWhere((row) => row.credentialId == credentialId);
  }

  @override
  void linkPasskeyToItem(
    BigInt sessionId,
    String credentialId,
    String? itemId,
  ) {
    final index = _passkeys.indexWhere(
      (row) => row.credentialId == credentialId,
    );
    if (index < 0) {
      throw Exception('not_found');
    }
    if (itemId == null) {
      _unlinkedPasskeys.add(credentialId);
      _passkeys[index] = _passkeys[index].copyWith(clearLink: true);
      return;
    }
    _unlinkedPasskeys.remove(credentialId);
    _passkeys[index] = _passkeys[index].copyWith(linkedItemId: itemId);
  }

  @override
  String cloudStatusJson(BigInt sessionId) =>
      '{"provider":"$cloudProvider","status":"$cloudStatus","auto_sync":false,"last_synced_ms":$cloudLastSyncedMs,"conflict_count":0,"icloud_supported":false,"folder_path":"$cloudFolderPath","account_label":"$cloudAccountLabel"}';

  @override
  void cloudSaveConfigJson(BigInt sessionId, String json) {
    final values = jsonDecode(json) as Map<String, dynamic>;
    final provider = '${values['provider'] ?? ''}';
    if (provider.isNotEmpty) {
      cloudProvider = provider;
      cloudStatus = 'connected';
    }
    final path = '${values['folder_path'] ?? ''}';
    if (path.isNotEmpty) {
      cloudFolderPath = path;
    }
    final label = '${values['account_label'] ?? ''}';
    if (label.isNotEmpty) {
      cloudAccountLabel = label;
    }
  }

  @override
  String cloudOauthStart(BigInt sessionId, String provider) =>
      'https://example.invalid/oauth';

  @override
  Future<void> cloudOauthFinish(BigInt sessionId, String code) async {}

  @override
  String cloudRefreshToken(BigInt sessionId) => '';

  @override
  Future<void> cloudTestConnection(BigInt sessionId) async {}

  @override
  Future<String> cloudSyncNow(BigInt sessionId, int nowMs) async =>
      '{"conflict_count":0,"last_synced_ms":0,"status":"synced"}';

  @override
  void cloudDisconnect(BigInt sessionId) {}

  @override
  Uint8List cloudMergeRemoteBytes(
    BigInt sessionId,
    Uint8List remote,
    int nowMs,
  ) {
    cloudStatus = 'synced';
    return remote.isEmpty ? Uint8List.fromList(const [1, 2, 3, 4]) : remote;
  }

  @override
  Uint8List cloudReadMergedBytes(BigInt sessionId) => Uint8List(0);

  @override
  bool icloudSyncSupported() => false;

  final List<VaultInfo> _vaults = [
    VaultInfo(
      id: 'personal',
      name: 'Personal',
      icon: 'person',
      color: '#1E6AFF',
      path: '/tmp/keyvault-widget-test-missing.keyvault',
      itemCount: 0,
      countKnown: true,
      createdMs: 0,
      isDefault: true,
      unlocked: true,
      sessionId: BigInt.one,
    ),
    VaultInfo(
      id: 'work',
      name: 'Work',
      icon: 'work',
      color: '#14808D',
      path: '/tmp/work.kvault',
      itemCount: 0,
      countKnown: false,
      createdMs: 0,
      isDefault: false,
      unlocked: false,
      sessionId: BigInt.zero,
    ),
  ];

  VaultInfo _withLiveCount(VaultInfo vault) {
    if (vault.isDefault || vault.unlocked) {
      return VaultInfo(
        id: vault.id,
        name: vault.name,
        icon: vault.icon,
        color: vault.color,
        path: vault.path,
        itemCount: _items.length,
        countKnown: true,
        createdMs: vault.createdMs,
        isDefault: vault.isDefault,
        unlocked: vault.unlocked,
        sessionId: vault.sessionId,
      );
    }
    return vault;
  }

  @override
  List<VaultInfo> migrateVaults(String path, {bool localeKo = false}) {
    if (localeKo) {
      _vaults[0] = VaultInfo(
        id: 'personal',
        name: '개인',
        icon: 'person',
        color: '#1E6AFF',
        path: path,
        itemCount: _items.length,
        countKnown: true,
        createdMs: 0,
        isDefault: true,
        unlocked: true,
        sessionId: BigInt.one,
      );
    }
    return listVaults(path);
  }

  @override
  List<VaultInfo> listVaults(String path) => [
    for (final vault in _vaults) _withLiveCount(vault),
  ];

  @override
  VaultInfo activeVault(String path) => _vaults.first;

  @override
  Future<SessionInfo> createExtraVault(
    String path,
    String name,
    String password,
    String icon,
    String color, {
    bool localeKo = false,
  }) async {
    _vaults.add(
      VaultInfo(
        id: 'vault-${_vaults.length}',
        name: name,
        icon: icon,
        color: color,
        path: '$path-$name',
        itemCount: 0,
        countKnown: true,
        createdMs: 0,
        isDefault: false,
        unlocked: true,
        sessionId: BigInt.from(2),
      ),
    );
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  VaultInfo renameVault(
    String path,
    String id,
    String name,
    String icon,
    String color,
  ) {
    final index = _vaults.indexWhere((vault) => vault.id == id);
    final current = _vaults[index];
    final next = VaultInfo(
      id: current.id,
      name: name,
      icon: icon,
      color: color,
      path: current.path,
      itemCount: current.itemCount,
      countKnown: current.countKnown,
      createdMs: current.createdMs,
      isDefault: current.isDefault,
      unlocked: current.unlocked,
      sessionId: current.sessionId,
    );
    _vaults[index] = next;
    return next;
  }

  @override
  void deleteVault(String path, String id, String confirm) {
    if (confirm != id) {
      throw Exception('invalid_input');
    }
    _vaults.removeWhere((vault) => vault.id == id && !vault.isDefault);
  }

  @override
  VaultInfo switchActiveVault(String path, String id) {
    return _vaults.firstWhere((vault) => vault.id == id);
  }

  @override
  void setActiveSession(BigInt sessionId) {}

  @override
  String transferItem(
    BigInt fromSession,
    BigInt toSession,
    String itemId, {
    required bool copy,
  }) {
    if (!copy) {
      _items.remove(itemId);
    }
    return itemId;
  }

  @override
  List<ItemSummary> listItemsSmart(
    BigInt sessionId, {
    String query = '',
    bool favoritesOnly = false,
    String? category,
    String? tag,
    String? smart,
    int nowMs = 0,
  }) {
    final rows = listItems(
      sessionId,
      query: query,
      favoritesOnly: favoritesOnly,
      category: category,
      tag: tag,
    );
    if (smart == null || smart.isEmpty) {
      return rows;
    }
    return [
      for (final row in rows)
        if (_matchesSmart(row, smart)) row,
    ];
  }

  bool _matchesSmart(ItemSummary row, String smart) {
    final item = _items[row.id];
    if (item == null) {
      return false;
    }
    return switch (smart) {
      'weak' => item.fields.any(
        (field) =>
            (field.key == 'password' || field.key == 'token') &&
            field.value.isNotEmpty &&
            passwordStrength(field.value) <= 1,
      ),
      'reused' => false,
      'expiring' =>
        item.expiresAt != null &&
            (item.category == 'card' || item.category == 'api'),
      'totp' =>
        item.fields.any(
              (field) => field.key == 'totp' && field.value.isNotEmpty,
            ) ||
            item.customFields.any((field) => field.kind == 'totp'),
      'attachments' => item.attachments.isNotEmpty,
      _ => true,
    };
  }

  @override
  SshKeyView generateSshEd25519(String comment) {
    return SshKeyView(
      publicOpenssh:
          'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFakePublicKeyForPreviewOnly0001 $comment',
      privateOpenssh: '-----BEGIN OPENSSH PRIVATE KEY-----\nZmFrZQ==\n-----END OPENSSH PRIVATE KEY-----\n',
      fingerprint: 'SHA256:FakeFingerprintForPreviewOnly000000000000',
    );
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
    return Uint8List.fromList('%PDF-1.4 fake'.codeUnits);
  }

  @override
  String vaultPathForId(String path, String id) {
    return _vaults.firstWhere((vault) => vault.id == id).path;
  }

  @override
  OtpAuthView parseOtpauthUri(String uri) {
    final trimmed = uri.trim();
    if (!trimmed.toLowerCase().startsWith('otpauth://totp/')) {
      throw Exception('invalid_input');
    }
    final rest = trimmed.substring('otpauth://totp/'.length);
    final parts = rest.split('?');
    final label = Uri.decodeComponent(parts.first);
    final query = parts.length > 1
        ? Uri.splitQueryString(parts[1])
        : <String, String>{};
    final secret = (query['secret'] ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (secret.isEmpty) {
      throw Exception('invalid_input');
    }
    final split = label.split(':');
    return OtpAuthView(
      secret: secret.toUpperCase(),
      issuer: query['issuer'] ?? (split.length > 1 ? split.first : ''),
      account: split.length > 1 ? split.sublist(1).join(':') : label,
      digits: int.tryParse(query['digits'] ?? '') ?? 6,
      period: int.tryParse(query['period'] ?? '') ?? 30,
      algorithm: (query['algorithm'] ?? 'SHA1').toUpperCase(),
    );
  }

  @override
  QrView wifiItemQr(BigInt sessionId, String id) {
    const size = 25;
    bool finder(int x, int y, int ox, int oy) {
      final dx = x - ox;
      final dy = y - oy;
      if (dx < 0 || dy < 0 || dx > 6 || dy > 6) {
        return false;
      }
      return dx == 0 ||
          dy == 0 ||
          dx == 6 ||
          dy == 6 ||
          (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4);
    }

    return QrView(
      size: size,
      dark: [
        for (var y = 0; y < size; y++)
          for (var x = 0; x < size; x++)
            finder(x, y, 0, 0) ||
                finder(x, y, size - 7, 0) ||
                finder(x, y, 0, size - 7) ||
                ((x * 3 + y * 5 + id.length) % 4 == 0 &&
                    x > 8 &&
                    y > 8 &&
                    x < size - 8 &&
                    y < size - 8),
      ],
    );
  }

  @override
  List<TrashItem> listTrash(BigInt sessionId, int nowMs) {
    return [
      for (final item in _trash.values)
        TrashItem(
          id: item.id,
          title: _titleOf(item),
          category: item.category,
          deletedAt: _trashAt[item.id] ?? nowMs,
          daysRemaining: 30,
        ),
    ];
  }

  String _titleOf(_Stored item) {
    for (final field in item.fields) {
      if (field.key == 'title') {
        return field.value;
      }
    }
    return '';
  }

  @override
  void restoreItem(BigInt sessionId, String id) {
    final item = _trash.remove(id);
    _trashAt.remove(id);
    if (item != null) {
      _items[id] = item;
    }
  }

  @override
  void purgeItem(BigInt sessionId, String id) {
    _trash.remove(id);
    _trashAt.remove(id);
  }

  @override
  int emptyTrash(BigInt sessionId) {
    final count = _trash.length;
    _trash.clear();
    _trashAt.clear();
    return count;
  }

  @override
  List<DuplicateGroupView> findDuplicates(BigInt sessionId) {
    final buckets = <String, List<_Stored>>{};
    for (final item in _items.values) {
      if (item.category != 'login') {
        continue;
      }
      String value(String key) {
        for (final field in item.fields) {
          if (field.key == key) {
            return field.value;
          }
        }
        return '';
      }

      final user = value('username').trim().toLowerCase();
      var host = value('url').trim().toLowerCase();
      host = host.replaceFirst(RegExp(r'^https?://'), '');
      host = host.split('/').first.replaceFirst(RegExp(r'^www\.'), '');
      if (user.isEmpty || host.isEmpty) {
        continue;
      }
      buckets.putIfAbsent('$host\n$user', () => []).add(item);
    }
    return [
      for (final entry in buckets.entries)
        if (entry.value.length > 1)
          DuplicateGroupView(
            key: entry.key,
            host: entry.key.split('\n').first,
            username: entry.key.split('\n').last,
            items: [for (final item in entry.value) _summary(item)],
          ),
    ];
  }

  @override
  String mergeDuplicates(BigInt sessionId, List<String> ids) {
    if (ids.isEmpty) {
      throw Exception('invalid_input');
    }
    final keep = ids.first;
    for (final id in ids.skip(1)) {
      deleteItem(sessionId, id);
    }
    return keep;
  }

  @override
  List<ConflictView> listSyncConflicts(BigInt sessionId) => List.of(_conflicts);

  @override
  void resolveSyncConflict(BigInt sessionId, String id, String choice) {
    _conflicts.removeWhere((conflict) => conflict.id == id);
  }

  void seedPreviewConflict() {
    _conflicts
      ..clear()
      ..add(
        const ConflictView(
          id: 'conflict-1',
          title: 'Example Bank',
          category: 'login',
          fields: [
            ConflictFieldView(
              key: 'title',
              localValue: 'Example Bank',
              remoteValue: 'Example Bank',
              sensitive: false,
            ),
            ConflictFieldView(
              key: 'username',
              localValue: 'ada',
              remoteValue: 'ada@example.com',
              sensitive: false,
            ),
            ConflictFieldView(
              key: 'password',
              localValue: 'local-secret',
              remoteValue: 'synced-secret',
              sensitive: true,
            ),
            ConflictFieldView(
              key: 'url',
              localValue: 'https://bank.example',
              remoteValue: 'https://bank.example/login',
              sensitive: false,
            ),
          ],
        ),
      );
  }
}

class _SavePicker extends FilePickerPlatform {
  int saves = 0;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    saves++;
    return Uri.parse('file:///tmp/keyvault-sharing-key.kvpk');
  }
}

final _session = BigInt.one;

Future<void> _loadPreviewFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final sans = FontLoader('KeyvaultSans')
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
    await sans.load();
    final mono = FontLoader('monospace')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf')
                .readAsBytesSync(),
          ),
        ),
      );
    await mono.load();
    final icons = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    final material = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await material.load();
  });
}

void _expectPngSize(File file, int width, int height) {
  final bytes = file.readAsBytesSync();
  final actualWidth =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final actualHeight =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  expect(actualWidth, width, reason: file.path);
  expect(actualHeight, height, reason: file.path);
}

Future<void> _writeSettingsSheet(WidgetTester tester, String dir) async {
  const shots = <(String, String)>[
    ('settings-home-dark.png', 'Home · dark'),
    ('general-dark.png', 'Appearance'),
    ('security-dark.png', 'Security · auto-lock'),
    ('security-dark-2.png', 'Security · clipboard'),
    ('autofill-dark.png', 'Autofill'),
    ('advanced-dark.png', 'Advanced'),
    ('about-dark.png', 'About'),
    ('erase-confirm-dark.png', 'Erase confirm'),
    ('settings-home-light.png', 'Home · light'),
  ];
  final images = <ui.Image>[];
  for (final shot in shots) {
    final bytes = File('$dir/${shot.$1}').readAsBytesSync();
    final codec = await tester.runAsync(() => ui.instantiateImageCodec(bytes));
    final frame = await tester.runAsync(() => codec!.getNextFrame());
    images.add(frame!.image);
  }
  const phoneW = 280.0;
  const phoneH = 622.0;
  const gap = 12.0;
  const pad = 16.0;
  const caption = 28.0;
  final width = pad * 2 + phoneW * 3 + gap * 2;
  final height = pad * 2 + (caption + phoneH) * 3 + gap * 2;
  await tester.binding.setSurfaceSize(Size(width, height));
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  const titleStyle = TextStyle(
    color: Color(0xFFFFFFFF),
    fontFamily: 'KeyvaultSans',
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  Widget cell(int index) {
    return SizedBox(
      width: phoneW,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: caption,
            child: Text(shots[index].$2, maxLines: 1, style: titleStyle),
          ),
          RawImage(
            image: images[index],
            width: phoneW,
            height: phoneH,
            fit: BoxFit.fill,
          ),
        ],
      ),
    );
  }

  Widget row(int start) {
    return Row(
      children: [
        cell(start),
        const SizedBox(width: gap),
        cell(start + 1),
        const SizedBox(width: gap),
        cell(start + 2),
      ],
    );
  }

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        child: SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            color: const Color(0xFF141418),
            child: Padding(
              padding: const EdgeInsets.all(pad),
              child: Column(
                children: [
                  row(0),
                  const SizedBox(height: gap),
                  row(3),
                  const SizedBox(height: gap),
                  row(6),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await _savePng(tester, '$dir/settings-sheet.png');
  for (final image in images) {
    image.dispose();
  }
}
