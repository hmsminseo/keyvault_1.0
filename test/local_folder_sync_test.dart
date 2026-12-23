import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_sync_page.dart';
import 'package:keyvault/src/desktop_host.dart';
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
      'Internal storage/Documents',
    );
    expect(
      readableFolderPath(
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FKeyVault',
        'KeyVault',
      ),
      'Internal storage/Documents/KeyVault',
    );
    expect(
      readablePathFromTreeUri(
        'content://com.android.externalstorage.documents/tree/primary%3A',
      ),
      'Internal storage',
    );
    expect(
      readablePathFromTreeUri(
        'content://com.android.externalstorage.documents/tree/1234-ABCD%3AFolder%2FSubfolder',
      ),
      '1234-ABCD/Folder/Subfolder',
    );
    expect(
      readableFolderPath('/home/harris/Vaults/Keyvault', 'Keyvault'),
      '/home/harris/Vaults/Keyvault',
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
    expect(picked!.name, 'Internal storage/Documents');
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
                'name': 'Documents',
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
    expect(find.text('Internal storage/Documents'), findsWidgets);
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
    expect(
      find.text(
        'After you copy a password, copy the current one-time code 5 seconds later.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('opening an item never copies a one-time code', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.keyvault/clipboard'),
      (call) async {
        if (call.method == 'setSensitive') {
          copied.add('${(call.arguments as Map)['text']}');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('app.keyvault/clipboard'),
        null,
      );
    });
    await pumpKeyvaultForPreview(tester, screenshot: 'detail', light: false);
    expect(copied, isEmpty);
    expect(find.text('287 082'), findsOneWidget);
  });

  testWidgets('password copy schedules the one-time code, not item open', (
    tester,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.keyvault/clipboard'),
      (call) async {
        if (call.method == 'setSensitive') {
          copied.add('${(call.arguments as Map)['text']}');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('app.keyvault/clipboard'),
        null,
      );
    });

    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(tester, screenshot: 'settings', light: false);
    await tester.tap(find.text('Autofill'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-auto-copy-totp')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('setting-auto-copy-totp')));
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Example Bank'));
    await tester.pump();
    expect(copied, isEmpty);

    await tester.tap(find.byTooltip('Copy password'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(copied, isNotEmpty);
    expect(copied.last, 'demo-bank-password');
    expect(
      find.text('Password copied — one-time code will copy in 5s'),
      findsOneWidget,
    );
    expect(find.text('Copy now'), findsOneWidget);

    final password = copied.last;
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Copy now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(copied.last, isNot(password));
    expect(copied.last, isNotEmpty);
    expect(find.text('One-time code copied'), findsWidgets);
  });
}
