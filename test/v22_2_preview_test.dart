import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v22.2 light and dark previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V22_2_SHOTS']!;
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
        bool waitIcons = false,
        Future<void> Function()? afterPump,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          size: size,
        );
        if (waitIcons) {
          await waitForIcons();
        } else {
          await tester.pump(const Duration(milliseconds: 400));
        }
        if (afterPump != null) {
          await afterPump();
        }
        await _savePng(tester, '$dir/$name');
      }

      await shoot(
        'all_items_dark_phone.png',
        screen: 'list',
        light: false,
        waitIcons: true,
      );
      await shoot(
        'all_items_light_phone.png',
        screen: 'list',
        light: true,
        waitIcons: true,
      );
      await shoot(
        'all_items_dark_desktop.png',
        screen: 'list',
        light: false,
        size: const Size(1280, 800),
        waitIcons: true,
      );
      await shoot('browse_dark_phone.png', screen: 'browse', light: false);
      await shoot(
        'audit_collapsed_dark_phone.png',
        screen: 'audit',
        light: false,
      );
      await shoot(
        'audit_expanded_dark_phone.png',
        screen: 'audit',
        light: false,
        afterPump: () async {
          await tester.tap(find.byKey(const Key('fix-next-toggle')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
        },
      );
      await shoot(
        'audit_collapsed_light_phone.png',
        screen: 'audit',
        light: true,
      );
    },
    skip: (Platform.environment['KEYVAULT_V22_2_SHOTS'] ?? '').isEmpty,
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
