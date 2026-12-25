import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/copy_toast.dart';
import 'package:keyvault/src/cover_screen.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_shader.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

Widget _app({required Widget home, bool reduceMotion = false}) {
  return MaterialApp(
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: home,
  );
}

void main() {
  testWidgets('kvShowDialog uses 340ms enter and 240ms exit', (tester) async {
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  kvShowDialog<void>(
                    context: context,
                    builder: (context) =>
                        const AlertDialog(title: Text('Motion dialog')),
                  );
                },
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    final route = ModalRoute.of(tester.element(find.text('Motion dialog')))!;
    expect(route.transitionDuration, KvMotion.dialog);
    expect(route.reverseTransitionDuration, KvMotion.dialogExit);
    expect(KvMotion.dialog, const Duration(milliseconds: 340));
    expect(KvMotion.dialogExit, const Duration(milliseconds: 240));
  });

  testWidgets(
    'kvShowDialog falls back to a short fade when motion is reduced',
    (tester) async {
      await tester.pumpWidget(
        _app(
          reduceMotion: true,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    kvShowDialog<void>(
                      context: context,
                      builder: (context) =>
                          const AlertDialog(title: Text('Reduced dialog')),
                    );
                  },
                  child: const Text('Open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      final route = ModalRoute.of(tester.element(find.text('Reduced dialog')))!;
      expect(route.transitionDuration, KvMotion.reducedFade);
      expect(route.reverseTransitionDuration, KvMotion.reducedFade);
      expect(find.text('Reduced dialog'), findsOneWidget);
    },
  );

  testWidgets('QrScanOverlay scanning and detected states stay testable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: QrScanPreview(
          title: 'Scan QR code',
          hint: 'Align the 2FA QR code inside the frame',
          torchTooltip: 'Toggle flashlight',
          animate: false,
          beamProgress: 0.42,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('qr-scan-overlay')), findsOneWidget);
    final scanning = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is QrScanOverlayPainter,
      ),
    );
    final scanPainter = scanning.painter! as QrScanOverlayPainter;
    expect(scanPainter.detected, isFalse);
    expect(scanPainter.showBeam, isTrue);
    expect(scanPainter.beam, closeTo(0.42, 0.001));

    await tester.pumpWidget(
      const MaterialApp(
        home: QrScanPreview(
          title: 'Scan QR code',
          hint: 'Align the 2FA QR code inside the frame',
          torchTooltip: 'Toggle flashlight',
          animate: false,
          detected: true,
        ),
      ),
    );
    await tester.pump();
    final locked = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is QrScanOverlayPainter,
      ),
    );
    final lockPainter = locked.painter! as QrScanOverlayPainter;
    expect(lockPainter.detected, isTrue);
    expect(lockPainter.showBeam, isFalse);
    expect(lockPainter.lock, 1);
  });

  testWidgets('QrScanOverlay skips beam motion when animations are disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const QrScanPreview(
          title: 'Scan QR code',
          hint: 'Align the 2FA QR code inside the frame',
          torchTooltip: 'Toggle flashlight',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final paint = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is QrScanOverlayPainter,
      ),
    );
    final painter = paint.painter! as QrScanOverlayPainter;
    expect(painter.breath, 0);
  });

  testWidgets('KvPressScale shrinks on press and skips motion when reduced', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(
          body: Center(
            child: KvPressScale(
              child: SizedBox(
                key: Key('press-target'),
                width: 80,
                height: 40,
                child: ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );
    final target = find.byKey(const Key('press-target'));
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump();
    await tester.pump(KvMotion.press);
    final pressed = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(pressed.transform.storage[0], closeTo(KvMotion.pressScale, 0.01));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final released = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(released.transform.storage[0], closeTo(1, 0.01));

    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const Scaffold(
          body: Center(
            child: KvPressScale(
              child: SizedBox(
                key: Key('press-target'),
                width: 80,
                height: 40,
                child: ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );
    final reducedGesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('press-target'))),
    );
    await tester.pump();
    await tester.pump(KvMotion.press);
    final reduced = tester.widget<Transform>(
      find.byKey(const Key('kv-press-scale')),
    );
    expect(reduced.transform.storage[0], closeTo(1, 0.001));
    await reducedGesture.up();
  });

  testWidgets('copy toast checkmark and TOTP ring render', (tester) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(
          body: Column(
            children: [
              CopyToastBanner(message: 'Password copied'),
              TotpCountdownRing(remaining: 4, period: 30),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(KvMotion.checkPop);
    expect(find.byKey(const Key('copy-toast-check')), findsOneWidget);
    expect(find.text('Password copied'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });

  test('favorite and letter Hero tags stay unique', () {
    expect(
      kvItemHeroTag('bank', favoriteSection: true),
      'kv-item-icon-fav-bank',
    );
    expect(kvItemHeroTag('bank', favoriteSection: false), 'kv-item-icon-bank');
    expect(
      kvItemHeroTag('bank', favoriteSection: true),
      isNot(kvItemHeroTag('bank', favoriteSection: false)),
    );
  });

  testWidgets('vault list Hero tags stay unique across favorites', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
    expect(heroes, isNotEmpty);
    final tags = heroes.map((hero) => hero.tag).toList();
    expect(tags.toSet().length, tags.length);
    expect(
      tags.whereType<String>().any(
        (tag) => tag.startsWith('kv-item-icon-fav-'),
      ),
      isTrue,
    );
  });

  testWidgets('wrong-password shake helper moves then honors Reduce Motion', (
    tester,
  ) async {
    var generation = 0;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  KvShake(
                    generation: generation,
                    child: const SizedBox(
                      key: Key('shake-target'),
                      width: 80,
                      height: 24,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => generation++),
                    child: const Text('Shake'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Shake'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final moving = tester.widget<Transform>(
      find.descendant(
        of: find.byKey(const Key('kv-unlock-shake')),
        matching: find.byType(Transform),
      ),
    );
    expect(moving.transform.getTranslation().x.abs(), greaterThan(0));

    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const Scaffold(
          body: KvShake(generation: 2, child: SizedBox(width: 80, height: 24)),
        ),
      ),
    );
    await tester.pump();
    final still = tester.widget<Transform>(
      find.descendant(
        of: find.byKey(const Key('kv-unlock-shake')),
        matching: find.byType(Transform),
      ),
    );
    expect(still.transform.getTranslation().x, 0);
  });

  testWidgets('favorite pop burst plays and skips motion when reduced', (
    tester,
  ) async {
    var favorite = false;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Column(
                children: [
                  KvFavoriteStar(favorite: favorite),
                  TextButton(
                    onPressed: () => setState(() => favorite = true),
                    child: const Text('Fav'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Fav'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byKey(const Key('kv-favorite-star')), findsOneWidget);

    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const Scaffold(body: KvFavoriteStar(favorite: true)),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('kv-favorite-star')), findsOneWidget);
  });

  testWidgets('audit score ring sweeps and jumps when motion is reduced', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(body: KvAuditScoreRing(score: 80, caption: 'OK')),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('kv-audit-ring')), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.pump(KvMotion.auditRing);
    expect(find.text('80'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        reduceMotion: true,
        home: const Scaffold(body: KvAuditScoreRing(score: 80, caption: 'OK')),
      ),
    );
    await tester.pump();
    expect(find.text('80'), findsOneWidget);
  });

  testWidgets('audit score ring leaves room around the caption', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(
          body: KvAuditScoreRing(score: 80, caption: '3 OK'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(KvMotion.auditRing);
    final ring = tester.getSize(find.byKey(const Key('kv-audit-ring')));
    expect(ring.width, 100);
    expect(ring.height, 100);
    expect(find.text('3 OK'), findsOneWidget);
    final painted = tester.getSize(find.byType(CircularProgressIndicator));
    expect(painted.width, 96);
    expect(painted.height, 96);
    final caption = tester.getRect(find.text('3 OK'));
    final ringRect = tester.getRect(find.byType(CircularProgressIndicator));
    expect(caption.bottom, lessThan(ringRect.bottom - 10));
    expect(caption.top, greaterThan(ringRect.top + 10));
  });

  testWidgets('unlock shader layer stays off when Liquid Glass is off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: const Scaffold(
          body: KvBreathingAura(child: SizedBox(width: 72, height: 72)),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('kv-unlock-aura')), findsOneWidget);
    expect(find.byKey(const Key('kv-unlock-shader')), findsNothing);
  });

  testWidgets('unlock padlock burst removes itself after completion', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: KvUnlockBurst(play: true, onCompleted: () => completed = true),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('kv-unlock-burst')), findsOneWidget);
    await tester.pump(KvMotion.unlockBurst + const Duration(milliseconds: 16));
    await tester.pump();
    expect(completed, isTrue);
    expect(find.byKey(const Key('kv-unlock-burst')), findsNothing);
  });

  testWidgets('All Items cards have no blue swipe background when idle', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: false,
      liquidGlass: true,
    );
    expect(find.text('Example Bank'), findsWidgets);
    expect(find.byKey(const Key('kv-swipe-backdrop')), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox &&
            (widget.color == const Color(0xFF1D5BDB) ||
                widget.color == const Color(0xFF2F6FED)),
      ),
      findsNothing,
    );
    final darkCards = tester.widgetList<Material>(
      find.byKey(const Key('vault-solid-card')),
    );
    expect(darkCards, isEmpty);
    final darkGlass = tester.widgetList<Material>(find.byType(Material));
    expect(
      darkGlass.any((card) => card.color == const Color(0xFF101012)),
      isTrue,
    );

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: true,
      liquidGlass: true,
    );
    expect(find.text('Example Bank'), findsWidgets);
    expect(find.byKey(const Key('kv-swipe-backdrop')), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox &&
            (widget.color == const Color(0xFF1D5BDB) ||
                widget.color == const Color(0xFF2F6FED)),
      ),
      findsNothing,
    );
    final lightGlass = tester.widgetList<Material>(find.byType(Material));
    expect(lightGlass.any((card) => card.color == Colors.white), isTrue);

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: false,
      liquidGlass: false,
    );
    expect(find.byKey(const Key('kv-swipe-backdrop')), findsNothing);
    final darkSolid = tester.widgetList<Material>(
      find.byKey(const Key('vault-solid-card')),
    );
    expect(darkSolid, isNotEmpty);
    expect(
      darkSolid.every((card) => card.color == const Color(0xFF101012)),
      isTrue,
    );

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list',
      light: true,
      liquidGlass: false,
    );
    expect(find.byKey(const Key('kv-swipe-backdrop')), findsNothing);
    final lightSolid = tester.widgetList<Material>(
      find.byKey(const Key('vault-solid-card')),
    );
    expect(lightSolid, isNotEmpty);
    expect(lightSolid.every((card) => card.color == Colors.white), isTrue);
  });

  testWidgets('bottom nav highlight stays a horizontal pill at rest', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final pill = tester.getSize(find.byKey(const Key('vault-nav-pill')));
    expect(pill.height, 46);
    expect(pill.width, greaterThan(pill.height + 12));
    expect(pill.width / pill.height, greaterThan(1.25));
  });
}
