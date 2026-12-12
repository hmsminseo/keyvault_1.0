import 'dart:io';
import 'dart:math' as math;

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
  testWidgets(
    'the MH_2 mark draws once and stays still when motion is reduced',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: Mh2Mark(height: 32, caption: 'by MH_2'))),
        ),
      );
      expect(find.bySemanticsLabel('MH_2'), findsOneWidget);
      final moving = tester.state<Mh2MarkState>(find.byType(Mh2Mark));
      expect(moving.progress, lessThan(1));
      await tester.pump(const Duration(milliseconds: 1200));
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
          home: Scaffold(body: Center(child: Mh2Mark(height: 32, caption: 'by MH_2'))),
        ),
      );
      await tester.pump();
      expect(tester.state<Mh2MarkState>(find.byType(Mh2Mark)).progress, 1);
    },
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
    expect(kGlassBlurSigma, inInclusiveRange(3, 6));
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
      for (final reduced in [false, true])
        (
          kDarkGlass,
          glassSurfaceColor(
            kDarkGlass.tint,
            reduced: reduced,
            brightness: Brightness.dark,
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
    ..liquidGlass = liquidGlass;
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
