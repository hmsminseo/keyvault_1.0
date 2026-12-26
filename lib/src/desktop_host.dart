import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/app_name.dart';

const desktopChannel = MethodChannel('app.keyvault/desktop');

/// Test override. Null uses the real operating system.
@visibleForTesting
bool? debugDesktopHostOverride;

bool get isDesktopOs {
  if (kIsWeb) {
    return false;
  }
  final override = debugDesktopHostOverride;
  if (override != null) {
    return override;
  }
  if (Platform.isAndroid || Platform.isIOS) {
    return false;
  }
  return Platform.isLinux || Platform.isWindows || Platform.isMacOS;
}

const double kDesktopMinWidth = 840;
const double kDesktopMinHeight = 600;
const double kDesktopDefaultWidth = 1280;
const double kDesktopDefaultHeight = 800;

Directory desktopRuntimeDir() {
  final override = Platform.environment['KEYVAULT_IPC_DIR'];
  if (override != null && override.isNotEmpty) {
    return Directory(override);
  }
  if (Platform.isWindows) {
    final base = Platform.environment['LOCALAPPDATA'] ?? Directory.systemTemp.path;
    return Directory('$base${Platform.pathSeparator}Keyvault');
  }
  final runtime = Platform.environment['XDG_RUNTIME_DIR'];
  if (runtime != null && runtime.isNotEmpty) {
    return Directory('$runtime${Platform.pathSeparator}keyvault');
  }
  return Directory(
    '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault',
  );
}

Future<void> writeDesktopPrefs({
  required bool autoCopyTotp,
  required bool pairingEnabled,
}) async {
  writeDesktopPrefsSync(
    autoCopyTotp: autoCopyTotp,
    pairingEnabled: pairingEnabled,
  );
}

void writeDesktopPrefsSync({
  required bool autoCopyTotp,
  required bool pairingEnabled,
}) {
  if (!isDesktopOs) {
    return;
  }
  try {
    final dir = desktopRuntimeDir();
    dir.createSync(recursive: true);
    File('${dir.path}${Platform.pathSeparator}prefs.json').writeAsStringSync(
      jsonEncode({'auto_copy_totp': autoCopyTotp}),
    );
    File('${dir.path}${Platform.pathSeparator}pairing.json').writeAsStringSync(
      jsonEncode({'enabled': pairingEnabled}),
    );
  } catch (_) {
    // Headless tests and locked-down desktops can skip the sidecar files.
  }
}

Future<bool> desktopVaultStillOpen(bool Function() probe) async {
  try {
    return probe();
  } catch (_) {
    return false;
  }
}

Future<void> configureDesktopWindow() async {
  if (!isDesktopOs) {
    return;
  }
  try {
    await desktopChannel.invokeMethod<void>('configure', {
      'minWidth': kDesktopMinWidth,
      'minHeight': kDesktopMinHeight,
      'width': kDesktopDefaultWidth,
      'height': kDesktopDefaultHeight,
      'title': kAppName,
    });
  } on MissingPluginException {
    // Headless Linux and widget tests have no window channel.
  } catch (_) {}
}

