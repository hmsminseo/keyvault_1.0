import 'dart:io';

import 'package:flutter/services.dart';
import 'package:keyvault/src/autofill_flow.dart';
import 'package:keyvault/src/passkey_flow.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/rust/frb_generated.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

@pragma('vm:entry-point')
Future<void> autofillMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  await RustLib.init();
  final settings = await SettingsStore.load();
  final path = await _vaultPath();
  runApp(
    AutofillApp(
      vaultPath: path,
      settings: settings,
      biometrics: PlatformBiometric(),
    ),
  );
}

@pragma('vm:entry-point')
Future<void> passkeyMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  await RustLib.init();
  final settings = await SettingsStore.load();
  final path = await _vaultPath();
  runApp(
    PasskeyApp(
      vaultPath: path,
      settings: settings,
      biometrics: PlatformBiometric(),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(keyvaultStatusBar(Brightness.dark));
  }
  runApp(const _Boot());
}

class _Boot extends StatefulWidget {
  const _Boot();

  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  Widget? _app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    await RustLib.init();
    final screenshot = Platform.environment['KEYVAULT_SCREEN'];
    final language = Platform.environment['KEYVAULT_LANG'];
    final settings = screenshot == null
        ? await SettingsStore.load()
        : SettingsStore.memory();
    if (screenshot != null && (language == 'en' || language == 'ko')) {
      settings.languageCode = language;
    }
    final themeName = Platform.environment['KEYVAULT_THEME'];
    if (themeName == 'glass' || themeName == 'glass-dark') {
      settings.liquidGlass = true;
      settings.theme = AppThemeChoice.dark;
    } else if (themeName == 'glass-light') {
      settings.liquidGlass = true;
      settings.theme = AppThemeChoice.light;
    }
    if (Platform.environment['KEYVAULT_REDUCE'] == '1') {
      settings.liquidGlass = true;
      settings.reduceTransparency = true;
      if (themeName != 'glass-light') {
        settings.theme = AppThemeChoice.dark;
      }
    }
    final path = screenshot == null
        ? await _vaultPath()
        : await _screenshotPath();
    if (!mounted) {
      return;
    }
    setState(() {
      _app = KeyvaultApp(
        core: RustVaultCore(),
        settings: settings,
        biometrics: screenshot == null
            ? PlatformBiometric()
            : UnavailableBiometric(),
        vaultPath: path,
        screenshot: screenshot,
        textScale:
            double.tryParse(
              Platform.environment['KEYVAULT_TEXT_SCALE'] ?? '',
            ) ??
            1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return _app ?? const ColoredBox(color: Color(0xFF000000));
  }
}

Future<String> _vaultPath() async {
  final dir = await getApplicationSupportDirectory();
  return '${dir.path}${Platform.pathSeparator}vault.keyvault';
}

Future<String> _screenshotPath() async {
  final dir = Directory(
    '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-shot',
  );
  if (dir.existsSync()) {
    await dir.delete(recursive: true);
  }
  await dir.create(recursive: true);
  return '${dir.path}${Platform.pathSeparator}vault.keyvault';
}
