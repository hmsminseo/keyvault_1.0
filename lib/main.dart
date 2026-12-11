import 'dart:io';

import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/rust/frb_generated.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final screenshot = Platform.environment['KEYVAULT_SCREEN'];
  final language = Platform.environment['KEYVAULT_LANG'];
  final settings = screenshot == null
      ? await SettingsStore.load()
      : SettingsStore.memory();
  if (screenshot != null && (language == 'en' || language == 'ko')) {
    settings.languageCode = language;
  }
  final path = screenshot == null
      ? await _vaultPath()
      : await _screenshotPath();
  runApp(
    KeyvaultApp(
      core: RustVaultCore(),
      settings: settings,
      biometrics: screenshot == null ? PlatformBiometric() : UnavailableBiometric(),
      vaultPath: path,
      screenshot: screenshot,
      lightOnly: screenshot != null,
    ),
  );
}

Future<String> _vaultPath() async {
  final dir = await getApplicationSupportDirectory();
  return '${dir.path}${Platform.pathSeparator}vault.keyvault';
}

Future<String> _screenshotPath() async {
  final dir = Directory('${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-shot');
  if (dir.existsSync()) {
    await dir.delete(recursive: true);
  }
  await dir.create(recursive: true);
  return '${dir.path}${Platform.pathSeparator}vault.keyvault';
}
