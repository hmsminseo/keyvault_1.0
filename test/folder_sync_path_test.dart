import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/rust/frb_generated.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await RustLib.init();
  });

  test('sync display adds Keyvault once and restore finds both layouts', () {
    expect(folderNeedsChild(pickedName: 'Documents'), isTrue);
    expect(folderNeedsChild(pickedName: 'Keyvault'), isFalse);
    expect(folderNeedsChild(pickedName: 'keyvault'), isFalse);
    expect(
      folderSyncDisplay(pickedDisplay: 'Documents'),
      'Documents / Keyvault',
    );
    expect(
      folderSyncDisplay(pickedDisplay: 'Documents / Keyvault'),
      'Documents / Keyvault',
    );
    expect(folderSyncDisplay(pickedDisplay: 'Keyvault'), 'Keyvault');

    final root = Directory.systemTemp.createTempSync('kv-folder-sync');
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });
    final parent = Directory('${root.path}/Documents')..createSync();
    final sync = ensureSyncFolder(picked: parent.path);
    expect(sync, '${parent.path}/Keyvault');
    expect(Directory(sync).existsSync(), isTrue);
    expect(ensureSyncFolder(picked: parent.path), sync);

    File('$sync/vault.keyvault').writeAsBytesSync(const [1, 2, 3]);
    expect(findRestoreVault(picked: parent.path), '$sync/vault.keyvault');
    expect(findRestoreVault(picked: sync), '$sync/vault.keyvault');

    final already = Directory('${root.path}/Keyvault')..createSync();
    expect(ensureSyncFolder(picked: already.path), already.path);
    expect(Directory('${already.path}/Keyvault').existsSync(), isFalse);

    final legacy = Directory('${root.path}/Legacy')..createSync();
    File('${legacy.path}/vault.keyvault').writeAsBytesSync(const [4, 5]);
    expect(
      findRestoreVault(picked: legacy.path),
      '${legacy.path}/vault.keyvault',
    );
  });

  test('live folder sync writes vault, manifest, backups, and attachments', () async {
    final root = Directory.systemTemp.createTempSync('kv-live-sync');
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });
    final vaultPath = '${root.path}${Platform.pathSeparator}vault.keyvault';
    const master = 'correct horse battery staple';
    final created = await createVault(path: vaultPath, password: master);
    final itemId = saveItem(
      sessionId: created.sessionId,
      input: ItemInput(
        category: 'note',
        favorite: false,
        auditExcluded: false,
        tags: const [],
        travelSafe: false,
        customFields: const [],
        fields: const [
          FieldValue(key: 'title', value: 'Visa note', sensitive: false),
          FieldValue(key: 'body', value: 'sample', sensitive: true),
        ],
      ),
    );
    addAttachment(
      sessionId: created.sessionId,
      itemId: itemId,
      filename: 'scan.txt',
      bytes: 'attachment-bytes'.codeUnits,
    );
    final manifest = buildSyncManifest(
      sessionId: created.sessionId,
      nowMs: 1_797_724_800_000,
    );
    expect(parseSyncManifestAttachmentCount(bytes: manifest), 1);
    expect(String.fromCharCodes(manifest).contains('Visa'), isFalse);
    expect(String.fromCharCodes(manifest).contains('scan.txt'), isFalse);

    final parent = Directory('${root.path}/Documents')..createSync();
    final sync = ensureSyncFolder(picked: parent.path);
    writeFolderVault(
      syncDir: sync,
      bytes: File(vaultPath).readAsBytesSync(),
    );
    writeFolderManifest(syncDir: sync, bytes: manifest);
    final remote = ensureFolderAttachments(syncDir: sync);
    syncAttachmentFolder(
      localVault: vaultPath,
      remoteAttachmentsDir: remote,
      liveIds: liveAttachmentIds(sessionId: created.sessionId),
    );
    expect(File('$sync/vault.keyvault').existsSync(), isTrue);
    expect(File('$sync/sync.manifest').existsSync(), isTrue);
    expect(Directory('$sync/attachments').existsSync(), isTrue);
    expect(
      Directory('$sync/attachments')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.kvatt'))
          .length,
      1,
    );
    lockVault(sessionId: created.sessionId);
  });
}
