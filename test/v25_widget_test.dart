import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_sync_page.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('cloud sync lists all seven providers', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'sync', light: false);
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('OneDrive'), findsOneWidget);
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('iCloud Drive'), findsOneWidget);
    expect(find.text('WebDAV'), findsOneWidget);
    expect(find.text('S3-compatible'), findsOneWidget);
    expect(find.text('Local Folder'), findsOneWidget);
    expect(find.byKey(const Key('setting-help-cloud-sync')), findsOneWidget);
    expect(find.text('Coming soon'), findsNothing);
  });

  testWidgets('solid setup sheet uses an opaque overlay', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'sync-setup-solid',
      light: true,
      liquidGlass: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CloudSetupSheet), findsOneWidget);
    expect(find.byKey(const Key('solid-overlay')), findsWidgets);
    expect(find.text('Server URL'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Bearer token'), findsOneWidget);
    expect(find.text('Remote folder'), findsOneWidget);
    expect(find.text('Test connection'), findsOneWidget);
    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields.length, greaterThanOrEqualTo(2));
    final first = tester.getRect(find.byType(TextField).at(0));
    final second = tester.getRect(find.byType(TextField).at(1));
    expect(second.top - first.bottom, greaterThanOrEqualTo(12));
  });

  testWidgets('korean cloud sync labels are localized', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'sync',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('클라우드 동기화'), findsWidgets);
    expect(find.text('로컬 폴더'), findsOneWidget);
    expect(find.text('설정되지 않음'), findsWidgets);
  });
}
