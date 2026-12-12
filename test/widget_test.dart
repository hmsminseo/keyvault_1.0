import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:flutter/foundation.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_core.dart';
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
          lightOnly: light,
          locale: const Locale('en'),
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
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    final workVpn = find.widgetWithText(ListTile, 'Work VPN');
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
    expect(find.text('287082'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Audit'));
    await tester.pump();
    final auditList = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Password Generator'),
      200,
      scrollable: auditList,
    );
    await tester.tap(find.text('Password Generator'));
    await tester.pump();
    await tester.pump();
    expect(find.text('correct-horse'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.tap(find.text('Security'));
    await tester.pump();
    expect(find.text('Biometric unlock'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Vaults'));
    await tester.pump();
    expect(find.text('Export encrypted backup'), findsOneWidget);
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
    await tester.tap(find.text('보안'));
    await tester.pump();
    expect(find.text('생체 인증 잠금 해제'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add login generates a password from the last settings', (
    tester,
  ) async {
    await _pump(tester, core: _FakeCore(), screenshot: 'list');
    await tester.tap(find.byTooltip('Add item'));
    await tester.pump();
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.byTooltip('Add item'), findsNothing);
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

  testWidgets('settings switches to liquid glass and can turn the blur off', (
    tester,
  ) async {
    await _pump(tester, screenshot: 'settings', lightOnly: false);
    await tester.tap(find.text('General'));
    await tester.pump();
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
    expect(kReducedTransparencyOpacity, 0.70);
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
    expect(kGlassReducedOption, GlassReducedOption.optionA);
    expect(glassBlurSigma(reduced: false), kGlassBlurSigma);
    expect(glassBlurSigma(reduced: true), kGlassBlurSigmaReduced);
    expect(
      glassSurfaceColor(
        kGlassTint,
        reduced: true,
        brightness: Brightness.dark,
        reducedOption: GlassReducedOption.optionA,
      ),
      glassSurfaceColor(
        kGlassTint,
        reduced: false,
        brightness: Brightness.dark,
      ),
    );
    expect(
      glassSurfaceColor(
        kGlassTintLight,
        reduced: true,
        brightness: Brightness.light,
        reducedOption: GlassReducedOption.optionA,
      ),
      glassSurfaceColor(
        kGlassTintLight,
        reduced: false,
        brightness: Brightness.light,
      ),
    );
    expect(
      glassSurfaceColor(
        kGlassTint,
        reduced: true,
        brightness: Brightness.dark,
        reducedOption: GlassReducedOption.optionB,
      ),
      kGlassReducedTint.withValues(alpha: kReducedTransparencyOpacity),
    );
    expect(
      glassSurfaceColor(
        kGlassTintLight,
        reduced: true,
        brightness: Brightness.light,
        reducedOption: GlassReducedOption.optionB,
      ).a,
      closeTo(kGlassLightReducedOpacity, 0.001),
    );
    expect(kGlassTint, const Color(0xFFFFFFFF));
    expect(kGlassReducedTint, const Color(0xFF161616));
    expect(kGlassTintLight, const Color(0xFFFFFFFF));
    for (final color in [
      kGlassTint,
      kGlassReducedTint,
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
    expect(kGlassLightTintOpacity, inInclusiveRange(0.55, 0.75));
    expect(kGlassLightReducedOpacity, closeTo(0.85, 0.001));
    for (final stop in kLightGlass.backdrop) {
      expect(stop.g, lessThanOrEqualTo(math.max(stop.r, stop.b) + 0.004));
    }
    for (final shadow in kLightGlass.shadows) {
      expect(shadow.color.r, shadow.color.g);
      expect(shadow.color.g, shadow.color.b);
    }
  });

  test('glass text stays at WCAG AA in both modes and both strengths', () {
    const lightOpacities = [
      kGlassTintOpacity,
      kReducedTransparencyOpacity,
      kGlassLightTintOpacity,
      kGlassLightReducedOpacity,
    ];
    final blends = <(GlassPalette, Color)>[
      for (final option in GlassReducedOption.values)
        for (final reduced in [false, true])
          (
            kDarkGlass,
            glassSurfaceColor(
              kDarkGlass.tint,
              reduced: reduced,
              brightness: Brightness.dark,
              reducedOption: option,
            ),
          ),
      for (final opacity in lightOpacities)
        (kLightGlass, kLightGlass.tint.withValues(alpha: opacity)),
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

  testWidgets('reduce transparency defaults to option A', (tester) async {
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
    expect(chrome.reducedOption, GlassReducedOption.optionA);

    await _pump(
      tester,
      screenshot: 'list',
      lightOnly: false,
      liquidGlass: true,
      reduceTransparency: true,
      glassReducedOption: GlassReducedOption.optionB,
    );
    final optionB = Theme.of(
      tester.element(find.byKey(const Key('vault-glass'))),
    ).extension<VaultChrome>()!;
    expect(optionB.reducedOption, GlassReducedOption.optionB);
  });

  testWidgets(
    'writes liquid glass blur previews',
    (tester) async {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      final dir = Platform.environment['KEYVAULT_GLASS_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await _loadPreviewFonts(tester);
      await _expectBackdropBlur(tester);

      Future<void> shoot({
        required String name,
        required bool light,
        required bool reduced,
        required GlassReducedOption option,
      }) async {
        await _pump(
          tester,
          screenshot: 'list',
          lightOnly: false,
          liquidGlass: true,
          light: light,
          reduceTransparency: reduced,
          glassReducedOption: option,
          previewBackdrop: (context) => _BusyBackdrop(light: light),
          previewSample: _previewSampleCard,
        );
        await tester.pump();
        await _scrollBehindBar(tester);
        await tester.pump();
        await _savePng(tester, '$dir/$name');
        _expectPngSize(File('$dir/$name'), 412, 915);
      }

      await shoot(
        name: 'normal-dark.png',
        light: false,
        reduced: false,
        option: GlassReducedOption.optionA,
      );
      await shoot(
        name: 'normal-light.png',
        light: true,
        reduced: false,
        option: GlassReducedOption.optionA,
      );
      await shoot(
        name: 'optionA-dark.png',
        light: false,
        reduced: true,
        option: GlassReducedOption.optionA,
      );
      await shoot(
        name: 'optionA-light.png',
        light: true,
        reduced: true,
        option: GlassReducedOption.optionA,
      );
      await shoot(
        name: 'optionB-dark.png',
        light: false,
        reduced: true,
        option: GlassReducedOption.optionB,
      );
      await shoot(
        name: 'optionB-light.png',
        light: true,
        reduced: true,
        option: GlassReducedOption.optionB,
      );
      await _writeCompareSheet(tester, dir);
    },
    skip: (Platform.environment['KEYVAULT_GLASS_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );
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

Future<void> _savePng(WidgetTester tester, String path) async {
  final shot = await _rgba(tester, _fullBoundary(tester));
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

Future<void> _pump(
  WidgetTester tester, {
  Locale? locale,
  _FakeCore? core,
  String? screenshot,
  double textScale = 1,
  TextDirection? direction,
  Size size = const Size(412, 915),
  bool lightOnly = true,
  bool liquidGlass = false,
  bool light = false,
  bool reduceTransparency = false,
  GlassReducedOption glassReducedOption = kGlassReducedOption,
  WidgetBuilder? previewBackdrop,
  WidgetBuilder? previewSample,
  String? stagedRestore,
}) async {
  await tester.binding.setSurfaceSize(size);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.binding.setSurfaceSize(null);
  });
  final settings = SettingsStore.memory()
    ..languageCode = locale?.languageCode
    ..liquidGlass = liquidGlass
    ..reduceTransparency = reduceTransparency
    ..theme = light ? AppThemeChoice.light : AppThemeChoice.dark;
  await tester.pumpWidget(
    KeyvaultApp(
      key: UniqueKey(),
      core: core ?? _FakeCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: '/tmp/keyvault-widget-test-missing.keyvault',
      screenshot: screenshot,
      lightOnly: lightOnly,
      trackIdle: false,
      motion: Duration.zero,
      textScale: textScale,
      forcedDirection: direction,
      stagedRestore: stagedRestore,
      glassReducedOption: glassReducedOption,
      previewBackdrop: previewBackdrop,
      previewSample: previewSample,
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
  });

  final String id;
  String category;
  bool favorite;
  bool auditExcluded;
  List<String> tags;
  List<FieldValue> fields;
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
  var _seq = 0;

  @override
  int get minMasterLength => 12;

  @override
  int passwordStrength(String password) {
    if (password.length >= 20) {
      return 4;
    }
    if (password.length >= 12) {
      return 2;
    }
    return password.isEmpty ? 0 : 1;
  }

  @override
  Future<SessionInfo> createVault(String path, String password) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  Future<SessionInfo> unlockVault(String path, String password) async {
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
    return _items.values.map(_summary).toList();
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
    );
  }

  @override
  String saveItem(BigInt sessionId, ItemInput input) {
    final id = input.id ?? 'id-${_seq++}';
    _items[id] = _Stored(
      id: id,
      category: input.category,
      favorite: input.favorite,
      auditExcluded: input.auditExcluded,
      tags: input.tags,
      fields: input.fields,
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
    _items.remove(id);
  }

  @override
  AuditCounts auditCounts(BigInt sessionId, int nowMs, int maxAgeDays) {
    return const AuditCounts(weak: 2, reused: 2, old: 0, totp: 1, excluded: 1);
  }

  @override
  List<ItemSummary> auditItems(
    BigInt sessionId,
    String kind,
    int nowMs,
    int maxAgeDays,
  ) {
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
      _ => '',
    };
    return ItemSummary(
      id: item.id,
      title: value('title'),
      subtitle: subtitle,
      category: item.category,
      favorite: item.favorite,
      hasTotp: value('totp').isNotEmpty,
      tags: item.tags,
      revision: BigInt.one,
      modifiedMs: 0,
    );
  }

  @override
  String generatePassword(PasswordRequest request) => 'correct-horse';

  @override
  String generatePassphrase(int words, String separator) =>
      List.filled(words, 'word').join(separator);

  @override
  TotpView totpNow(String secret, int unixSeconds) {
    return const TotpView(code: '287082', period: 30, secondsRemaining: 12);
  }

  @override
  void exportVault(BigInt sessionId, String dest) {}

  @override
  void importVault(String src, String dest) {}

  @override
  void restoreBackup(String src, String dest, String password) {}
}

final _session = BigInt.one;

Future<void> _loadPreviewFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final sans = FontLoader('KeyvaultSans')
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
    await sans.load();
    final icons = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    final material = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await material.load();
  });
}

/// Fails when [BackdropFilter] is missing from the captured image.
Future<void> _expectBackdropBlur(WidgetTester tester) async {
  Future<Color> inside(double sigma) async {
    await tester.binding.setSurfaceSize(const Size(200, 80));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(200, 80);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          child: SizedBox(
            width: 200,
            height: 80,
            child: Stack(
              children: [
                const CustomPaint(
                  painter: _StripePainter(),
                  child: SizedBox.expand(),
                ),
                Positioned(
                  left: 40,
                  top: 0,
                  width: 120,
                  height: 80,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                      child: const ColoredBox(color: Color(0x01000000)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return _pixel(tester, 50, 40);
  }

  final light = await inside(4);
  final heavy = await inside(21);
  expect(
    heavy.b,
    greaterThan(0.15),
    reason:
        'sigma 21 did not mix the stripes (light=$light heavy=$heavy). '
        'Widget captures are not showing BackdropFilter.',
  );
  expect(
    light.r,
    greaterThan(heavy.r + 0.08),
    reason:
        'sigma 4 and sigma 21 captured the same frost (light=$light heavy=$heavy).',
  );
}

class _StripePainter extends CustomPainter {
  const _StripePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const band = 20.0;
    const colors = [Color(0xFFFF0000), Color(0xFF0000FF)];
    for (var x = 0.0; x < size.width; x += band) {
      final index = (x / band).floor();
      canvas.drawRect(
        Rect.fromLTWH(x, 0, band, size.height),
        Paint()..color = colors[index % 2],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StripePainter oldDelegate) => false;
}

Future<void> _scrollBehindBar(WidgetTester tester) async {
  final visa = find.widgetWithText(ListTile, 'Visa');
  for (var step = 0; step < 8 && visa.evaluate().isEmpty; step++) {
    await tester.dragFrom(const Offset(206, 700), const Offset(0, -240));
    await tester.pump();
  }
  expect(visa, findsOneWidget);
  for (var step = 0; step < 6; step++) {
    final dy = tester.getCenter(visa).dy;
    if (dy > 820 && dy < 900) {
      return;
    }
    final delta = (dy - 860).clamp(-260.0, 260.0);
    await tester.dragFrom(const Offset(206, 700), Offset(0, -delta));
    await tester.pump();
  }
}

Widget _previewSampleCard(BuildContext context) {
  final text = Theme.of(context).textTheme;
  return Positioned(
    left: 20,
    right: 20,
    top: 176,
    child: GlassPanel(
      blur: true,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Sample card', style: text.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Colour behind this glass shows the frost.',
            style: text.bodyMedium,
          ),
        ],
      ),
    ),
  );
}

class _BusyBackdrop extends StatelessWidget {
  const _BusyBackdrop({required this.light});

  final bool light;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BusyPainter(light: light),
      child: const SizedBox.expand(),
    );
  }
}

class _BusyPainter extends CustomPainter {
  const _BusyPainter({required this.light});

  final bool light;

  static const _darkBands = <Color>[
    Color(0xFFB42318),
    Color(0xFFDC6803),
    Color(0xFFEAAA08),
    Color(0xFF079455),
    Color(0xFF088AB2),
    Color(0xFF155EEF),
    Color(0xFF6938EF),
    Color(0xFFDD2590),
  ];

  static const _lightBands = <Color>[
    Color(0xFFFDA29B),
    Color(0xFFFEDF89),
    Color(0xFFFEEE95),
    Color(0xFFA6F4C5),
    Color(0xFFA5F0FC),
    Color(0xFFB2CCFF),
    Color(0xFFD9D6FE),
    Color(0xFFFCCEEE),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final bands = light ? _lightBands : _darkBands;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = light ? const Color(0xFFF4F6FA) : const Color(0xFF000000),
    );
    const bandWidth = 28.0;
    for (var x = 0.0; x < size.width; x += bandWidth) {
      final color = bands[(x / bandWidth).floor() % bands.length];
      canvas.drawRect(
        Rect.fromLTWH(x, 0, bandWidth, size.height),
        Paint()..color = color,
      );
    }
    final spots = <(Offset, double, Color)>[
      (const Offset(78, 230), 58, const Color(0xFF12B5CB)),
      (const Offset(250, 210), 36, const Color(0xFFF04438)),
      (const Offset(330, 390), 70, const Color(0xFFF79009)),
      (const Offset(90, 520), 46, const Color(0xFF7A5AF8)),
      (const Offset(300, 680), 52, const Color(0xFF12B76A)),
      (const Offset(140, 820), 40, const Color(0xFFEE46BC)),
    ];
    for (final (center, radius, color) in spots) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    }
    final ink = light ? const Color(0xFF12141C) : const Color(0xFFFFFFFF);
    _label(canvas, 'PHOTOS', const Offset(24, 250), ink, 28);
    _label(canvas, 'MAP', const Offset(250, 360), ink, 26);
    _label(canvas, 'CHAT', const Offset(36, 500), ink, 26);
    _label(canvas, '42', const Offset(250, 760), ink, 42);
  }

  void _label(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double size,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
          fontFamily: 'KeyvaultSans',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _BusyPainter oldDelegate) =>
      oldDelegate.light != light;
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

Future<void> _writeCompareSheet(WidgetTester tester, String dir) async {
  const shots = <(String, String, String)>[
    ('normal-dark.png', 'Normal · dark', 'Off · sigma 4 · white 10%'),
    (
      'optionA-dark.png',
      'Option A · dark · recommended',
      'Frost · sigma 21 · white 10%',
    ),
    (
      'optionB-dark.png',
      'Option B · dark',
      'Frost + fill · sigma 21 · #161616 70%',
    ),
    ('normal-light.png', 'Normal · light', 'Off · sigma 4 · white 65%'),
    (
      'optionA-light.png',
      'Option A · light · recommended',
      'Frost · sigma 21 · white 65%',
    ),
    (
      'optionB-light.png',
      'Option B · light',
      'Frost + fill · sigma 21 · white 85%',
    ),
  ];
  final images = <ui.Image>[];
  for (final shot in shots) {
    final bytes = File('$dir/${shot.$1}').readAsBytesSync();
    final codec = await tester.runAsync(() => ui.instantiateImageCodec(bytes));
    final frame = await tester.runAsync(() => codec!.getNextFrame());
    images.add(frame!.image);
  }

  const phoneW = 412.0;
  const phoneH = 915.0;
  const gap = 16.0;
  const pad = 20.0;
  const captionH = 64.0;
  const headerH = 88.0;
  final width = pad * 2 + phoneW * 3 + gap * 2;
  final height = pad * 2 + headerH + 12 + (captionH + 8 + phoneH) * 2 + gap;
  await tester.binding.setSurfaceSize(Size(width, height));
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);

  const titleStyle = TextStyle(
    color: Color(0xFFFFFFFF),
    fontFamily: 'KeyvaultSans',
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  const detailStyle = TextStyle(
    color: Color(0xFFC8C8C8),
    fontFamily: 'KeyvaultSans',
    fontSize: 13,
    height: 1.25,
  );

  Widget cell(int index) {
    final shot = shots[index];
    return SizedBox(
      width: phoneW,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: captionH,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shot.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(shot.$3, maxLines: 2, style: detailStyle),
              ],
            ),
          ),
          const SizedBox(height: 8),
          RawImage(
            image: images[index],
            width: phoneW,
            height: phoneH,
            filterQuality: FilterQuality.none,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: headerH,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Liquid Glass · Reduce transparency',
                          style: titleStyle,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Blur scale: 100% = sigma ${kGlassBlurSigmaFull.toStringAsFixed(0)}. '
                          'Normal is about ${(kGlassBlurPercentNormal * 100).toStringAsFixed(0)}% '
                          '(sigma ${kGlassBlurSigma.toStringAsFixed(0)}). '
                          'On is ${(kGlassBlurPercentReduced * 100).toStringAsFixed(0)}% '
                          '(sigma ${kGlassBlurSigmaReduced.toStringAsFixed(0)}). '
                          'Option A is the default.',
                          style: detailStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  row(0),
                  const SizedBox(height: gap),
                  row(3),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await _savePng(tester, '$dir/compare.png');
  for (final image in images) {
    image.dispose();
  }
}
