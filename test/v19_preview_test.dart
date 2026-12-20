import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_pages.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v19 history and import phone previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V19_SHOTS']!;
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
        bool openHistory = false,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          locale: locale,
        );
        if (openHistory) {
          final history = find.text(
            locale.languageCode == 'ko' ? '기록' : 'History',
          );
          await tester.ensureVisible(history);
          await tester.tap(history);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byType(PasswordHistorySheet), findsOneWidget);
        }
        await tester.pump(const Duration(milliseconds: 400));
        await _savePng(tester, '$dir/$name');
      }

      await shoot(
        'v19-detail-history-dark-en.png',
        screen: 'history',
        light: false,
      );
      await shoot(
        'v19-detail-history-light-en.png',
        screen: 'history',
        light: true,
      );
      await shoot(
        'v19-history-sheet-dark-en.png',
        screen: 'history',
        light: false,
        openHistory: true,
      );
      await shoot(
        'v19-history-sheet-light-en.png',
        screen: 'history',
        light: true,
        openHistory: true,
      );
      await shoot(
        'v19-history-sheet-dark-ko.png',
        screen: 'history',
        light: false,
        locale: const Locale('ko'),
        openHistory: true,
      );
      await shoot(
        'v19-import-sources-dark-en.png',
        screen: 'import-sources',
        light: false,
      );
      await shoot(
        'v19-import-sources-light-en.png',
        screen: 'import-sources',
        light: true,
      );
      await shoot(
        'v19-import-sources-dark-ko.png',
        screen: 'import-sources',
        light: false,
        locale: const Locale('ko'),
      );
      await shoot(
        'v19-import-preview-dark-en.png',
        screen: 'import-preview',
        light: false,
      );
      await shoot(
        'v19-import-preview-light-en.png',
        screen: 'import-preview',
        light: true,
      );
      await shoot(
        'v19-import-done-dark-en.png',
        screen: 'import-done',
        light: false,
      );
      await shoot('v19-sync-off-dark-en.png', screen: 'sync-off', light: false);
      await shoot(
        'v19-sync-connected-dark-en.png',
        screen: 'sync-connected',
        light: false,
      );
      await shoot(
        'v19-sync-connected-light-en.png',
        screen: 'sync-connected',
        light: true,
      );
    },
    skip: (Platform.environment['KEYVAULT_V19_SHOTS'] ?? '').isEmpty,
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
