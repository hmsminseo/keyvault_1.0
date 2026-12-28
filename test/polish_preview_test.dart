import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes Direction C post-unlock phone screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_POLISH_SHOTS']!;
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

      Future<void> shoot(String name, {required bool light}) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: 'list',
          light: light,
          liquidGlass: false,
        );
        await tester.pumpAndSettle();
        await _savePng(tester, '$dir/$name');
      }

      await shoot('list-dark.png', light: false);
      await shoot('list-light.png', light: true);

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'settings',
        light: true,
        liquidGlass: false,
      );
      await tester.scrollUntilVisible(find.text('Appearance'), 200);
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      expect(find.text('Light'), findsWidgets);
      expect(find.text('Dark'), findsWidgets);
      expect(find.text('System'), findsWidgets);
      expect(find.text('Liquid Glass'), findsNothing);
      expect(find.text('Reduce transparency'), findsNothing);
      await _savePng(tester, '$dir/appearance-light.png');
    },
    skip: (Platform.environment['KEYVAULT_POLISH_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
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
