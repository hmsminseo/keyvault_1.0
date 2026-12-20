import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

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
  });

  testWidgets('cached website icons render in the item badge', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'list', light: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('item-badge-icon')), findsWidgets);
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
