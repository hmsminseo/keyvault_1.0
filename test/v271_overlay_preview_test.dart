import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_v271.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('writes the QR scan overlay preview', (tester) async {
    final path = Platform.environment['KEYVAULT_V271_OVERLAY_SHOT']!;
    await tester.runAsync(() async {
      final sans = FontLoader('KeyvaultSans')
        ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
        ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
        ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
      await sans.load();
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
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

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
    File(path).parent.createSync(recursive: true);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
    image!.dispose();
  }, skip: (Platform.environment['KEYVAULT_V271_OVERLAY_SHOT'] ?? '').isEmpty);
}
