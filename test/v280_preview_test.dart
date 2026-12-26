import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v28.0 preview screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V280_SHOTS']!;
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

      Future<void> shot(
        String screen,
        bool light,
        String name, {
        String? reveal,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          size: logical,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        if (reveal != null) {
          await tester.scrollUntilVisible(
            find.text(reveal),
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pump();
        }
        await _savePng(tester, '$dir/$name');
      }

      await shot(
        'v280-autofill',
        false,
        'v280-autofill-dark.png',
        reveal: 'Fill one-time codes automatically',
      );
      await shot(
        'v280-autofill',
        true,
        'v280-autofill-light.png',
        reveal: 'Fill one-time codes automatically',
      );
      await shot('v280-import', false, 'v280-import-dark.png');
      await shot('v280-backup-kit', false, 'v280-backup-kit-dark.png');
      await shot(
        'v280-swipe-settings',
        false,
        'v280-swipe-settings-dark.png',
        reveal: 'Swipe right',
      );
    },
    skip: (Platform.environment['KEYVAULT_V280_SHOTS'] ?? '').isEmpty,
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
