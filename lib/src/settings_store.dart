import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeChoice { dark, light, system }

int _leadDays(int? raw) {
  if (raw == 7 || raw == 14 || raw == 30) {
    return raw!;
  }
  return 30;
}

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
    required this.unlockSound,
    required this.showItemCounts,
    required this.showSubtitles,
    required this.lockOnLeave,
    required this.hideSensitiveFields,
    required this.clipboardClearSeconds,
    required this.allowScreenshots,
    required this.auditMaxAgeDays,
    required this.generator,
    this.persist = true,
    this.biometricAsked = false,
    this.autoSync = false,
    this.folderName,
    this.folderUri,
    this.coverTwoFactorGlance = false,
    this.expiryReminders = false,
    this.expiryLeadDays = 30,
    this.travelMode = false,
    this.websiteIcons = false,
    this.autoCopyTotp = false,
    this.closeToTray = false,
    this.browserPairing = true,
    this.autofillInline = true,
    this.autofillCards = true,
    this.autofillIdentity = true,
    this.autofillSave = true,
    this.autofillFillTotp = true,
    this.swipeRightAction = 'copyPassword',
    this.swipeLeftAction = 'favorite',
  });

  /// In-memory settings for tests and screenshots.
  SettingsStore.memory()
    : autoLockSeconds = 60,
      biometricEnabled = false,
      languageCode = null,
      theme = AppThemeChoice.dark,
      liquidGlass = false,
      reduceTransparency = false,
      unlockSound = false,
      showItemCounts = true,
      showSubtitles = true,
      lockOnLeave = true,
      hideSensitiveFields = true,
      clipboardClearSeconds = 30,
      allowScreenshots = false,
      auditMaxAgeDays = 180,
      generator = GeneratorSettings.defaults(),
      persist = false,
      biometricAsked = false,
      autoSync = false,
      coverTwoFactorGlance = false,
      expiryReminders = false,
      expiryLeadDays = 30,
      travelMode = false,
      websiteIcons = false,
      autoCopyTotp = false,
      closeToTray = false,
      browserPairing = true,
      autofillInline = true,
      autofillCards = true,
      autofillIdentity = true,
      autofillSave = true,
      autofillFillTotp = true,
      swipeRightAction = 'copyPassword',
      swipeLeftAction = 'favorite';

  /// Seconds before an idle vault locks. Zero means the next idle check.
  static const timeouts = <int>[0, 30, 60, 300, 900];

  /// Clipboard clear choices. Zero means the clipboard is left alone.
  static const clipboardTimeouts = <int>[15, 30, 60, 0];

  int autoLockSeconds;
  bool biometricEnabled;
  String? languageCode;
  AppThemeChoice theme;

  /// Frosted Liquid Glass, in the brightness chosen by [theme].
  bool liquidGlass;
  bool reduceTransparency;

  /// A short click after a successful unlock.
  bool unlockSound;

  /// Counts beside Browse categories and tags.
  bool showItemCounts;

  /// Secondary line under a list title.
  bool showSubtitles;

  /// Lock when the app goes to the background.
  bool lockOnLeave;

  /// Mask passwords and card security codes until they are revealed.
  bool hideSensitiveFields;

  /// Seconds before a copied secret is cleared. Zero keeps it.
  int clipboardClearSeconds;

  /// When false, Android sets FLAG_SECURE.
  bool allowScreenshots;

  int auditMaxAgeDays;
  final GeneratorSettings generator;
  final bool persist;

  /// True after the first-time biometric opt-in was answered on this device.
  bool biometricAsked;

  /// One global Auto sync switch. Off until a folder is chosen.
  bool autoSync;

  /// Display name of the chosen sync folder. Null when folder sync is off.
  String? folderName;

  /// Persistable SAF tree URI. Null when folder sync is off.
  String? folderUri;

  /// When true, folding a Flip shut keeps a 2FA glance instead of locking.
  bool coverTwoFactorGlance;

  /// Local expiry reminders. Off until the user turns them on.
  bool expiryReminders;

  /// Days before expiry to start reminding. One of 7, 14, or 30.
  int expiryLeadDays;

  /// When true, only travel-safe items are shown.
  bool travelMode;

  /// Fetch website icons. Off until the user opts in. Only bare domains are sent.
  bool websiteIcons;

  /// After a password copy, also copy the current one-time code.
  bool autoCopyTotp;

  /// Desktop: hide the window in the tray instead of quitting, when a tray exists.
  bool closeToTray;

  /// Desktop: allow the browser extension to talk to this unlocked vault.
  bool browserPairing;

  /// Offer inline keyboard chips on Android 11 and later.
  bool autofillInline;

  /// Offer saved cards on payment forms.
  bool autofillCards;

  /// Offer saved identity items on name, address, phone, and email forms.
  bool autofillIdentity;

  /// Ask to save or update a login, card, or identity after a sign-in.
  bool autofillSave;

  /// Put the current one-time code into an OTP field after unlock.
  bool autofillFillTotp;

  /// Action for a swipe toward the end of a vault row. Right in LTR.
  String swipeRightAction;

  /// Action for a swipe toward the start of a vault row. Left in LTR.
  String swipeLeftAction;

  static const swipeActions = <String>[
    'copyPassword',
    'copyUsername',
    'favorite',
    'copyTotp',
    'trash',
    'off',
  ];

  static String normalizeSwipeAction(String? raw, String fallback) {
    if (raw != null && swipeActions.contains(raw)) {
      return raw;
    }
    return fallback;
  }

  static const expiryLeadChoices = <int>[7, 14, 30];

  static Future<SettingsStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final language = _storedString(prefs, 'language');
    final defaults = GeneratorSettings.defaults();
    final storedTheme = _storedString(prefs, 'theme');
    // Older builds stored Liquid Glass as the theme value. That look was dark.
    // 1.0 polish ignores liquid_glass and reduce_transparency, including values
    // of the wrong type, so an old preference cannot crash startup.
    final legacyGlass = storedTheme == 'glass';
    final theme = storedTheme == null
        ? ((_storedBool(prefs, 'theme_light') ?? false)
              ? AppThemeChoice.light
              : AppThemeChoice.dark)
        : themeChoiceFrom(legacyGlass ? 'dark' : storedTheme);
    return SettingsStore(
      autoLockSeconds: prefs.getInt('auto_lock_seconds') ?? 60,
      biometricEnabled: prefs.getBool('biometric_enabled') ?? false,
      languageCode: language == null || language.isEmpty ? null : language,
      theme: theme,
      liquidGlass: false,
      reduceTransparency: false,
      unlockSound: prefs.getBool('unlock_sound') ?? false,
      showItemCounts: prefs.getBool('show_item_counts') ?? true,
      showSubtitles: prefs.getBool('show_subtitles') ?? true,
      lockOnLeave: prefs.getBool('lock_on_leave') ?? true,
      hideSensitiveFields: prefs.getBool('hide_sensitive') ?? true,
      clipboardClearSeconds: prefs.getInt('clipboard_clear_seconds') ?? 30,
      allowScreenshots: prefs.getBool('allow_screenshots') ?? false,
      auditMaxAgeDays: prefs.getInt('audit_max_age_days') ?? 180,
      biometricAsked: prefs.getBool('biometric_asked') ?? false,
      autoSync: prefs.getBool('auto_sync') ?? false,
      folderName: prefs.getString('folder_name'),
      folderUri: prefs.getString('folder_uri'),
      coverTwoFactorGlance: prefs.getBool('cover_2fa_glance') ?? false,
      expiryReminders: prefs.getBool('expiry_reminders') ?? false,
      expiryLeadDays: _leadDays(prefs.getInt('expiry_lead_days')),
      travelMode: prefs.getBool('travel_mode') ?? false,
      websiteIcons: prefs.getBool('website_icons') ?? false,
      autoCopyTotp: prefs.getBool('auto_copy_totp') ?? false,
      closeToTray: prefs.getBool('close_to_tray') ?? false,
      browserPairing: prefs.getBool('browser_pairing') ?? true,
      autofillInline: prefs.getBool('autofill_inline') ?? true,
      autofillCards: prefs.getBool('autofill_cards') ?? true,
      autofillIdentity: prefs.getBool('autofill_identity') ?? true,
      autofillSave: prefs.getBool('autofill_save') ?? true,
      autofillFillTotp: prefs.getBool('autofill_fill_totp') ?? true,
      swipeRightAction: normalizeSwipeAction(
        prefs.getString('swipe_right_action'),
        'copyPassword',
      ),
      swipeLeftAction: normalizeSwipeAction(
        prefs.getString('swipe_left_action'),
        'favorite',
      ),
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
    await prefs.remove('liquid_glass');
    await prefs.remove('reduce_transparency');
    await prefs.setBool('unlock_sound', unlockSound);
    await prefs.setBool('show_item_counts', showItemCounts);
    await prefs.setBool('show_subtitles', showSubtitles);
    await prefs.setBool('lock_on_leave', lockOnLeave);
    await prefs.remove('pin_enabled');
    await prefs.setBool('hide_sensitive', hideSensitiveFields);
    await prefs.setInt('clipboard_clear_seconds', clipboardClearSeconds);
    await prefs.setBool('allow_screenshots', allowScreenshots);
    await prefs.setInt('audit_max_age_days', auditMaxAgeDays);
    await prefs.setBool('biometric_asked', biometricAsked);
    await prefs.setBool('auto_sync', autoSync);
    await prefs.setBool('cover_2fa_glance', coverTwoFactorGlance);
    await prefs.setBool('expiry_reminders', expiryReminders);
    await prefs.setInt('expiry_lead_days', expiryLeadDays);
    await prefs.setBool('travel_mode', travelMode);
    await prefs.setBool('website_icons', websiteIcons);
    await prefs.setBool('auto_copy_totp', autoCopyTotp);
    await prefs.setBool('close_to_tray', closeToTray);
    await prefs.setBool('browser_pairing', browserPairing);
    await prefs.setBool('autofill_inline', autofillInline);
    await prefs.setBool('autofill_cards', autofillCards);
    await prefs.setBool('autofill_identity', autofillIdentity);
    await prefs.setBool('autofill_save', autofillSave);
    await prefs.setBool('autofill_fill_totp', autofillFillTotp);
    await prefs.setString('swipe_right_action', swipeRightAction);
    await prefs.setString('swipe_left_action', swipeLeftAction);
    if (folderName == null || folderName!.isEmpty) {
      await prefs.remove('folder_name');
    } else {
      await prefs.setString('folder_name', folderName!);
    }
    if (folderUri == null || folderUri!.isEmpty) {
      await prefs.remove('folder_uri');
    } else {
      await prefs.setString('folder_uri', folderUri!);
    }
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

String? _storedString(SharedPreferences prefs, String key) {
  final value = prefs.get(key);
  return value is String ? value : null;
}

bool? _storedBool(SharedPreferences prefs, String key) {
  final value = prefs.get(key);
  return value is bool ? value : null;
}
