import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/copy_toast.dart';
import 'package:keyvault/src/cover_screen.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:material_ui/material_ui.dart';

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
  testWidgets('kvShowDialog uses 240ms enter and 170ms exit', (tester) async {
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
    expect(KvMotion.dialog, const Duration(milliseconds: 240));
    expect(KvMotion.dialogExit, const Duration(milliseconds: 170));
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
    await tester.pump(KvMotion.pressRelease);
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
}
