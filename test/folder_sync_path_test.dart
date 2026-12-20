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
}
