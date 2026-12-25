import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v27.2 motion previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V272_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final mono = FontLoader('KeyvaultMono')
          ..addFont(rootBundle.load('assets/fonts/NotoSansMono-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/NotoSansMono-SemiBold.ttf'));
        await mono.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      const logical = Size(390, 844);
      await tester.binding.setSurfaceSize(logical);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = logical;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'KeyvaultSans',
            scaffoldBackgroundColor: Colors.black,
          ),
          home: const QrScanPreview(
            title: 'Scan QR code',
            hint: 'Align the 2FA QR code inside the frame',
            torchTooltip: 'Toggle flashlight',
            animate: false,
            beamProgress: 0.46,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await _savePng(tester, '$dir/v272-qr-scan-beam.png');

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'KeyvaultSans',
            scaffoldBackgroundColor: Colors.black,
          ),
          home: const QrScanPreview(
            title: 'Scan QR code',
            hint: 'Align the 2FA QR code inside the frame',
            torchTooltip: 'Toggle flashlight',
            animate: false,
            detected: true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await _savePng(tester, '$dir/v272-qr-scan-locked.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'copy-toast',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      final loginChip = find.textContaining('Login');
      if (loginChip.evaluate().isNotEmpty) {
        await tester.tap(loginChip.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
      }
      await tester.pump(const Duration(milliseconds: 240));
      await tester.longPress(find.text('Example Bank').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await _savePng(tester, '$dir/v272-vault-motion.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'unlock',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/brand/c3_key_shield.png'),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await _savePng(tester, '$dir/v272-unlock-aura.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'audit',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await _savePng(tester, '$dir/v272-audit-ring.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'generator',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      await tester.tap(find.text('Regenerate'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await _savePng(tester, '$dir/v272-generator-motion.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'unlock',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/brand/c3_key_shield.png'),
          tester.element(find.byType(MaterialApp)),
        );
      });
      await tester.pump();
      await _savePng(tester, '$dir/v272-wave3-unlock-shader.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'audit',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await _savePng(tester, '$dir/v272-wave3-audit-ring-fixed.png');
      await _savePng(tester, '$dir/v272-audit-ring-verified.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'copy-toast',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      await tester.longPress(find.text('Example Bank').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await _savePng(tester, '$dir/v272-wave3-vault-motion.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'unlock',
        light: false,
        size: logical,
        motion: const Duration(milliseconds: 180),
      );
      await tester.pump();
      await tester.enterText(
        find.byType(TextField).first,
        'Screenshot-demo-password-1',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const Key('kv-unlock-burst')), findsNothing);
      expect(find.text('Example Bank'), findsWidgets);
      await tester.pump(const Duration(milliseconds: 400));
      await _savePng(tester, '$dir/v272-r2-all-items-dark.png');

      await tester.tap(find.text('Browse').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('kv-unlock-burst')), findsNothing);
      await _savePng(tester, '$dir/v272-r2-browse-dark.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'unlock',
        light: true,
        size: logical,
        motion: const Duration(milliseconds: 180),
      );
      await tester.pump();
      await tester.enterText(
        find.byType(TextField).first,
        'Screenshot-demo-password-1',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Unlock'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const Key('kv-unlock-burst')), findsNothing);
      expect(find.text('Example Bank'), findsWidgets);
      await tester.pump(const Duration(milliseconds: 400));
      await _savePng(tester, '$dir/v272-r2-all-items-light.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'list',
        light: false,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _savePng(tester, '$dir/v272-r3-nav-pill-dark.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'list',
        light: true,
        size: logical,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _savePng(tester, '$dir/v272-r3-nav-pill-light.png');
    },
    skip: (Platform.environment['KEYVAULT_V272_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

Future<void> _savePng(WidgetTester tester, String path) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer;
  if (layer is! OffsetLayer) {
    throw StateError('render view has no layer');
  }
  final image = await tester.runAsync(
    () => layer.toImage(Offset.zero & view.size, pixelRatio: 2),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  image!.dispose();
}
