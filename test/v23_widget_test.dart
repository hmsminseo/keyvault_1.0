import 'package:flutter_test/flutter_test.dart';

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
}
