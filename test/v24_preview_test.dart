import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v24 passkey previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V24_SHOTS']!;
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

      Future<void> waitForIcons() async {
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          if (find.byKey(const Key('item-badge-icon')).evaluate().isNotEmpty) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 16)),
          );
        }
        await tester.pump(const Duration(milliseconds: 200));
      }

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
        await waitForIcons();
        final chips = find.byType(FilterChip);
        if (chips.evaluate().isNotEmpty) {
          await tester.drag(chips.first, const Offset(-280, 0));
          await tester.pump();
        }
        await _savePng(tester, '$dir/$name');
      }

      await shoot(
        'v24_passkeys_dark_phone.png',
        screen: 'passkeys',
        light: false,
      );
      await shoot(
        'v24_passkeys_light_phone.png',
        screen: 'passkeys',
        light: true,
      );
      await shoot(
        'v24_passkeys_settings_dark_phone.png',
        screen: 'passkeys-settings',
        light: false,
      );
      await shoot(
        'v24_passkeys_dark_desktop.png',
        screen: 'passkeys',
        light: false,
        size: const Size(1280, 800),
      );
    },
    skip: (Platform.environment['KEYVAULT_V24_SHOTS'] ?? '').isEmpty,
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
