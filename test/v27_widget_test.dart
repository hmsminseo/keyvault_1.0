import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('vault switcher lists Personal and Work', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    expect(find.byKey(const Key('vault-switcher')), findsWidgets);
    await tester.tap(find.byKey(const Key('vault-switcher')).first);
    await tester.pumpAndSettle();
    expect(find.text('Personal'), findsWidgets);
    expect(find.text('Work'), findsOneWidget);
    expect(find.byKey(const Key('vault-new')), findsOneWidget);
    expect(find.byKey(const Key('vault-manage')), findsOneWidget);
  });

  testWidgets('custom fields and SSH detail are visible', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-custom',
      light: true,
    );
    expect(find.text('Deploy key'), findsWidgets);
    expect(find.text('Custom fields'), findsWidgets);
    expect(find.text('Host'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Copy public key'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Copy public key'), findsOneWidget);
  });

  testWidgets('SSH and API categories appear in the picker', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'v27-add', light: true);
    expect(find.text('SSH Key'), findsOneWidget);
    expect(find.text('API Token'), findsOneWidget);
  });

  testWidgets('bulk select bar appears after Select', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-switcher',
      light: false,
    );
    await tester.tap(find.byKey(const Key('select-items')));
    await tester.pump();
    expect(find.textContaining('selected'), findsOneWidget);
    expect(find.byKey(const Key('bulk-tag')), findsOneWidget);
  });

  testWidgets('emergency kit asks for the master password', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-kit-lock',
      light: true,
    );
    expect(find.byKey(const Key('emergency-kit')), findsOneWidget);
    expect(find.byKey(const Key('emergency-kit-password')), findsOneWidget);
  });

  testWidgets('vault switcher count matches the active vault live item count', (
    tester,
  ) async {
    debugDesktopHostOverride = true;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-desktop',
      light: false,
      size: const Size(1280, 800),
    );
    expect(find.text('Search 11 items'), findsOneWidget);
    expect(find.byKey(const Key('vault-switcher')), findsWidgets);
    expect(find.text('11 items'), findsOneWidget);
    expect(find.text('3 items'), findsNothing);
    expect(find.text('항목 0개'), findsNothing);
  });

  testWidgets('desktop vault switcher sits in the sidebar', (tester) async {
    debugDesktopHostOverride = true;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v27-desktop',
      light: false,
      size: const Size(1280, 800),
    );
    expect(find.byKey(const Key('vault-switcher')), findsWidgets);
    expect(find.text('Deploy key'), findsWidgets);
  });
}
