import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/src/rust/api/vault.dart' as rust;

import 'folder_sync_platform.dart'
    if (dart.library.io) 'folder_sync_platform_io.dart';

export 'folder_sync_platform.dart'
    if (dart.library.io) 'folder_sync_platform_io.dart';

const folderChannel = MethodChannel('app.keyvault/folder');

class PickedFolder {
  const PickedFolder({required this.uri, required this.name});

  final String uri;
  final String name;
}

String readableFolderPath(
  String uri,
  String name, {
  String internalStorage = 'Internal storage',
}) {
  if (isAndroidTreeUri(uri)) {
    final fromUri = readablePathFromTreeUri(
      uri,
      internalStorage: internalStorage,
    );
    if (fromUri.isNotEmpty) {
      return fromUri;
    }
  }
  final trimmedUri = uri.trim();
  if (trimmedUri.isNotEmpty && !isAndroidTreeUri(trimmedUri)) {
    return trimmedUri;
  }
  final trimmed = name.trim();
  if (trimmed.isNotEmpty && !trimmed.toLowerCase().startsWith('content:')) {
    return trimmed;
  }
  return trimmedUri.isNotEmpty ? trimmedUri : 'Folder';
}

String readablePathFromTreeUri(
  String uri, {
  String internalStorage = 'Internal storage',
}) {
  final decoded = Uri.decodeFull(uri);
  final tree = decoded.contains('/tree/')
      ? decoded.split('/tree/').last
      : decoded;
  final documentId = tree.split('/document/').first.trim();
  if (documentId.isEmpty || documentId.toLowerCase().startsWith('content:')) {
    return '';
  }
  final colon = documentId.indexOf(':');
  if (colon < 0) {
    return documentId;
  }
  final volume = documentId.substring(0, colon).trim();
  final rest = documentId.substring(colon + 1).trim();
  final root = volume.toLowerCase() == 'primary' ? internalStorage : volume;
  if (root.isEmpty) {
    return rest;
  }
  if (rest.isEmpty) {
    return root;
  }
  return '$root/$rest';
}

String friendlyFolderLabel(String uri, String name) {
  return readableFolderPath(uri, name);
}

bool isAndroidTreeUri(String uri) => uri.startsWith('content:');

Future<PickedFolder?> pickLocalFolder() async {
  if (kIsWeb) {
    return null;
  }
  if (folderSyncIsAndroid) {
    return _pickAndroidFolder('pickLocal');
  }
  final picked = await FilePicker.pickDirectory(dialogTitle: 'Keyvault');
  if (picked == null) {
    return null;
  }
  final path = picked.toFilePath();
  if (path.isEmpty) {
    return null;
  }
  return PickedFolder(uri: path, name: path);
}

Future<Uint8List> readLocalFolderVault(String uri) async {
  if (kIsWeb || uri.isEmpty) {
    return Uint8List(0);
  }
  if (folderSyncIsAndroid || isAndroidTreeUri(uri)) {
    try {
      final bytes = await folderChannel.invokeMethod<Uint8List>('readLocal', {
        'uri': uri,
      });
      return bytes ?? Uint8List(0);
    } on MissingPluginException {
      throw Exception('not_found');
    }
  }
  final file = File('$uri${Platform.pathSeparator}keyvault.kvault');
  if (!file.existsSync()) {
    final nested = File(
      '$uri${Platform.pathSeparator}Keyvault${Platform.pathSeparator}vault.keyvault',
    );
    if (nested.existsSync()) {
      return nested.readAsBytes();
    }
    final direct = File('$uri${Platform.pathSeparator}vault.keyvault');
    if (direct.existsSync()) {
      return direct.readAsBytes();
    }
    return Uint8List(0);
  }
  return file.readAsBytes();
}

Future<void> writeLocalFolderVault(String uri, Uint8List bytes) async {
  if (kIsWeb || uri.isEmpty) {
    throw Exception('not_found');
  }
  if (folderSyncIsAndroid || isAndroidTreeUri(uri)) {
    try {
      await folderChannel.invokeMethod<void>('writeLocal', {
        'uri': uri,
        'bytes': bytes,
      });
    } on MissingPluginException {
      throw Exception('not_found');
    }
    return;
  }
  final file = File('$uri${Platform.pathSeparator}keyvault.kvault');
  await file.writeAsBytes(bytes, flush: true);
}

Future<void> persistSyncUri(String uri) async {
  if (kIsWeb || uri.isEmpty || !folderSyncIsAndroid || !isAndroidTreeUri(uri)) {
    return;
  }
  try {
    await folderChannel.invokeMethod<void>('persist', {'uri': uri});
  } on MissingPluginException {
    return;
  }
}

Future<void> checkLocalFolderAccess(String uri) async {
  if (kIsWeb || uri.isEmpty) {
    throw Exception('not_found');
  }
  if (folderSyncIsAndroid || isAndroidTreeUri(uri)) {
    try {
      await folderChannel.invokeMethod<void>('checkLocal', {'uri': uri});
    } on MissingPluginException {
      throw Exception('not_found');
    }
    return;
  }
  if (!Directory(uri).existsSync()) {
    throw Exception('not_found');
  }
}

Future<PickedFolder?> _pickAndroidFolder(String method) async {
  Map<String, String>? raw;
  try {
    raw = await folderChannel.invokeMapMethod<String, String>(method);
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
  return PickedFolder(uri: uri, name: friendlyFolderLabel(uri, name));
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
  return PickedFolder(uri: uri, name: friendlyFolderLabel(uri, name));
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
