import 'dart:io';

import 'package:flutter/services.dart';
import 'package:keyvault/src/rust/api/vault.dart' as rust;

const folderChannel = MethodChannel('app.keyvault/folder');

class PickedFolder {
  const PickedFolder({required this.uri, required this.name});

  final String uri;
  final String name;
}

Future<PickedFolder?> pickSyncFolder({bool restore = false}) async {
  if (!Platform.isAndroid) {
    return null;
  }
  final raw = await folderChannel.invokeMapMethod<String, String>(
    restore ? 'pickRestore' : 'pick',
  );
  if (raw == null) {
    return null;
  }
  final uri = raw['uri'] ?? '';
  final name = raw['name'] ?? '';
  if (uri.isEmpty) {
    return null;
  }
  return PickedFolder(uri: uri, name: name);
}

String displaySyncFolder(String pickedName) {
  return rust.folderSyncDisplay(pickedDisplay: pickedName);
}

Future<void> writeFolderVault(String uri, Uint8List bytes) {
  return folderChannel.invokeMethod<void>('writeVault', {
    'uri': uri,
    'bytes': bytes,
  });
}

Future<void> writeFolderManifest(String uri, Uint8List bytes) {
  return folderChannel.invokeMethod<void>('writeManifest', {
    'uri': uri,
    'bytes': bytes,
  });
}

Future<Uint8List?> findFolderRestore(String uri) {
  return folderChannel.invokeMethod<Uint8List>('findRestore', {'uri': uri});
}

Future<void> releaseSyncFolder(String uri) {
  return folderChannel.invokeMethod<void>('release', {'uri': uri});
}

Future<void> syncFolderAttachments({
  required String uri,
  required String localDir,
  required List<String> liveIds,
}) {
  return folderChannel.invokeMethod<void>('syncAttachments', {
    'uri': uri,
    'localDir': localDir,
    'liveIds': liveIds,
  });
}

Future<void> restoreFolderAttachments({
  required String uri,
  required String localDir,
}) {
  return folderChannel.invokeMethod<void>('restoreAttachments', {
    'uri': uri,
    'localDir': localDir,
  });
}
