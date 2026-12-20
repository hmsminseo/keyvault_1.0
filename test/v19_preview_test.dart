import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
        Size size = const Size(412, 915),
        List<ui.DisplayFeature> displayFeatures = const [],
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          locale: locale,
          size: size,
          displayFeatures: displayFeatures,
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
        final markContext = tester.element(find.byType(MaterialApp));
        await tester.runAsync(() {
          return precacheImage(
            const AssetImage('assets/brand/c3_key_shield.png'),
            markContext,
          );
        });
        await tester.pump();
        if (screen == 'detail' && size.width >= 600) {
          final title = locale.languageCode == 'ko' ? '업무 VPN' : 'Work VPN';
          final row = find.widgetWithText(ListTile, title);
          if (row.evaluate().isEmpty) {
            final list = find.descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            );
            if (list.evaluate().isNotEmpty) {
              await tester.scrollUntilVisible(row, 180, scrollable: list.first);
              await tester.pump();
            }
          } else {
            await tester.ensureVisible(row.first);
            await tester.pump();
          }
        }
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
      await shoot(
        'v19-fold-mini-cover-dark-en.png',
        screen: 'fold-cover-locked',
        light: false,
        size: const Size(360, 340),
      );
      await shoot(
        'v19-fold-mini-cover-2fa-dark-en.png',
        screen: 'fold-cover-2fa',
        light: false,
        size: const Size(360, 340),
      );
      await shoot(
        'v19-fold-flex-dark-en.png',
        screen: 'detail',
        light: false,
        size: const Size(412, 980),
        displayFeatures: const [
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(0, 476, 412, 28),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );
      await shoot(
        'v19-fold-ultra-dark-en.png',
        screen: 'list',
        light: false,
        size: const Size(440, 956),
      );
      await shoot(
        'v19-fold-ultra-light-en.png',
        screen: 'list',
        light: true,
        size: const Size(440, 956),
      );
      await shoot(
        'v19-fold-dual-dark-en.png',
        screen: 'detail',
        light: false,
        size: const Size(840, 904),
        displayFeatures: const [
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(406, 0, 28, 904),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureFlat,
          ),
        ],
      );
      await shoot(
        'v19-fold-dual-dark-ko.png',
        screen: 'detail',
        light: false,
        locale: const Locale('ko'),
        size: const Size(840, 904),
        displayFeatures: const [
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(406, 0, 28, 904),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureFlat,
          ),
        ],
      );
      await shoot(
        'v19-settings-main-dark-en.png',
        screen: 'settings',
        light: false,
      );
      await shoot(
        'v19-settings-advanced-dark-en.png',
        screen: 'advanced',
        light: false,
      );
      await shoot(
        'v19-fold-tri-dark-en.png',
        screen: 'detail',
        light: false,
        size: const Size(1180, 880),
        displayFeatures: const [
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(360, 0, 24, 880),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureFlat,
          ),
          ui.DisplayFeature(
            bounds: Rect.fromLTWH(784, 0, 24, 880),
            type: ui.DisplayFeatureType.hinge,
            state: ui.DisplayFeatureState.postureFlat,
          ),
        ],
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
