import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

      Future<void> shoot(
        String screen,
        String name, {
        required bool light,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          liquidGlass: false,
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/brand/c3_key_shield.png'),
            tester.element(find.byType(MaterialApp)),
          );
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        if (screen == 'security') {
          await tester.scrollUntilVisible(find.text('Biometric unlock'), 240);
          await tester.pumpAndSettle();
        }
        if (screen == 'list') {
          await pumpKeyvaultForPreview(
            tester,
            screenshot: 'settings',
            light: light,
            liquidGlass: false,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('All Items'));
          await tester.pumpAndSettle();
        }
        await _savePng(tester, '$dir/$name');
      }

      for (final light in [true, false]) {
        final tone = light ? 'light' : 'dark';
        await shoot('list', 'list-$tone.png', light: light);
        await shoot('generator', 'generator-$tone.png', light: light);
        await shoot('audit', 'audit-$tone.png', light: light);
        await shoot('settings', 'settings-$tone.png', light: light);
        await shoot('security', 'security-$tone.png', light: light);
        await shoot('unlock', 'unlock-$tone.png', light: light);
        await shoot('appearance', 'appearance-$tone.png', light: light);
      }
    },
    skip: (Platform.environment['KEYVAULT_POLISH_SHOTS'] ?? '').isEmpty,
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
