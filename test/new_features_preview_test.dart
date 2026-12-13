import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/new_features_preview.dart';
import 'package:keyvault/src/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'writes the new feature preview screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_NEW_FEATURES']!;
      Directory(dir).createSync(recursive: true);
      addTearDown(
        () => tester.platformDispatcher.clearPlatformBrightnessTestValue(),
      );
      await _fonts(tester);
      const logical = Size(412, 893);
      const ratio = 1080 / 412;

      Future<void> shoot(
        Widget page,
        String name, {
        required bool light,
      }) async {
        await tester.binding.setSurfaceSize(logical);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = logical;
        tester.platformDispatcher.platformBrightnessTestValue = light
            ? Brightness.light
            : Brightness.dark;
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: liquidGlassTheme(
              reduced: false,
              brightness: Brightness.light,
            ),
            darkTheme: liquidGlassTheme(
              reduced: false,
              brightness: Brightness.dark,
            ),
            themeMode: light ? ThemeMode.light : ThemeMode.dark,
            themeAnimationDuration: Duration.zero,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: GlassBackdrop(child: page),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await _png(tester, '$dir/$name', ratio);
      }

      await shoot(
        const ImportPreview(warn: false),
        'import-map-light.png',
        light: true,
      );
      await shoot(
        const ImportPreview(warn: true),
        'import-dark.png',
        light: false,
      );
      await shoot(const HistoryPreview(), 'history-dark.png', light: false);
      await shoot(
        const AttachmentsPreview(),
        'attachments-dark.png',
        light: false,
      );
      await shoot(const ExpiryPreview(), 'expiry-dark.png', light: false);
      await shoot(const TravelPreview(), 'travel-dark.png', light: false);
      await shoot(const EmergencyPreview(), 'emergency-dark.png', light: false);
    },
    skip: (Platform.environment['KEYVAULT_NEW_FEATURES'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

Future<void> _fonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final sans = FontLoader('KeyvaultSans')
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
      ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
    await sans.load();
    final icons = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    final material = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons)));
    await material.load();
  });
}

Future<void> _png(WidgetTester tester, String path, double pixelRatio) async {
  RenderRepaintBoundary? boundary;
  var best = 0.0;
  for (final object in tester.allRenderObjects) {
    if (object is RenderRepaintBoundary) {
      final area = object.size.width * object.size.height;
      if (area > best) {
        boundary = object;
        best = area;
      }
    }
  }
  final image = await tester.runAsync(
    () => boundary!.toImage(pixelRatio: pixelRatio),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
  image!.dispose();
}
