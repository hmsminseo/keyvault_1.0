import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets("Don't fill is the primary signer action", (tester) async {
    await tester.pumpWidget(
      _app(const AutofillSignerPage(onDontFill: _noop, onTrust: _ignore)),
    );
    expect(find.widgetWithText(FilledButton, "Don't fill"), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, 'Trust new signature'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Trust new signature'),
      findsNothing,
    );
  });

  testWidgets('an existing username offers Update password', (tester) async {
    await tester.pumpWidget(
      _app(
        AutofillSavePage(
          update: true,
          title: 'Example Bank',
          username: 'ada@example.com',
          onConfirm: _noop,
          onCancel: _noop,
        ),
      ),
    );
    expect(find.text('Update password?'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Update password'),
      findsOneWidget,
    );
    expect(find.text('Save to Keyvault?'), findsNothing);
  });

  testWidgets('a new sign-in offers Save to Keyvault', (tester) async {
    await tester.pumpWidget(
      _app(
        AutofillSavePage(
          update: false,
          title: 'Example Bank',
          username: 'ada@example.com',
          onConfirm: _noop,
          onCancel: _noop,
        ),
      ),
    );
    expect(find.text('Save to Keyvault?'), findsOneWidget);
    expect(find.text('Update password?'), findsNothing);
  });

  testWidgets(
    'writes the v17 autofill screenshots',
    (tester) async {
      final dir = Platform.environment['KEYVAULT_V17_SHOTS']!;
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
        AutofillSignerPage(
          askingPassword: true,
          onDontFill: _noop,
          onTrust: _ignore,
        ),
        'trust-signature-dark.png',
        light: false,
      );
      await shoot(
        AutofillSavePage(
          update: true,
          title: 'Example Bank',
          username: 'ada@example.com',
          onConfirm: _noop,
          onCancel: _noop,
        ),
        'update-password-dark.png',
        light: false,
      );
      await shoot(
        AutofillPickPage(
          choices: const [
            AutofillLoginChoice(
              id: '1',
              title: 'Example Bank',
              username: 'ada@example.com',
            ),
            AutofillLoginChoice(
              id: '2',
              title: 'Example Bank',
              username: 'work@example.com',
            ),
          ],
          onPick: _ignoreChoice,
        ),
        'pick-light.png',
        light: true,
      );
    },
    skip: (Platform.environment['KEYVAULT_V17_SHOTS'] ?? '').isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

void _noop() {}

void _ignore(String _) {}

void _ignoreChoice(AutofillLoginChoice _) {}

Widget _app(Widget home) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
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
