import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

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
    final visa = tester.getTopLeft(find.text('Visa'));
    expect(favorites.dy, lessThan(bank.dy));
    expect(bank.dy, lessThan(visa.dy));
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
}
