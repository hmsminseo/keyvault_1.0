import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v27 settings vault screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V27_SETTINGS_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      Future<void> save(String name) async {
        final view = tester.binding.renderViews.single;
        final layer = view.debugLayer! as OffsetLayer;
        final image = await tester.runAsync(
          () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
        );
        final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png),
        );
        File('$dir/$name').writeAsBytesSync(data!.buffer.asUint8List());
        image!.dispose();
      }

      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-settings-vaults',
        light: false,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('setting-vaults')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await save('v27_phone_settings_vaults_dark.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-vaults-sheet',
        light: false,
      );
      await tester.pumpAndSettle();
      await save('v27_phone_vaults_sheet_dark.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-vaults-sheet',
        light: true,
      );
      await tester.pumpAndSettle();
      await save('v27_phone_vaults_sheet_light.png');
    },
    skip: (Platform.environment['KEYVAULT_V27_SETTINGS_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets(
    'writes mobile settings screenshot without the Desktop section',
    (tester) async {
      final path = Platform.environment['KEYVAULT_V27_NO_DESKTOP_SHOT']!;
      File(path).parent.createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-settings-vaults',
        light: false,
      );
      await tester.scrollUntilVisible(
        find.text('About'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.byKey(const Key('settings-desktop-section')), findsNothing);
      expect(find.text('Browser Extension'), findsNothing);

      final view = tester.binding.renderViews.single;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
        () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(path).writeAsBytesSync(data!.buffer.asUint8List());
      image!.dispose();
    },
    skip: (Platform.environment['KEYVAULT_V27_NO_DESKTOP_SHOT'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets(
    'writes r4 settings and long-press selection screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V27_R4_SHOTS']!;
      Directory(dir).createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      Future<void> save(String name) async {
        final view = tester.binding.renderViews.single;
        final layer = view.debugLayer! as OffsetLayer;
        final image = await tester.runAsync(
          () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
        );
        final data = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.png),
        );
        File('$dir/$name').writeAsBytesSync(data!.buffer.asUint8List());
        image!.dispose();
      }

      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-settings-vaults',
        light: false,
      );
      await tester.scrollUntilVisible(
        find.text('About'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.byKey(const Key('select-items')), findsNothing);
      expect(find.byKey(const Key('settings-desktop-section')), findsNothing);
      await save('v27_phone_settings_clean.png');

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-switcher',
        light: false,
      );
      await tester.longPress(find.text('Example Bank'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsWidgets);
      expect(find.byKey(const Key('bulk-bar')), findsOneWidget);
      expect(find.byKey(const Key('vault-bar')), findsNothing);
      await save('v27_phone_longpress_select.png');
    },
    skip: (Platform.environment['KEYVAULT_V27_R4_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets(
    'writes r5 floating selection screenshot',
    (tester) async {
      final path = Platform.environment['KEYVAULT_V27_R5_SHOT']!;
      File(path).parent.createSync(recursive: true);
      await tester.runAsync(() async {
        final sans = FontLoader('KeyvaultSans')
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Regular.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-SemiBold.otf'))
          ..addFont(rootBundle.load('assets/fonts/Pretendard-Bold.otf'));
        await sans.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons)));
        await material.load();
      });

      debugDesktopHostOverride = false;
      addTearDown(() => debugDesktopHostOverride = null);
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'v27-switcher',
        light: false,
      );
      await tester.longPress(find.text('Example Bank'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bulk-bar')), findsOneWidget);
      expect(find.byType(Checkbox), findsWidgets);

      final view = tester.binding.renderViews.single;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(
        () => layer.toImage(Offset.zero & view.size, pixelRatio: 1),
      );
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.png),
      );
      File(path).writeAsBytesSync(data!.buffer.asUint8List());
      image!.dispose();
    },
    skip: (Platform.environment['KEYVAULT_V27_R5_SHOT'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
