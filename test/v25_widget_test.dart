import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_sync_page.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('cloud sync shows file sync and one-tap accounts', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'sync', light: false);
    expect(
      find.text('Cloud File Sync (Google Drive or Device)'),
      findsOneWidget,
    );
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('OneDrive'), findsNothing);
    expect(find.text('Sign in with Microsoft'), findsNothing);
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('Sign in with Dropbox'), findsOneWidget);
    expect(find.text('iCloud Drive'), findsOneWidget);
    expect(find.text('Local Folder'), findsOneWidget);
    expect(find.byKey(const Key('setting-help-cloud-sync')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Advanced (Self-hosted)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Advanced (Self-hosted)'), findsOneWidget);
    expect(find.text('WebDAV'), findsNothing);
    expect(find.text('Client ID'), findsNothing);
  });

  testWidgets('solid cloud file sheet has no client id fields', (tester) async {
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
    expect(find.text('Create synced vault file'), findsOneWidget);
    expect(find.text('Open existing vault file'), findsOneWidget);
    expect(find.text('Client ID'), findsNothing);
    expect(find.text('Server URL'), findsNothing);
  });

  testWidgets('unconfigured sync shows Not configured, not Connected', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'sync', light: false);
    expect(find.text('Not configured'), findsWidgets);
    expect(find.text('Connected'), findsNothing);
  });

  testWidgets('failed sync shows Sync failed, not Connected', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'sync-failed',
      light: false,
    );
    expect(find.text('Sync failed'), findsWidgets);
    expect(find.text('Connected'), findsNothing);
  });

  testWidgets('korean cloud sync labels are localized', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'sync',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('클라우드 동기화'), findsWidgets);
    expect(find.text('Google로 로그인'), findsOneWidget);
    expect(find.text('로컬 폴더'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('고급 (직접 호스팅)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('고급 (직접 호스팅)'), findsOneWidget);
  });
}
