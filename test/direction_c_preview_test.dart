import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_pages.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets(
    'writes Direction C phone previews',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_C_SHOTS']!;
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
        bool addSheet = false,
        String? addCategory,
      }) async {
        await pumpKeyvaultForPreview(
          tester,
          screenshot: screen,
          light: light,
          locale: locale,
        );
        if (addSheet) {
          final controller = tester
              .widget<VaultBody>(find.byType(VaultBody))
              .controller;
          showModalBottomSheet<void>(
            context: tester.element(find.byType(VaultBody)),
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => AddItemSheet(
              controller: controller,
              initialCategory: addCategory,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byType(AddItemSheet), findsOneWidget);
        }
        await tester.pump(const Duration(milliseconds: 400));
        await _savePng(tester, '$dir/$name');
      }

      const shots = <(String, String)>[
        ('unlock', 'unlock'),
        ('list', 'list'),
        ('detail', 'detail'),
        ('generator', 'generator'),
        ('audit', 'audit'),
        ('welcome', 'welcome'),
        ('create', 'create'),
        ('biometric', 'biometric'),
        ('biometric-restore', 'biometric-restore'),
        ('settings', 'settings'),
        ('security', 'security'),
        ('appearance', 'appearance'),
        ('sync-off', 'sync-off'),
        ('sync-connected', 'sync-connected'),
        ('sync-syncing', 'sync-syncing'),
        ('sync-error', 'sync-error'),
        ('sync-conflict', 'sync-conflict'),
        ('sync-restore', 'sync-restore'),
        ('autofill', 'autofill'),
        ('sharing', 'sharing'),
      ];

      for (final shot in shots) {
        await shoot('${shot.$1}-dark-en.png', screen: shot.$2, light: false);
        await shoot('${shot.$1}-light-en.png', screen: shot.$2, light: true);
      }
      await shoot(
        'list-dark-ko.png',
        screen: 'list',
        light: false,
        locale: const Locale('ko'),
      );
      await shoot(
        'list-light-ko.png',
        screen: 'list',
        light: true,
        locale: const Locale('ko'),
      );
      await shoot(
        'settings-dark-ko.png',
        screen: 'settings',
        light: false,
        locale: const Locale('ko'),
      );
      await shoot(
        'settings-light-ko.png',
        screen: 'settings',
        light: true,
        locale: const Locale('ko'),
      );
      await shoot(
        'add-types-dark-en.png',
        screen: 'list',
        light: false,
        addSheet: true,
      );
      await shoot(
        'add-types-light-en.png',
        screen: 'list',
        light: true,
        addSheet: true,
      );
      await shoot(
        'add-login-dark-en.png',
        screen: 'list',
        light: false,
        addSheet: true,
        addCategory: 'login',
      );
      await shoot(
        'add-login-light-en.png',
        screen: 'list',
        light: true,
        addSheet: true,
        addCategory: 'login',
      );
    },
    skip: (Platform.environment['KEYVAULT_C_SHOTS'] ?? '').isEmpty,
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
