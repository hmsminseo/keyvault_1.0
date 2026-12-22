import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/src/rust/api/vault.dart' as rust;

import 'folder_sync_platform.dart'
    if (dart.library.io) 'folder_sync_platform_io.dart';

const folderChannel = MethodChannel('app.keyvault/folder');

class PickedFolder {
  const PickedFolder({required this.uri, required this.name});

  final String uri;
  final String name;
}

Future<PickedFolder?> pickSyncFolder({bool restore = false}) async {
  if (kIsWeb || !folderSyncIsAndroid) {
    return null;
  }
  Map<String, String>? raw;
  try {
    raw = await folderChannel.invokeMapMethod<String, String>(
      restore ? 'pickRestore' : 'pick',
    );
  } on MissingPluginException {
    return null;
  }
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

Future<void> writeFolderVault(String uri, Uint8List bytes) async {
  try {
    await folderChannel.invokeMethod<void>('writeVault', {
      'uri': uri,
      'bytes': bytes,
    });
  } on MissingPluginException {
    return;
  }
}

Future<void> writeFolderManifest(String uri, Uint8List bytes) async {
  try {
    await folderChannel.invokeMethod<void>('writeManifest', {
      'uri': uri,
      'bytes': bytes,
    });
  } on MissingPluginException {
    return;
  }
}

Future<Uint8List?> findFolderRestore(String uri) async {
  try {
    return await folderChannel.invokeMethod<Uint8List>('findRestore', {
      'uri': uri,
    });
  } on MissingPluginException {
    return null;
  }
}

Future<void> releaseSyncFolder(String uri) async {
  try {
    await folderChannel.invokeMethod<void>('release', {'uri': uri});
  } on MissingPluginException {
    return;
  }
}

Future<void> syncFolderAttachments({
  required String uri,
  required String localDir,
  required List<String> liveIds,
}) async {
  try {
    await folderChannel.invokeMethod<void>('syncAttachments', {
      'uri': uri,
      'localDir': localDir,
      'liveIds': liveIds,
    });
  } on MissingPluginException {
    return;
  }
}

Future<void> restoreFolderAttachments({
  required String uri,
  required String localDir,
}) async {
  try {
    await folderChannel.invokeMethod<void>('restoreAttachments', {
      'uri': uri,
      'localDir': localDir,
    });
  } on MissingPluginException {
    return;
  }
}
