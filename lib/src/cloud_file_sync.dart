import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'folder_sync_platform.dart'
    if (dart.library.io) 'folder_sync_platform_io.dart';

const cloudFileChannel = MethodChannel('app.keyvault/cloudfile');

class CloudFileTarget {
  const CloudFileTarget({required this.uri, required this.name});

  final String uri;
  final String name;
}

Future<CloudFileTarget?> createCloudVaultFile() async {
  if (kIsWeb) {
    return null;
  }
  if (folderSyncIsAndroid) {
    return _androidPick('create');
  }
  final uri = await FilePicker.saveFile(
    dialogTitle: 'keyvault.kvault',
    fileName: 'keyvault.kvault',
    bytes: Uint8List(0),
  );
  if (uri == null) {
    return null;
  }
  return CloudFileTarget(uri: uri.toFilePath(), name: 'keyvault.kvault');
}

Future<CloudFileTarget?> openCloudVaultFile() async {
  if (kIsWeb) {
    return null;
  }
  if (folderSyncIsAndroid) {
    return _androidPick('open');
  }
  final file = await FilePicker.pickFile(dialogTitle: 'keyvault.kvault');
  final path = file?.path;
  if (path == null || path.isEmpty) {
    return null;
  }
  return CloudFileTarget(uri: path, name: file!.name);
}

Future<Uint8List> readCloudVaultFile(String uri) async {
  if (kIsWeb) {
    return Uint8List(0);
  }
  if (folderSyncIsAndroid) {
    try {
      final bytes = await cloudFileChannel.invokeMethod<Uint8List>('read', {
        'uri': uri,
      });
      return bytes ?? Uint8List(0);
    } on MissingPluginException {
      return Uint8List(0);
    }
  }
  final file = File(uri);
  if (!file.existsSync()) {
    return Uint8List(0);
  }
  return file.readAsBytes();
}

Future<void> writeCloudVaultFile(String uri, Uint8List bytes) async {
  if (kIsWeb) {
    return;
  }
  if (folderSyncIsAndroid) {
    try {
      await cloudFileChannel.invokeMethod<void>('write', {
        'uri': uri,
        'bytes': bytes,
      });
    } on MissingPluginException {
      return;
    }
    return;
  }
  await File(uri).writeAsBytes(bytes, flush: true);
}

Future<void> persistCloudVaultFile(String uri) async {
  if (kIsWeb || !folderSyncIsAndroid || uri.isEmpty) {
    return;
  }
  try {
    await cloudFileChannel.invokeMethod<void>('persist', {'uri': uri});
  } on MissingPluginException {
    return;
  }
}

Future<void> releaseCloudVaultFile(String uri) async {
  if (kIsWeb || !folderSyncIsAndroid) {
    return;
  }
  try {
    await cloudFileChannel.invokeMethod<void>('release', {'uri': uri});
  } on MissingPluginException {
    return;
  }
}

Future<CloudFileTarget?> _androidPick(String method) async {
  try {
    final raw = await cloudFileChannel.invokeMapMethod<String, String>(method);
    if (raw == null) {
      return null;
    }
    final uri = raw['uri'] ?? '';
    final name = raw['name'] ?? 'keyvault.kvault';
    if (uri.isEmpty) {
      return null;
    }
    return CloudFileTarget(uri: uri, name: name);
  } on MissingPluginException {
    return null;
  }
}
