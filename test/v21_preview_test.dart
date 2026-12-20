import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v21 import sources and unlock previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V21_SHOTS']!;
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
        Locale locale = const Locale('en'),
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          locale: locale,
          size: const Size(412, 915),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await _savePng(tester, '$dir/$name');
      }

      for (final light in [true, false]) {
        final tone = light ? 'light' : 'dark';
        for (final locale in [const Locale('en'), const Locale('ko')]) {
          final lang = locale.languageCode;
          await shoot(
            'v21-import-sources-$tone-$lang.png',
            screen: 'import-sources',
            light: light,
            locale: locale,
          );
          await shoot(
            'v21-import-unlock-$tone-$lang.png',
            screen: 'import-unlock',
            light: light,
            locale: locale,
          );
        }
      }
    },
    skip: (Platform.environment['KEYVAULT_V21_SHOTS'] ?? '').isEmpty,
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
