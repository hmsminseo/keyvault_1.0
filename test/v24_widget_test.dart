import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('passkeys chip lists saved passkeys', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'passkeys', light: false);
    expect(find.text('Example Bank'), findsWidgets);
    expect(find.text('Mail'), findsWidgets);
    expect(find.text('ES256'), findsWidgets);
    expect(find.text('Ed25519'), findsOneWidget);
  });

  testWidgets('passkeys settings card shows help', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    expect(find.text('Passkeys (Android Credential Manager)'), findsOneWidget);
    expect(find.byKey(const Key('setting-help-passkeys')), findsOneWidget);
  });

  testWidgets('korean passkeys chip is localized', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('Example Bank'), findsWidgets);
    await tester.drag(find.byType(ListView).first, const Offset(-240, 0));
    await tester.pump();
    expect(find.textContaining('패스키'), findsWidgets);
  });
}
