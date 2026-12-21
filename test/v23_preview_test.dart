import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes v23 security and recovery previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V23_SHOTS']!;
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
        bool liquidGlass = true,
        Future<void> Function()? afterPump,
        Future<void> Function()? afterShot,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          size: size,
          liquidGlass: liquidGlass,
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
        if (afterShot != null) {
          await afterShot();
        }
      }

      await shoot(
        'settings_security_dark_phone.png',
        screen: 'security',
        light: false,
      );
      await shoot(
        'settings_security_light_phone.png',
        screen: 'security',
        light: true,
      );
      await shoot(
        'recovery_key_dark_phone.png',
        screen: 'recovery-key',
        light: false,
      );
      await shoot(
        'unlock_recovery_dark_phone.png',
        screen: 'unlock-recovery',
        light: false,
      );
      await shoot(
        'settings_security_dark_desktop.png',
        screen: 'security',
        light: false,
        size: const Size(1280, 800),
      );
      await shoot(
        'all_items_v23_dark_phone.png',
        screen: 'list',
        light: false,
        waitIcons: true,
      );
      await shoot(
        'all_items_v23_light_phone.png',
        screen: 'list',
        light: true,
        waitIcons: true,
      );
      await shoot(
        'all_items_v23_dark_desktop.png',
        screen: 'list',
        light: false,
        size: const Size(1280, 800),
        waitIcons: true,
      );
      await shoot(
        'edit_custom_icon_dark_phone.png',
        screen: 'edit-custom-icon',
        light: false,
        waitIcons: true,
      );
      await shoot(
        'edit_custom_icon_light_phone.png',
        screen: 'edit-custom-icon',
        light: true,
        waitIcons: true,
      );
      await shoot(
        'all_items_custom_icon_dark_phone.png',
        screen: 'list-custom-icon',
        light: false,
        waitIcons: true,
      );
      await shoot(
        'edit_icon_clean_dark_phone.png',
        screen: 'edit-custom-icon',
        light: false,
        waitIcons: true,
      );
      await shoot(
        'edit_icon_menu_dark_phone.png',
        screen: 'edit-icon-menu',
        light: false,
        waitIcons: true,
        afterPump: () async {
          await tester.tap(find.byKey(const Key('custom-icon-picker')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      TestGesture? heldTab;
      Future<void> holdBrowseTab() async {
        heldTab = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('vault-tab-browse'))),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
      }

      Future<void> releaseBrowseTab() async {
        await heldTab?.up();
        heldTab = null;
        await tester.pump();
      }

      await shoot(
        'menu_bar_pill_dark_phone.png',
        screen: 'list',
        light: false,
        afterPump: holdBrowseTab,
        afterShot: releaseBrowseTab,
      );
      await shoot(
        'menu_bar_pill_light_phone.png',
        screen: 'list',
        light: true,
        afterPump: holdBrowseTab,
        afterShot: releaseBrowseTab,
      );
      await shoot(
        'hardware_keys_dark_phone.png',
        screen: 'hardware-keys',
        light: false,
      );
      await shoot(
        'hardware_keys_light_phone.png',
        screen: 'hardware-keys',
        light: true,
      );
      await shoot(
        'hardware_key_tap_dark_phone.png',
        screen: 'hardware-tap',
        light: false,
      );
      await shoot(
        'hardware_keys_dark_desktop.png',
        screen: 'hardware-keys',
        light: false,
        size: const Size(1280, 800),
      );
      await shoot(
        'change_password_error_dark_phone.png',
        screen: 'security',
        light: false,
        afterPump: () async {
          await tester.tap(find.text('Change master password'));
          await tester.pump();
          await tester.enterText(
            find.byType(TextField).at(0),
            'wrong-password',
          );
          await tester.enterText(
            find.byType(TextField).at(1),
            'new-master-password-ok',
          );
          await tester.enterText(
            find.byType(TextField).at(2),
            'new-master-password-ok',
          );
          await tester.tap(find.widgetWithText(TextButton, 'Save'));
          await tester.pump();
          await tester.tap(find.text('Not now'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      await shoot(
        'erase_vault_error_dark_phone.png',
        screen: 'advanced',
        light: false,
        afterPump: () async {
          await tester.scrollUntilVisible(
            find.text('Erase everything'),
            200,
            scrollable: find.descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            ),
          );
          await tester.tap(find.text('Erase everything'));
          await tester.pump();
          await tester.enterText(find.byType(TextField).last, 'wrong-password');
          await tester.tap(find.widgetWithText(TextButton, 'Erase'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      await shoot(
        'edit_icon_menu_light_phone.png',
        screen: 'edit-icon-menu',
        light: true,
        waitIcons: true,
        afterPump: () async {
          await tester.tap(find.byKey(const Key('custom-icon-picker')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      await shoot(
        'solid_dropdown_dark_phone.png',
        screen: 'list',
        light: false,
        liquidGlass: false,
        waitIcons: true,
        afterPump: () async {
          await tester.tap(find.byKey(const Key('item-sort-menu')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      await shoot(
        'solid_dropdown_light_phone.png',
        screen: 'list',
        light: true,
        liquidGlass: false,
        waitIcons: true,
        afterPump: () async {
          await tester.tap(find.byKey(const Key('item-sort-menu')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
      await shoot(
        'settings_help_dark_phone.png',
        screen: 'security',
        light: false,
        liquidGlass: false,
      );
      await shoot(
        'settings_help_open_dark_phone.png',
        screen: 'security',
        light: false,
        liquidGlass: false,
        afterPump: () async {
          await tester.tap(
            find.descendant(
              of: find.byKey(const Key('setting-help-vault-format')),
              matching: find.byIcon(Icons.help_outline_rounded),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        },
      );
    },
    skip: (Platform.environment['KEYVAULT_V23_SHOTS'] ?? '').isEmpty,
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
