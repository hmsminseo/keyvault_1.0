import 'package:shared_preferences/shared_preferences.dart';

class SettingsStore {
  SettingsStore({
    required this.autoLockSeconds,
    required this.biometricEnabled,
    required this.languageCode,
    this.persist = true,
  });

  /// In-memory settings for tests and screenshots.
  SettingsStore.memory()
    : autoLockSeconds = 300,
      biometricEnabled = false,
      languageCode = null,
      persist = false;

  static const timeouts = <int>[30, 60, 300, 900, 1800, 3600];

  int autoLockSeconds;
  bool biometricEnabled;
  String? languageCode;
  final bool persist;

  static Future<SettingsStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString('language');
    return SettingsStore(
      autoLockSeconds: prefs.getInt('auto_lock_seconds') ?? 300,
      biometricEnabled: prefs.getBool('biometric_enabled') ?? false,
      languageCode: language == null || language.isEmpty ? null : language,
    );
  }

  Future<void> save() async {
    if (!persist) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('auto_lock_seconds', autoLockSeconds);
    await prefs.setBool('biometric_enabled', biometricEnabled);
    if (languageCode == null) {
      await prefs.remove('language');
    } else {
      await prefs.setString('language', languageCode!);
    }
  }
}
