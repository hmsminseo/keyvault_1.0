import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/website_icon.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

Future<void> _waitForIcons(WidgetTester tester) async {
  for (var i = 0; i < 24; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    if (find.byKey(const Key('item-badge-icon')).evaluate().isNotEmpty) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 16)),
    );
  }
}

void main() {
  test('website icons stay off in a fresh settings store', () {
    expect(SettingsStore.memory().websiteIcons, isFalse);
  });

  testWidgets('website icons toggle defaults off and cache clear is shown', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'settings-icons',
      light: false,
    );
    expect(find.text('Website icons'), findsOneWidget);
    expect(
      find.text(
        'Off by default. When on, only bare domain names are requested.',
      ),
      findsOneWidget,
    );
    expect(find.text('Clear icon cache'), findsOneWidget);
    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('website-icons-toggle')),
    );
    expect(toggle.value, isFalse);
  });

  testWidgets('item rows fall back to the letter monogram when icons are off', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'settings', light: false);
    await tester.tap(find.text('All Items'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('item-badge-letter')), findsWidgets);
    expect(find.byKey(const Key('item-badge-icon')), findsNothing);
    final badge = tester.widget<Container>(
      find
          .ancestor(
            of: find.byKey(const Key('item-badge-letter')).first,
            matching: find.byType(Container),
          )
          .first,
    );
    expect((badge.decoration as BoxDecoration).shape, BoxShape.circle);
  });

  testWidgets('cached website icons render in a circular badge', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    await _waitForIcons(tester);
    expect(find.byKey(const Key('item-badge-icon')), findsWidgets);
    expect(find.byType(ClipOval), findsWidgets);
    final backing = tester.widget<ColoredBox>(
      find
          .ancestor(
            of: find.byKey(const Key('item-badge-icon')).first,
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(backing.color, websiteIconBacking(Brightness.dark));
    expect(backing.color, isNot(KvColors.badgeLogin));
    final image = tester.widget<RawImage>(
      find.byKey(const Key('item-badge-icon')).first,
    );
    expect(image.fit, BoxFit.cover);
    expect(image.width, 36);
    expect(image.height, 36);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.byKey(const Key('item-badge-icon')).first,
          matching: find.byType(ClipOval),
        ),
        matching: find.byType(Padding),
      ),
      findsNothing,
    );
  });

  testWidgets('search field text sits on the same centerline as the icon', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    final field = tester.getRect(find.byKey(const Key('item-search-field')));
    final hint = tester.getRect(find.text('Search 9 items'));
    final icon = tester.getRect(find.byIcon(Icons.search).first);
    expect(hint.center.dy, closeTo(icon.center.dy, 1.5));
    expect(field.center.dy, closeTo(icon.center.dy, 2));
    await tester.enterText(find.byKey(const Key('item-search-field')), 'Mail');
    await tester.pump();
    final typed = tester.getRect(find.text('Mail').first);
    expect(typed.center.dy, closeTo(icon.center.dy, 2));
  });

  testWidgets('browse search text is vertically centered', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'browse', light: false);
    final hint = tester.getRect(find.text('Search'));
    final icon = tester.getRect(find.byIcon(Icons.search).first);
    expect(hint.center.dy, closeTo(icon.center.dy, 1.5));
  });

  testWidgets('audit Fix next starts collapsed and expands on tap', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'audit', light: false);
    expect(find.byKey(const Key('fix-next-toggle')), findsOneWidget);
    expect(find.text('Fix next'), findsOneWidget);
    expect(find.byKey(const Key('fix-next-count')), findsOneWidget);
    expect(find.byKey(const Key('fix-next-items')), findsNothing);
    expect(find.text('Checks'), findsOneWidget);
    expect(find.text('Weak'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fix-next-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('fix-next-items')), findsOneWidget);
    expect(find.text('Fix'), findsWidgets);
  });

  testWidgets('copy confirmation uses the top pill toast', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'copy-toast', light: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Password copied'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 250));
  });
}
