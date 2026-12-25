import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/desktop_host.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v27.1 usability previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V271_SHOTS']!;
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

      Future<void> shoot(
        String name, {
        required String screen,
        required bool light,
        bool liquidGlass = true,
        Locale locale = const Locale('en'),
        Size size = const Size(412, 915),
        bool desktop = false,
      }) async {
        debugDesktopHostOverride = desktop;
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          size: size,
          liquidGlass: liquidGlass,
          locale: locale,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await _savePng(tester, '$dir/$name');
        debugDesktopHostOverride = null;
      }

      await shoot('v27_1_phone_trash.png', screen: 'v271-trash', light: false);
      debugDesktopHostOverride = false;
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v271-wifi-qr',
        light: false,
        size: const Size(412, 915),
        liquidGlass: true,
      );
      await tester.pump();
      await tester.tap(find.text('Share via QR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _savePng(tester, '$dir/v27_1_phone_wifi_qr.png');
      await shoot(
        'v27_1_phone_duplicates.png',
        screen: 'v271-duplicates',
        light: false,
      );
      await shoot(
        'v27_1_phone_sync_conflicts.png',
        screen: 'v271-conflicts',
        light: false,
      );
      debugDesktopHostOverride = true;
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v271-desktop',
        light: false,
        size: const Size(1280, 800),
        liquidGlass: true,
      );
      await tester.pump();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      await _savePng(tester, '$dir/v27_1_desktop_overview.png');
      debugDesktopHostOverride = null;
    },
    skip: (Platform.environment['KEYVAULT_V271_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 6)),
  );
}

Future<void> _savePng(WidgetTester tester, String path) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer;
  if (layer is! OffsetLayer) {
    throw StateError('render view has no layer');
  }
  final image = await tester.runAsync(
    () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  image!.dispose();
}
