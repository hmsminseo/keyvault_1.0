import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v23 security and recovery previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V23_SHOTS']!;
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

      await shoot(
        'settings_security_dark_phone.png',
        screen: 'security',
        light: false,
      );
      await shoot(
        'settings_security_light_phone.png',
        screen: 'security',
        light: true,
      );
      await shoot(
        'recovery_key_dark_phone.png',
        screen: 'recovery-key',
        light: false,
      );
      await shoot(
        'unlock_recovery_dark_phone.png',
        screen: 'unlock-recovery',
        light: false,
      );
      await shoot(
        'settings_security_dark_desktop.png',
        screen: 'security',
        light: false,
        size: const Size(1280, 800),
      );
    },
    skip: (Platform.environment['KEYVAULT_V23_SHOTS'] ?? '').isEmpty,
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
