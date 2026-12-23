import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_sync_page.dart';
import 'package:keyvault/src/folder_sync.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugFolderSyncAndroid = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(folderChannel, null);
  });

  test('friendly folder labels hide raw content URIs', () {
    expect(
      friendlyFolderLabel(
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
        '',
      ),
      'Documents',
    );
    expect(
      friendlyFolderLabel(
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
        'Documents',
      ),
      'Documents',
    );
    expect(
      isAndroidTreeUri(
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
      ),
      isTrue,
    );
  });

  test('android local folder channel reads and writes the tree vault', () async {
    debugFolderSyncAndroid = true;
    final store = <String, Uint8List>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(folderChannel, (call) async {
          final args = call.arguments is Map
              ? Map<String, Object?>.from(call.arguments as Map)
              : <String, Object?>{};
          final uri = '${args['uri'] ?? ''}';
          switch (call.method) {
            case 'pickLocal':
              return {
                'uri':
                    'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
                'name': 'Documents',
              };
            case 'checkLocal':
              return true;
            case 'readLocal':
              return store[uri] ?? Uint8List(0);
            case 'writeLocal':
              store[uri] = args['bytes']! as Uint8List;
              return null;
            default:
              return null;
          }
        });

    final picked = await pickLocalFolder();
    expect(picked, isNotNull);
    expect(picked!.name, 'Documents');
    expect(picked.uri.startsWith('content:'), isTrue);
    await checkLocalFolderAccess(picked.uri);
    await writeLocalFolderVault(picked.uri, Uint8List.fromList(const [9, 8, 7]));
    expect(await readLocalFolderVault(picked.uri), Uint8List.fromList(const [9, 8, 7]));
  });

  testWidgets('local folder sheet is one-tap and has no path field', (
    tester,
  ) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'sync-folder-setup',
      light: true,
      liquidGlass: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CloudSetupSheet), findsOneWidget);
    expect(find.byKey(const Key('solid-overlay')), findsWidgets);
    expect(find.byKey(const Key('cloud-choose-folder')), findsOneWidget);
    expect(find.text('Choose folder'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('android local folder pick connects and syncs', (tester) async {
    debugFolderSyncAndroid = true;
    final store = <String, Uint8List>{};
    var wrote = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(folderChannel, (call) async {
          final args = call.arguments is Map
              ? Map<String, Object?>.from(call.arguments as Map)
              : <String, Object?>{};
          final uri = '${args['uri'] ?? ''}';
          switch (call.method) {
            case 'pickLocal':
              return {
                'uri':
                    'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
                'name':
                    'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
              };
            case 'checkLocal':
              return true;
            case 'readLocal':
              return store[uri] ?? Uint8List(0);
            case 'writeLocal':
              store[uri] = args['bytes']! as Uint8List;
              wrote = true;
              return null;
            default:
              return null;
          }
        });

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'settings',
      light: false,
      size: const Size(412, 1400),
    );
    await tester.tap(find.text('Cloud Sync'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.ensureVisible(find.text('Local Folder'));
    await tester.pump();
    await tester.tap(find.text('Local Folder'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Choose folder'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud-choose-folder')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(wrote, isTrue);
    expect(find.text('Local Folder'), findsWidgets);
    expect(find.text('Synced'), findsWidgets);
    expect(find.text('Sync failed'), findsNothing);
  });

  testWidgets('revoked local folder permission shows Sync failed', (
    tester,
  ) async {
    debugFolderSyncAndroid = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(folderChannel, (call) async {
          switch (call.method) {
            case 'pickLocal':
              return {
                'uri':
                    'content://com.android.externalstorage.documents/tree/primary%3ADocuments',
                'name': 'Documents',
              };
            case 'checkLocal':
            case 'readLocal':
            case 'writeLocal':
              throw PlatformException(code: 'folder', message: 'permission');
            default:
              return null;
          }
        });

    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'settings',
      light: false,
      size: const Size(412, 1400),
    );
    await tester.tap(find.text('Cloud Sync'));
    await tester.pump();
    await tester.ensureVisible(find.text('Local Folder'));
    await tester.pump();
    await tester.tap(find.text('Local Folder'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('cloud-choose-folder')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sync failed'), findsWidgets);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Synced'), findsNothing);
  });

  testWidgets('autofill settings show the live TOTP toggle only', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'autofill',
      light: false,
    );
    await tester.scrollUntilVisible(
      find.text('Auto-copy one-time codes'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Auto-copy one-time codes'), findsOneWidget);
    expect(find.byKey(const Key('setting-auto-copy-totp')), findsOneWidget);
    expect(find.text('Autofill using accessibility'), findsNothing);
    expect(find.text('Match exact website address'), findsNothing);
    expect(find.text('Coming soon'), findsNothing);
    expect(find.text('준비 중'), findsNothing);
  });
}
