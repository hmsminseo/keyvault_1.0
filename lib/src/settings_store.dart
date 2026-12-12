import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeChoice { dark, light, system }

AppThemeChoice themeChoiceFrom(String? raw) {
  return switch (raw) {
    'light' => AppThemeChoice.light,
    'system' => AppThemeChoice.system,
    _ => AppThemeChoice.dark,
  };
}

/// Last generator choices. Generation itself stays in the Rust core.
class GeneratorSettings {
  GeneratorSettings({
    required this.passphrase,
    required this.length,
    required this.words,
    required this.lower,
    required this.upper,
    required this.digits,
    required this.symbols,
    required this.excludeAmbiguous,
    required this.separator,
  });

  factory GeneratorSettings.defaults() {
    return GeneratorSettings(
      passphrase: false,
      length: 20,
      words: 6,
      lower: true,
      upper: true,
      digits: true,
      symbols: true,
      excludeAmbiguous: true,
      separator: '-',
    );
  }

  bool passphrase;
  int length;
  int words;
  bool lower;
  bool upper;
  bool digits;
  bool symbols;
  bool excludeAmbiguous;
  String separator;

  bool get hasCharacterSet => lower || upper || digits || symbols;
}

class SettingsStore {
  SettingsStore({
    required this.autoLockSeconds,
    required this.biometricEnabled,
    required this.languageCode,
    required this.theme,
    required this.liquidGlass,
    required this.reduceTransparency,
    required this.auditMaxAgeDays,
    required this.generator,
    this.persist = true,
  });

  /// In-memory settings for tests and screenshots.
  SettingsStore.memory()
    : autoLockSeconds = 300,
      biometricEnabled = false,
      languageCode = null,
      theme = AppThemeChoice.dark,
      liquidGlass = false,
      reduceTransparency = false,
      auditMaxAgeDays = 180,
      generator = GeneratorSettings.defaults(),
      persist = false;

  static const timeouts = <int>[30, 60, 300, 900, 1800, 3600];

  int autoLockSeconds;
  bool biometricEnabled;
  String? languageCode;
  AppThemeChoice theme;

  /// Frosted Liquid Glass, in the brightness chosen by [theme].
  bool liquidGlass;
  bool reduceTransparency;
  int auditMaxAgeDays;
  final GeneratorSettings generator;
  final bool persist;

  static Future<SettingsStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString('language');
    final defaults = GeneratorSettings.defaults();
    final storedTheme = prefs.getString('theme');
    // Older builds stored Liquid Glass as the theme value. That look was dark.
    final legacyGlass = storedTheme == 'glass';
    final theme = storedTheme == null
        ? ((prefs.getBool('theme_light') ?? false)
              ? AppThemeChoice.light
              : AppThemeChoice.dark)
        : themeChoiceFrom(legacyGlass ? 'dark' : storedTheme);
    return SettingsStore(
      autoLockSeconds: prefs.getInt('auto_lock_seconds') ?? 300,
      biometricEnabled: prefs.getBool('biometric_enabled') ?? false,
      languageCode: language == null || language.isEmpty ? null : language,
      theme: theme,
      liquidGlass: legacyGlass || (prefs.getBool('liquid_glass') ?? false),
      reduceTransparency: prefs.getBool('reduce_transparency') ?? false,
      auditMaxAgeDays: prefs.getInt('audit_max_age_days') ?? 180,
      generator: GeneratorSettings(
        passphrase: prefs.getBool('gen_passphrase') ?? defaults.passphrase,
        length: prefs.getInt('gen_length') ?? defaults.length,
        words: prefs.getInt('gen_words') ?? defaults.words,
        lower: prefs.getBool('gen_lower') ?? defaults.lower,
        upper: prefs.getBool('gen_upper') ?? defaults.upper,
        digits: prefs.getBool('gen_digits') ?? defaults.digits,
        symbols: prefs.getBool('gen_symbols') ?? defaults.symbols,
        excludeAmbiguous:
            prefs.getBool('gen_ambiguous') ?? defaults.excludeAmbiguous,
        separator: prefs.getString('gen_separator') ?? defaults.separator,
      ),
    );
  }

  Future<void> save() async {
    if (!persist) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('auto_lock_seconds', autoLockSeconds);
    await prefs.setBool('biometric_enabled', biometricEnabled);
    await prefs.setString('theme', theme.name);
    await prefs.setBool('liquid_glass', liquidGlass);
    await prefs.setBool('reduce_transparency', reduceTransparency);
    await prefs.setInt('audit_max_age_days', auditMaxAgeDays);
    if (languageCode == null) {
      await prefs.remove('language');
    } else {
      await prefs.setString('language', languageCode!);
    }
    await prefs.setBool('gen_passphrase', generator.passphrase);
    await prefs.setInt('gen_length', generator.length);
    await prefs.setInt('gen_words', generator.words);
    await prefs.setBool('gen_lower', generator.lower);
    await prefs.setBool('gen_upper', generator.upper);
    await prefs.setBool('gen_digits', generator.digits);
    await prefs.setBool('gen_symbols', generator.symbols);
    await prefs.setBool('gen_ambiguous', generator.excludeAmbiguous);
    await prefs.setString('gen_separator', generator.separator);
  }
}
