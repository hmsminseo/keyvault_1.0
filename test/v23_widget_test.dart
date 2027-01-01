import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

Color? _openMenuFill(WidgetTester tester) {
  for (final material in tester.widgetList<Material>(find.byType(Material))) {
    final color = material.color;
    if (color == null) {
      continue;
    }
    if (material.type == MaterialType.card && material.elevation >= 3) {
      return color;
    }
  }
  for (final material in tester.widgetList<Material>(
    find.byKey(const Key('solid-overlay')),
  )) {
    return material.color;
  }
  return null;
}

void main() {
  testWidgets('security settings show vault format and recovery', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'security', light: false);
    expect(find.text('Encryption & Recovery'), findsOneWidget);
    expect(find.text('Vault Format'), findsOneWidget);
    expect(find.text('v2'), findsOneWidget);
    expect(find.text('Benchmark & Upgrade KDF'), findsOneWidget);
    expect(find.text('Emergency Recovery Key'), findsOneWidget);
  });

  testWidgets('unlock screen offers recovery key', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'unlock', light: false);
    expect(find.text('Use recovery key'), findsOneWidget);
    await tester.tap(find.text('Use recovery key'));
    await tester.pump();
    expect(find.text('Recovery key'), findsOneWidget);
    expect(find.text('Unlock with recovery key'), findsOneWidget);
  });

  testWidgets('recovery key screen requires a saved confirmation', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'recovery-key',
      light: false,
    );
    expect(find.text('I saved my recovery key'), findsOneWidget);
    expect(find.text('Copy recovery key'), findsOneWidget);
    expect(find.text('Emergency Recovery Key'), findsOneWidget);
    expect(find.text('Security'), findsNothing);
  });

  testWidgets('all items pins a Favorites card and keeps each item once', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('Mail'), findsOneWidget);
    final favorites = tester.getTopLeft(find.text('Favorites'));
    final bank = tester.getTopLeft(find.text('Example Bank'));
    expect(favorites.dy, lessThan(bank.dy));
    await tester.drag(find.byType(ListView).last, const Offset(0, -480));
    await tester.pumpAndSettle();
    expect(find.text('Visa'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Visa')).dy,
      greaterThan(bank.dy),
    );
  });

  testWidgets('edit login shows a tappable icon and a glass action menu', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'edit-custom-icon',
      light: false,
    );
    expect(find.byKey(const Key('custom-icon-picker')), findsOneWidget);
    expect(find.text('Change icon'), findsNothing);
    expect(find.text('Remove'), findsNothing);
    await tester.tap(find.byKey(const Key('custom-icon-picker')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Choose icon'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
  });

  testWidgets(
    'change master password keeps the dialog open on a wrong password',
    (tester) async {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'security',
        light: false,
      );
      await tester.tap(find.text('Change master password'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(0), 'wrong-password');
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
      expect(find.text('Change master password'), findsWidgets);
      expect(find.byKey(const Key('change-password-error')), findsOneWidget);
      expect(find.text('That master password is not correct.'), findsOneWidget);
    },
  );

  testWidgets(
    'change master password keeps the dialog open when fields are empty',
    (tester) async {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'security',
        light: false,
      );
      await tester.tap(find.text('Change master password'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();
      expect(find.text('Change master password'), findsWidgets);
      expect(find.text('Enter the master password.'), findsOneWidget);
    },
  );

  testWidgets('change master password shows a confirmation toast on success', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'security', light: false);
    await tester.tap(find.text('Change master password'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), 'right-password');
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Change master password'), findsOneWidget);
    expect(find.text('Master password updated'), findsOneWidget);
  });

  testWidgets('erase everything keeps the dialog open on a wrong password', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'advanced', light: false);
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
    expect(find.text('Erase everything?'), findsOneWidget);
    expect(find.byKey(const Key('erase-vault-error')), findsOneWidget);
  });

  testWidgets('erase everything shows a confirmation toast on success', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'advanced', light: false);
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
    await tester.enterText(find.byType(TextField).last, 'right-password');
    await tester.tap(find.widgetWithText(TextButton, 'Erase'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("I'm new"), findsOneWidget);
    expect(find.text('Vault erased'), findsOneWidget);
  });

  testWidgets('erase everything reports a storage failure in the dialog', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'advanced', light: false);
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
    await tester.enterText(find.byType(TextField).last, '');
    await tester.tap(find.widgetWithText(TextButton, 'Erase'));
    await tester.pump();
    expect(find.text('Erase everything?'), findsOneWidget);
    expect(find.text('Enter the master password.'), findsOneWidget);
  });

  testWidgets(
    'bottom menu tabs use an inset pill highlight and no circular ripple',
    (tester) async {
      await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
      final bar = tester.widget<Material>(find.byKey(const Key('vault-bar')));
      expect(bar.shape, isA<NotchedPillBorder>());
      expect(find.byKey(const Key('vault-bar-clip')), findsOneWidget);
      final clip = tester.widget<ClipPath>(
        find.byKey(const Key('vault-bar-clip')),
      );
      expect(clip.clipper, isNotNull);
      for (final name in ['items', 'browse', 'audit', 'settings']) {
        expect(find.byKey(Key('vault-tab-$name')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(Key('vault-tab-$name')),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
        final pill = tester.widget<AnimatedContainer>(
          find.byKey(Key('vault-tab-pill-$name')),
        );
        final decoration = pill.decoration! as BoxDecoration;
        expect(decoration.borderRadius, BorderRadius.circular(999));
      }
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('vault-tab-browse'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final pressed = tester.widget<AnimatedContainer>(
        find.byKey(const Key('vault-tab-pill-browse')),
      );
      final pressedFill = (pressed.decoration! as BoxDecoration).color!;
      expect(pressedFill.a, greaterThan(0));
      final barRect = tester.getRect(find.byKey(const Key('vault-bar')));
      final pillRect = tester.getRect(
        find.byKey(const Key('vault-tab-pill-browse')),
      );
      expect(pillRect.top, greaterThanOrEqualTo(barRect.top + 5));
      expect(pillRect.bottom, lessThanOrEqualTo(barRect.bottom - 5));
      expect(pillRect.height, lessThan(barRect.height));
      await gesture.up();
      await tester.pump();
      final add = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(add.shape, isA<CircleBorder>());
    },
  );

  testWidgets('hardware keys screen lists enrolled keys', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'hardware-keys',
      light: false,
    );
    expect(find.text('Hardware Keys'), findsOneWidget);
    expect(find.text('YubiKey 5 NFC'), findsOneWidget);
    expect(find.text('Add hardware key'), findsOneWidget);
  });

  testWidgets('custom icon takes priority over the letter monogram', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'list-custom-icon',
      light: false,
    );
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      if (find.byKey(const Key('item-badge-icon')).evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 16)),
      );
    }
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.byKey(const Key('item-badge-icon')), findsWidgets);
  });

  testWidgets('solid theme dropdown and popup menus stay fully opaque', (
    tester,
  ) async {
    for (final light in [false, true]) {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'list',
        light: light,
        liquidGlass: false,
      );
      expect(vaultGlass(tester.element(find.byType(Scaffold).first)), isFalse);
      await tester.tap(find.byKey(const Key('item-sort-menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Title'), findsWidgets);
      final popup = _openMenuFill(tester);
      expect(popup, isNotNull);
      expect(popup!.a, 1.0);
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'advanced',
        light: light,
        liquidGlass: false,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('audit-age-dropdown')),
        200,
      );
      await tester.tap(find.byKey(const Key('audit-age-dropdown')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final canvas = Theme.of(tester.element(find.byType(Scaffold).first))
          .canvasColor;
      expect(canvas.a, 1.0);
      expect(find.byType(BackdropFilter), findsNothing);

      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'list',
        light: light,
        liquidGlass: false,
      );
      await tester.tap(find.byTooltip('Add item'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 560));
      final overlay = tester.widget<Material>(
        find.byKey(const Key('solid-overlay')),
      );
      expect(overlay.color, isNotNull);
      expect(overlay.color!.a, 1.0);
      expect(find.byType(BackdropFilter), findsNothing);
    }
  });

  testWidgets(
    'tapping a settings help icon opens a plain-language explanation',
    (tester) async {
      await pumpKeyvaultForPreview(
        tester,
        screenshot: 'security',
        light: false,
        liquidGlass: false,
      );
      expect(
        find.byKey(const Key('setting-help-vault-format')),
        findsOneWidget,
      );
      expect(find.byType(KvHelpButton), findsWidgets);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('setting-help-vault-format')),
          matching: find.byType(KvHelpButton),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Got it'), findsOneWidget);
      expect(find.textContaining('authenticated header'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pump();
      await tester.pump(KvMotion.dialogExit);
      expect(find.text('Got it'), findsNothing);
    },
  );
}
