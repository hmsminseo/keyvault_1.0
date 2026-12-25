import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('recently deleted lists trashed items in English and Korean', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-trash',
      light: false,
    );
    expect(find.text('Recently deleted'), findsWidgets);
    expect(find.text('Restore'), findsWidgets);
    expect(find.text('Empty trash'), findsOneWidget);

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-trash',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('최근 삭제된 항목'), findsWidgets);
    expect(find.text('복원'), findsWidgets);
  });

  testWidgets('duplicate finder lists grouped logins', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-duplicates',
      light: false,
    );
    expect(find.text('Duplicate finder'), findsWidgets);
    expect(find.text('Merge'), findsWidgets);
  });

  testWidgets('sync conflict review shows keep actions', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-conflicts',
      light: false,
    );
    expect(find.text('Conflict review'), findsWidgets);
    expect(find.text('Keep this device'), findsOneWidget);
    expect(find.text('Keep synced version'), findsOneWidget);
    expect(find.text('Keep both'), findsOneWidget);
  });

  testWidgets('wifi item detail offers share via QR', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'v271-wifi',
      light: false,
    );
    expect(find.text('Share via QR'), findsOneWidget);
    await tester.tap(find.text('Share via QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.textContaining('Keyvault-Home'), findsWidgets);
  });
}
