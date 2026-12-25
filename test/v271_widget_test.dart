import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('recently deleted lists trashed items in English and Korean', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-trash',
      light: false,
    );
    expect(find.text('Recently deleted'), findsWidgets);
    expect(find.text('Restore'), findsWidgets);
    expect(find.text('Empty trash'), findsOneWidget);

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-trash',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('최근 삭제된 항목'), findsWidgets);
    expect(find.text('복원'), findsWidgets);
  });

  testWidgets('duplicate finder lists grouped logins', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-duplicates',
      light: false,
    );
    expect(find.text('Duplicate finder'), findsWidgets);
    expect(find.text('Merge'), findsWidgets);
  });

  testWidgets('sync conflict review shows keep actions', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-conflicts',
      light: false,
    );
    expect(find.text('Conflict review'), findsWidgets);
    expect(find.text('Keep this device'), findsOneWidget);
    expect(find.text('Keep synced version'), findsOneWidget);
    expect(find.text('Keep both'), findsOneWidget);
  });

  testWidgets('wifi item detail offers share via QR', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'v271-wifi', light: false);
    expect(find.text('Share via QR'), findsOneWidget);
    await tester.tap(find.text('Share via QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.textContaining('Keyvault-Home'), findsWidgets);
  });

  testWidgets('QR scan overlay shows the cutout hint and torch button', (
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
    expect(find.byKey(const Key('qr-scan-hint')), findsOneWidget);
    expect(find.text('Align the 2FA QR code inside the frame'), findsOneWidget);
    expect(find.byKey(const Key('qr-scan-torch')), findsOneWidget);
    expect(find.byTooltip('Toggle flashlight'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    final paintSize = tester.getSize(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is QrScanOverlayPainter,
      ),
    );
    expect(paintSize.width, greaterThan(300));
    expect(paintSize.height, greaterThan(600));

    final overlay = tester.getRect(find.byKey(const Key('qr-scan-overlay')));
    final window = qrScanWindowFor(overlay.size);
    expect(window.width, window.height);
    expect(window.width, greaterThanOrEqualTo(220));
    expect(window.center.dy, lessThan(overlay.size.height / 2));
  });
}
