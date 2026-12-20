import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v22 light and dark previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V22_SHOTS']!;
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
        Size size = const Size(412, 915),
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          size: size,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await _savePng(tester, '$dir/$name');
      }

      await shoot('all_items_dark_phone.png', screen: 'list', light: false);
      await shoot('all_items_light_phone.png', screen: 'list', light: true);
      await shoot(
        'all_items_dark_desktop.png',
        screen: 'list',
        light: false,
        size: const Size(1280, 800),
      );
      await shoot('browse_dark_phone.png', screen: 'browse', light: false);
      await shoot('browse_light_phone.png', screen: 'browse', light: true);
      await shoot('audit_dark_phone.png', screen: 'audit', light: false);
      await shoot('audit_light_phone.png', screen: 'audit', light: true);
      await shoot(
        'copy_toast_dark_phone.png',
        screen: 'copy-toast',
        light: false,
      );
      await shoot(
        'copy_toast_light_phone.png',
        screen: 'copy-toast',
        light: true,
      );
      await shoot(
        'settings_icons_dark_phone.png',
        screen: 'settings-icons',
        light: false,
      );
    },
    skip: (Platform.environment['KEYVAULT_V22_SHOTS'] ?? '').isEmpty,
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
    () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  image!.dispose();
}