Future<bool> desktopTraySupported() async {
  if (!isDesktopOs) {
    return false;
  }
  try {
    final supported = await desktopChannel.invokeMethod<bool>('traySupported');
    return supported ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> setCloseToTrayNative(bool enabled) async {
  if (!isDesktopOs) {
    return;
  }
  try {
    await desktopChannel.invokeMethod<void>('setCloseToTray', {
      'enabled': enabled,
    });
  } catch (_) {}
}

String? findNmhBinary() {
  final exe = File(Platform.resolvedExecutable);
  final dir = exe.parent.path;
  final names = Platform.isWindows
      ? ['keyvault-nmh.exe', 'keyvault-nmh']
      : ['keyvault-nmh'];
  for (final name in names) {
    final candidate = File('$dir${Platform.pathSeparator}$name');
    if (candidate.existsSync()) {
      return candidate.path;
    }
  }
  final dev = File(
    '${Directory.current.path}${Platform.pathSeparator}rust${Platform.pathSeparator}target${Platform.pathSeparator}release${Platform.pathSeparator}${Platform.isWindows ? 'keyvault-nmh.exe' : 'keyvault-nmh'}',
  );
  if (dev.existsSync()) {
    return dev.path;
  }
  return null;
}

List<Directory> nativeMessagingDirs() {
  final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) {
    return const [];
  }
  if (Platform.isLinux) {
    return [
      Directory('$home/.config/google-chrome/NativeMessagingHosts'),
      Directory('$home/.config/chromium/NativeMessagingHosts'),
      Directory('$home/.config/microsoft-edge/NativeMessagingHosts'),
      Directory('$home/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts'),
      Directory('$home/.mozilla/native-messaging-hosts'),
    ];
  }
  if (Platform.isMacOS) {
    return [
      Directory('$home/Library/Application Support/Google/Chrome/NativeMessagingHosts'),
      Directory('$home/Library/Application Support/Chromium/NativeMessagingHosts'),
      Directory('$home/Library/Application Support/Microsoft Edge/NativeMessagingHosts'),
      Directory(
        '$home/Library/Application Support/BraveSoftware/Brave-Browser/NativeMessagingHosts',
      ),
      Directory('$home/Library/Application Support/Mozilla/NativeMessagingHosts'),
    ];
  }
  if (Platform.isWindows) {
    final local = Platform.environment['LOCALAPPDATA'] ?? home;
    return [Directory('$local\\Keyvault\\NativeMessagingHosts')];
  }
  return const [];
}

const kChromeExtensionId = 'keyvaultchromeextensionid0001';
const kNmhHostName = 'app.keyvault.nmh';

Map<String, Object?> chromeHostManifest(String nmhPath) {
  return {
    'name': kNmhHostName,
    'description': 'Keyvault desktop native messaging host',
    'path': nmhPath,
    'type': 'stdio',
    'allowed_origins': ['chrome-extension://$kChromeExtensionId/'],
  };
}

Map<String, Object?> firefoxHostManifest(String nmhPath) {
  return {
    'name': kNmhHostName,
    'description': 'Keyvault desktop native messaging host',
    'path': nmhPath,
    'type': 'stdio',
    'allowed_extensions': ['keyvault@keyvault'],
  };
}

Future<int> installBrowserIntegration({String? nmhPath}) async {
  final path = nmhPath ?? findNmhBinary();
  if (path == null) {
    return 0;
  }
  var written = 0;
  for (final dir in nativeMessagingDirs()) {
    await dir.create(recursive: true);
    final firefox = dir.path.contains('mozilla') || dir.path.contains('Mozilla');
    final manifest = firefox ? firefoxHostManifest(path) : chromeHostManifest(path);
    final file = File('${dir.path}${Platform.pathSeparator}$kNmhHostName.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(manifest));
    written += 1;
  }
  if (Platform.isWindows) {
    await _writeWindowsNativeMessagingRegistry(path);
  }
  return written;
}

Future<void> _writeWindowsNativeMessagingRegistry(String nmhPath) async {
  final manifest = File(
    '${nativeMessagingDirs().first.path}\\$kNmhHostName.json',
  );
  final keys = [
    r'HKCU\Software\Google\Chrome\NativeMessagingHosts\app.keyvault.nmh',
    r'HKCU\Software\Chromium\NativeMessagingHosts\app.keyvault.nmh',
    r'HKCU\Software\Microsoft\Edge\NativeMessagingHosts\app.keyvault.nmh',
    r'HKCU\Software\BraveSoftware\Brave-Browser\NativeMessagingHosts\app.keyvault.nmh',
    r'HKCU\Software\Mozilla\NativeMessagingHosts\app.keyvault.nmh',
  ];
  for (final key in keys) {
    try {
      await Process.run('reg', [
        'add',
        key,
        '/ve',
        '/t',
        'REG_SZ',
        '/d',
        manifest.path,
        '/f',
      ]);
    } catch (_) {}
  }
}

bool browserIntegrationInstalled() {
  for (final dir in nativeMessagingDirs()) {
    final file = File('${dir.path}${Platform.pathSeparator}$kNmhHostName.json');
    if (file.existsSync()) {
      return true;
    }
  }
  return false;
}

Future<bool> desktopIpcPresent() async {
  final file = File(
    '${desktopRuntimeDir().path}${Platform.pathSeparator}ipc.json',
  );
  return file.existsSync();
}
