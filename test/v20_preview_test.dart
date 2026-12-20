import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v20 expiry travel and attachments previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V20_SHOTS']!;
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
        Size size = const Size(440, 956),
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
        await tester.pump(const Duration(milliseconds: 400));
        final markContext = tester.element(find.byType(MaterialApp));
        await tester.runAsync(() {
          return precacheImage(
            const AssetImage('assets/brand/c3_key_shield.png'),
            markContext,
          );
        });
        await tester.pump();
        await _savePng(tester, '$dir/$name');
      }

      const ultra = Size(440, 956);
      const dual = Size(840, 904);
      const hinge = [
        ui.DisplayFeature(
          bounds: Rect.fromLTWH(406, 0, 28, 904),
          type: ui.DisplayFeatureType.hinge,
          state: ui.DisplayFeatureState.postureFlat,
        ),
      ];

      await shoot(
        'v20-detail-attachments-expiry-dark-en.png',
        screen: 'detail-v20',
        light: false,
        size: ultra,
      );
      await shoot(
        'v20-detail-attachments-expiry-dark-ko.png',
        screen: 'detail-v20',
        light: false,
        locale: const Locale('ko'),
        size: ultra,
      );
      await shoot(
        'v20-audit-expiring-dark-en.png',
        screen: 'audit-expiring',
        light: false,
        size: ultra,
      );
      await shoot(
        'v20-travel-mode-banner-dark-en.png',
        screen: 'travel-banner',
        light: false,
        size: ultra,
      );
      await shoot(
        'v20-settings-security-v20-dark-en.png',
        screen: 'security-v20',
        light: false,
        size: ultra,
      );
      await shoot(
        'v20-settings-security-v20-light-en.png',
        screen: 'security-v20',
        light: true,
        size: ultra,
      );
      await shoot(
        'v20-dual-pane-attachments-dark-en.png',
        screen: 'detail-v20',
        light: false,
        size: dual,
        displayFeatures: hinge,
      );
    },
    skip: (Platform.environment['KEYVAULT_V20_SHOTS'] ?? '').isEmpty,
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
