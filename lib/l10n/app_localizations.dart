import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Your vault stays on this device. Start a new one, or bring back an encrypted backup.'**
  String get welcomeBody;

  /// No description provided for @welcomeLocal.
  ///
  /// In en, this message translates to:
  /// **'Stays on this device'**
  String get welcomeLocal;

  /// No description provided for @welcomeEncrypt.
  ///
  /// In en, this message translates to:
  /// **'Strong encryption'**
  String get welcomeEncrypt;

  /// No description provided for @welcomePrivate.
  ///
  /// In en, this message translates to:
  /// **'No tracking'**
  String get welcomePrivate;

  /// No description provided for @welcomeNew.
  ///
  /// In en, this message translates to:
  /// **'I\'m new'**
  String get welcomeNew;

  /// No description provided for @welcomeExisting.
  ///
  /// In en, this message translates to:
  /// **'I already have a vault'**
  String get welcomeExisting;

  /// No description provided for @restoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore a vault'**
  String get restoreTitle;

  /// No description provided for @restoreFile.
  ///
  /// In en, this message translates to:
  /// **'Restore from encrypted backup file'**
  String get restoreFile;

  /// No description provided for @restoreFileHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a backup exported by this app, then enter that backup\'s master password.'**
  String get restoreFileHelp;

  /// No description provided for @restoreDrive.
  ///
  /// In en, this message translates to:
  /// **'Google Drive'**
  String get restoreDrive;

  /// No description provided for @restoreWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi from another device'**
  String get restoreWifi;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @restorePassword.
  ///
  /// In en, this message translates to:
  /// **'Master password of that backup'**
  String get restorePassword;

  /// No description provided for @restoreButton.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreButton;

  /// No description provided for @createVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a vault'**
  String get createVaultTitle;

  /// No description provided for @createVaultBody.
  ///
  /// In en, this message translates to:
  /// **'The vault stays on this device. The master password is never stored and never sent anywhere.'**
  String get createVaultBody;

  /// No description provided for @masterPassword.
  ///
  /// In en, this message translates to:
  /// **'Master password'**
  String get masterPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm master password'**
  String get confirmPassword;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least {min} characters.'**
  String passwordTooShort(int min);

  /// No description provided for @createVaultButton.
  ///
  /// In en, this message translates to:
  /// **'Create vault'**
  String get createVaultButton;

  /// No description provided for @strengthEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a password'**
  String get strengthEmpty;

  /// No description provided for @strengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get strengthWeak;

  /// No description provided for @strengthFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get strengthFair;

  /// No description provided for @strengthGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get strengthGood;

  /// No description provided for @strengthStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get strengthStrong;

  /// No description provided for @unlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockTitle;

  /// No description provided for @unlockBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the master password for this vault.'**
  String get unlockBody;

  /// No description provided for @unlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockButton;

  /// No description provided for @biometricUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock with biometrics'**
  String get biometricUnlock;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'That master password is not correct.'**
  String get wrongPassword;

  /// No description provided for @lockedOut.
  ///
  /// In en, this message translates to:
  /// **'Try again in {seconds} seconds.'**
  String lockedOut(int seconds);

  /// No description provided for @damagedVault.
  ///
  /// In en, this message translates to:
  /// **'This vault file is damaged.'**
  String get damagedVault;

  /// No description provided for @tamperedVault.
  ///
  /// In en, this message translates to:
  /// **'This vault file failed its integrity check.'**
  String get tamperedVault;

  /// No description provided for @unsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'This vault was written by a newer version.'**
  String get unsupportedVersion;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'That action could not be completed.'**
  String get genericError;

  /// No description provided for @logins.
  ///
  /// In en, this message translates to:
  /// **'Logins'**
  String get logins;

  /// No description provided for @generator.
  ///
  /// In en, this message translates to:
  /// **'Generator'**
  String get generator;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @searchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchLabel;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Title, username, password, URL, or notes'**
  String get searchHint;

  /// No description provided for @noLogins.
  ///
  /// In en, this message translates to:
  /// **'No logins yet'**
  String get noLogins;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching logins'**
  String get noMatches;

  /// No description provided for @addLogin.
  ///
  /// In en, this message translates to:
  /// **'Add login'**
  String get addLogin;

  /// No description provided for @editLogin.
  ///
  /// In en, this message translates to:
  /// **'Edit login'**
  String get editLogin;

  /// No description provided for @deleteLogin.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteLogin;

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this login?'**
  String get deleteTitle;

  /// No description provided for @deleteBody.
  ///
  /// In en, this message translates to:
  /// **'The login is hidden immediately. A tombstone is kept so a future sync can tell your other devices.'**
  String get deleteBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @fieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get fieldTitle;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @url.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get url;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @totpSecret.
  ///
  /// In en, this message translates to:
  /// **'TOTP secret'**
  String get totpSecret;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @showField.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showField;

  /// No description provided for @hideField.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hideField;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @copyUsername.
  ///
  /// In en, this message translates to:
  /// **'Copy username'**
  String get copyUsername;

  /// No description provided for @copyPassword.
  ///
  /// In en, this message translates to:
  /// **'Copy password'**
  String get copyPassword;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied, clears in 30s'**
  String get copied;

  /// No description provided for @totpCode.
  ///
  /// In en, this message translates to:
  /// **'Authentication code'**
  String get totpCode;

  /// No description provided for @totpRemaining.
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds remaining'**
  String totpRemaining(int seconds);

  /// No description provided for @passwordMode.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordMode;

  /// No description provided for @passphraseMode.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get passphraseMode;

  /// No description provided for @lengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get lengthLabel;

  /// No description provided for @wordCount.
  ///
  /// In en, this message translates to:
  /// **'Words'**
  String get wordCount;

  /// No description provided for @lowercase.
  ///
  /// In en, this message translates to:
  /// **'Lowercase'**
  String get lowercase;

  /// No description provided for @uppercase.
  ///
  /// In en, this message translates to:
  /// **'Uppercase'**
  String get uppercase;

  /// No description provided for @digits.
  ///
  /// In en, this message translates to:
  /// **'Digits'**
  String get digits;

  /// No description provided for @symbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get symbols;

  /// No description provided for @excludeAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Exclude ambiguous characters'**
  String get excludeAmbiguous;

  /// No description provided for @separator.
  ///
  /// In en, this message translates to:
  /// **'Separator'**
  String get separator;

  /// No description provided for @generate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get generate;

  /// No description provided for @generatePassword.
  ///
  /// In en, this message translates to:
  /// **'Generate password'**
  String get generatePassword;

  /// No description provided for @generatorOptions.
  ///
  /// In en, this message translates to:
  /// **'Generator options'**
  String get generatorOptions;

  /// No description provided for @hideGeneratorOptions.
  ///
  /// In en, this message translates to:
  /// **'Hide generator options'**
  String get hideGeneratorOptions;

  /// No description provided for @regenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get regenerate;

  /// No description provided for @generatorNeedsSet.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one character set.'**
  String get generatorNeedsSet;

  /// No description provided for @generatedValue.
  ///
  /// In en, this message translates to:
  /// **'Generated value'**
  String get generatedValue;

  /// No description provided for @useInNewLogin.
  ///
  /// In en, this message translates to:
  /// **'Use in a new login'**
  String get useInNewLogin;

  /// No description provided for @autoLock.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock'**
  String get autoLock;

  /// No description provided for @autoLockHelp.
  ///
  /// In en, this message translates to:
  /// **'Lock after this much idle time. Leaving the app always locks it.'**
  String get autoLockHelp;

  /// No description provided for @seconds30.
  ///
  /// In en, this message translates to:
  /// **'30 seconds'**
  String get seconds30;

  /// No description provided for @minute1.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get minute1;

  /// No description provided for @minutes5.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get minutes5;

  /// No description provided for @minutes15.
  ///
  /// In en, this message translates to:
  /// **'15 minutes'**
  String get minutes15;

  /// No description provided for @minutes30.
  ///
  /// In en, this message translates to:
  /// **'30 minutes'**
  String get minutes30;

  /// No description provided for @hour1.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get hour1;

  /// No description provided for @biometric.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get biometric;

  /// No description provided for @biometricHelp.
  ///
  /// In en, this message translates to:
  /// **'Off by default. The master password always works.'**
  String get biometricHelp;

  /// No description provided for @biometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Biometrics are not available on this device.'**
  String get biometricUnavailable;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get languageKorean;

  /// No description provided for @changeMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Change master password'**
  String get changeMasterPassword;

  /// No description provided for @newMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'New master password'**
  String get newMasterPassword;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export encrypted backup'**
  String get exportBackup;

  /// No description provided for @importBackup.
  ///
  /// In en, this message translates to:
  /// **'Import encrypted backup'**
  String get importBackup;

  /// No description provided for @importConfirm.
  ///
  /// In en, this message translates to:
  /// **'Replace the vault on this device with the selected file? This cannot be undone.'**
  String get importConfirm;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @lockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get lockNow;

  /// No description provided for @sectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get sectionSecurity;

  /// No description provided for @sectionVault.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get sectionVault;

  /// No description provided for @sectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get sectionGeneral;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a title.'**
  String get titleRequired;

  /// No description provided for @totpInvalid.
  ///
  /// In en, this message translates to:
  /// **'That TOTP secret is not valid.'**
  String get totpInvalid;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @biometricReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you to unlock {appName}.'**
  String biometricReason(String appName);

  /// No description provided for @loginDetails.
  ///
  /// In en, this message translates to:
  /// **'Login details'**
  String get loginDetails;

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get working;

  /// No description provided for @hasTotp.
  ///
  /// In en, this message translates to:
  /// **'Has a one-time code'**
  String get hasTotp;

  /// No description provided for @allItems.
  ///
  /// In en, this message translates to:
  /// **'All Items'**
  String get allItems;

  /// No description provided for @browse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get browse;

  /// No description provided for @audit.
  ///
  /// In en, this message translates to:
  /// **'Audit'**
  String get audit;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @categoryLogin.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get categoryLogin;

  /// No description provided for @categoryCard.
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get categoryCard;

  /// No description provided for @categoryIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity'**
  String get categoryIdentity;

  /// No description provided for @categoryNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get categoryNote;

  /// No description provided for @categoryPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get categoryPassword;

  /// No description provided for @categoryMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get categoryMore;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently changed'**
  String get sortRecent;

  /// No description provided for @favoritesFirst.
  ///
  /// In en, this message translates to:
  /// **'Show favorites first'**
  String get favoritesFirst;

  /// No description provided for @favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favorite;

  /// No description provided for @sectionPasswords.
  ///
  /// In en, this message translates to:
  /// **'Passwords'**
  String get sectionPasswords;

  /// No description provided for @sectionWebsites.
  ///
  /// In en, this message translates to:
  /// **'Websites'**
  String get sectionWebsites;

  /// No description provided for @auditWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get auditWeak;

  /// No description provided for @auditIdentical.
  ///
  /// In en, this message translates to:
  /// **'Identical'**
  String get auditIdentical;

  /// No description provided for @auditOld.
  ///
  /// In en, this message translates to:
  /// **'Expired/Old'**
  String get auditOld;

  /// No description provided for @auditCompromised.
  ///
  /// In en, this message translates to:
  /// **'Compromised'**
  String get auditCompromised;

  /// No description provided for @auditBreached.
  ///
  /// In en, this message translates to:
  /// **'Breached'**
  String get auditBreached;

  /// No description provided for @auditTotp.
  ///
  /// In en, this message translates to:
  /// **'2FA Supported'**
  String get auditTotp;

  /// No description provided for @auditExcluded.
  ///
  /// In en, this message translates to:
  /// **'Excluded Passwords'**
  String get auditExcluded;

  /// No description provided for @checkOnlineSoon.
  ///
  /// In en, this message translates to:
  /// **'Check online (coming soon)'**
  String get checkOnlineSoon;

  /// No description provided for @passwordGenerator.
  ///
  /// In en, this message translates to:
  /// **'Password Generator'**
  String get passwordGenerator;

  /// No description provided for @settingsVaults.
  ///
  /// In en, this message translates to:
  /// **'Vaults'**
  String get settingsVaults;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsAutofill.
  ///
  /// In en, this message translates to:
  /// **'Autofill'**
  String get settingsAutofill;

  /// No description provided for @settingsAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsAdvanced;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsHelp;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @autofillLater.
  ///
  /// In en, this message translates to:
  /// **'Autofill arrives in a later version. This build does not use the network.'**
  String get autofillLater;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'The vault stays on this device. The master password is never stored.'**
  String get aboutBody;

  /// No description provided for @helpBody.
  ///
  /// In en, this message translates to:
  /// **'Items are encrypted on this device. Weak, reused, and old passwords are checked offline. Compromised-password and breach checks need a network service and are not in this version.'**
  String get helpBody;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeGlass.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass'**
  String get themeGlass;

  /// No description provided for @themeGlassHelp.
  ///
  /// In en, this message translates to:
  /// **'Frosted surfaces. Uses the Light, Dark, or System choice above.'**
  String get themeGlassHelp;

  /// No description provided for @reduceTransparency.
  ///
  /// In en, this message translates to:
  /// **'Reduce transparency'**
  String get reduceTransparency;

  /// No description provided for @reduceTransparencyHelp.
  ///
  /// In en, this message translates to:
  /// **'Blur the glass much more (70%) so the background still shows through. List rows skip the blur. High contrast does this too.'**
  String get reduceTransparencyHelp;

  /// No description provided for @licencesHeading.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get licencesHeading;

  /// No description provided for @licencesBody.
  ///
  /// In en, this message translates to:
  /// **'Pretendard Regular and Bold are used under the SIL Open Font License 1.1. The EFF large wordlist is CC BY 3.0.'**
  String get licencesBody;

  /// No description provided for @auditAge.
  ///
  /// In en, this message translates to:
  /// **'Password age'**
  String get auditAge;

  /// No description provided for @auditAgeHelp.
  ///
  /// In en, this message translates to:
  /// **'Passwords older than this are listed as old.'**
  String get auditAgeHelp;

  /// No description provided for @auditAgeDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String auditAgeDays(int days);

  /// No description provided for @chooseCategory.
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get chooseCategory;

  /// No description provided for @noItems.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get noItems;

  /// No description provided for @retryBiometric.
  ///
  /// In en, this message translates to:
  /// **'Retry biometric unlock'**
  String get retryBiometric;

  /// No description provided for @biometricLockout.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock is off after too many attempts. Enter the master password. You can turn it on again in Settings.'**
  String get biometricLockout;

  /// No description provided for @biometricInvalidated.
  ///
  /// In en, this message translates to:
  /// **'Biometrics changed, so unlock is off. Enter the master password. You can turn it on again in Settings.'**
  String get biometricInvalidated;

  /// No description provided for @cardHolder.
  ///
  /// In en, this message translates to:
  /// **'Name on card'**
  String get cardHolder;

  /// No description provided for @cardNumber.
  ///
  /// In en, this message translates to:
  /// **'Card number'**
  String get cardNumber;

  /// No description provided for @cardExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get cardExpiry;

  /// No description provided for @cardCvv.
  ///
  /// In en, this message translates to:
  /// **'Security code'**
  String get cardCvv;

  /// No description provided for @noteBody.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteBody;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @idNumber.
  ///
  /// In en, this message translates to:
  /// **'ID number'**
  String get idNumber;

  /// No description provided for @tagsField.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsField;

  /// No description provided for @tagsHint.
  ///
  /// In en, this message translates to:
  /// **'Separate tags with commas'**
  String get tagsHint;

  /// No description provided for @excludeFromAudit.
  ///
  /// In en, this message translates to:
  /// **'Exclude from audit'**
  String get excludeFromAudit;

  /// No description provided for @selectItem.
  ///
  /// In en, this message translates to:
  /// **'Select an item'**
  String get selectItem;

  /// No description provided for @chooseSetting.
  ///
  /// In en, this message translates to:
  /// **'Choose a setting'**
  String get chooseSetting;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @editItem.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editItem;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get thisDevice;

  /// No description provided for @moreTypesLater.
  ///
  /// In en, this message translates to:
  /// **'Other item types can be added later.'**
  String get moreTypesLater;

  /// No description provided for @phase2Placeholder.
  ///
  /// In en, this message translates to:
  /// **'Not in this version.'**
  String get phase2Placeholder;

  /// No description provided for @unlockSound.
  ///
  /// In en, this message translates to:
  /// **'Unlock sound'**
  String get unlockSound;

  /// No description provided for @showItemCounts.
  ///
  /// In en, this message translates to:
  /// **'Show item counts on Browse'**
  String get showItemCounts;

  /// No description provided for @showSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Show subtitles'**
  String get showSubtitles;

  /// No description provided for @changeMasterPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Replace the password that opens this vault.'**
  String get changeMasterPasswordHelp;

  /// No description provided for @lockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get lockAfter;

  /// No description provided for @lockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get lockImmediately;

  /// No description provided for @lockOnLeave.
  ///
  /// In en, this message translates to:
  /// **'Lock when leaving the app'**
  String get lockOnLeave;

  /// No description provided for @autoLockNote.
  ///
  /// In en, this message translates to:
  /// **'Biometrics can open the vault after it locks itself. After a restart, the master password is required.'**
  String get autoLockNote;

  /// No description provided for @displayHeading.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get displayHeading;

  /// No description provided for @hideSensitive.
  ///
  /// In en, this message translates to:
  /// **'Hide sensitive fields'**
  String get hideSensitive;

  /// No description provided for @clipboardHeading.
  ///
  /// In en, this message translates to:
  /// **'Clipboard'**
  String get clipboardHeading;

  /// No description provided for @clearClipboard.
  ///
  /// In en, this message translates to:
  /// **'Clear clipboard after'**
  String get clearClipboard;

  /// No description provided for @seconds15.
  ///
  /// In en, this message translates to:
  /// **'15 seconds'**
  String get seconds15;

  /// No description provided for @clipboardNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get clipboardNever;

  /// No description provided for @autofillIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose Keyvault in Android\'s autofill settings. Filling stays on this device. A password is used only after you unlock.'**
  String get autofillIntro;

  /// No description provided for @autofillService.
  ///
  /// In en, this message translates to:
  /// **'Android autofill service'**
  String get autofillService;

  /// No description provided for @autofillServiceHelp.
  ///
  /// In en, this message translates to:
  /// **'Let Android offer saved logins in other apps.'**
  String get autofillServiceHelp;

  /// No description provided for @passkeys.
  ///
  /// In en, this message translates to:
  /// **'Passkeys'**
  String get passkeys;

  /// No description provided for @passkeysHelp.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a passkey stored in this vault.'**
  String get passkeysHelp;

  /// No description provided for @autoCopyTotp.
  ///
  /// In en, this message translates to:
  /// **'Auto-copy one-time codes'**
  String get autoCopyTotp;

  /// No description provided for @autoCopyTotpHelp.
  ///
  /// In en, this message translates to:
  /// **'Copy the current code when you open an item.'**
  String get autoCopyTotpHelp;

  /// No description provided for @autofillAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Autofill using accessibility'**
  String get autofillAccessibility;

  /// No description provided for @autofillAccessibilityHelp.
  ///
  /// In en, this message translates to:
  /// **'Fill logins by reading the screen, without the system autofill service.'**
  String get autofillAccessibilityHelp;

  /// No description provided for @autofillExactMatch.
  ///
  /// In en, this message translates to:
  /// **'Match exact website address'**
  String get autofillExactMatch;

  /// No description provided for @autofillExactMatchHelp.
  ///
  /// In en, this message translates to:
  /// **'Offer a login only when the address matches exactly.'**
  String get autofillExactMatchHelp;

  /// No description provided for @fillTotpAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Fill one-time codes automatically'**
  String get fillTotpAutomatically;

  /// No description provided for @fillTotpAutomaticallyHelp.
  ///
  /// In en, this message translates to:
  /// **'Put the current code into the field when a site asks for it.'**
  String get fillTotpAutomaticallyHelp;

  /// No description provided for @settingsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync & Backup'**
  String get settingsSync;

  /// No description provided for @driveSync.
  ///
  /// In en, this message translates to:
  /// **'Google Drive sync'**
  String get driveSync;

  /// No description provided for @driveSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep an encrypted copy of the vault in Google Drive.'**
  String get driveSyncHelp;

  /// No description provided for @wifiSync.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi sync between your devices'**
  String get wifiSync;

  /// No description provided for @wifiSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Send the vault to another device on the same Wi-Fi network.'**
  String get wifiSyncHelp;

  /// No description provided for @driveRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from Google Drive'**
  String get driveRestore;

  /// No description provided for @driveRestoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Bring back a vault that was saved in Google Drive.'**
  String get driveRestoreHelp;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @backupHelp.
  ///
  /// In en, this message translates to:
  /// **'Create an encrypted backup file.'**
  String get backupHelp;

  /// No description provided for @sharingKeys.
  ///
  /// In en, this message translates to:
  /// **'Sharing keys'**
  String get sharingKeys;

  /// No description provided for @sharingKeysHelp.
  ///
  /// In en, this message translates to:
  /// **'Encrypt items with a key you share, to send them safely through any app.'**
  String get sharingKeysHelp;

  /// No description provided for @checkCompromised.
  ///
  /// In en, this message translates to:
  /// **'Check compromised passwords'**
  String get checkCompromised;

  /// No description provided for @checkCompromisedHelp.
  ///
  /// In en, this message translates to:
  /// **'See if a password has appeared in a known breach.'**
  String get checkCompromisedHelp;

  /// No description provided for @desktopApp.
  ///
  /// In en, this message translates to:
  /// **'Desktop app'**
  String get desktopApp;

  /// No description provided for @desktopAppHelp.
  ///
  /// In en, this message translates to:
  /// **'Open this vault on a computer.'**
  String get desktopAppHelp;

  /// No description provided for @browserExtension.
  ///
  /// In en, this message translates to:
  /// **'Browser extension'**
  String get browserExtension;

  /// No description provided for @browserExtensionHelp.
  ///
  /// In en, this message translates to:
  /// **'Fill logins from a browser.'**
  String get browserExtensionHelp;

  /// No description provided for @allowScreenshots.
  ///
  /// In en, this message translates to:
  /// **'Allow screenshots'**
  String get allowScreenshots;

  /// No description provided for @eraseEverything.
  ///
  /// In en, this message translates to:
  /// **'Erase everything'**
  String get eraseEverything;

  /// No description provided for @eraseConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Erase everything?'**
  String get eraseConfirmTitle;

  /// No description provided for @eraseConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This deletes the vault on this device. Enter the master password to confirm.'**
  String get eraseConfirmBody;

  /// No description provided for @erasePassword.
  ///
  /// In en, this message translates to:
  /// **'Master password'**
  String get erasePassword;

  /// No description provided for @eraseAction.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get eraseAction;

  /// No description provided for @releaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get releaseNotes;

  /// No description provided for @releaseNotesBody.
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass, a heavier frost when transparency is reduced, and this settings layout.'**
  String get releaseNotesBody;

  /// No description provided for @openSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open source licences'**
  String get openSourceLicences;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @privacyPolicyBody.
  ///
  /// In en, this message translates to:
  /// **'The vault and these settings stay on this device. The only network call is an optional check you start yourself: Have I Been Pwned receives the first five characters of a password hash, over HTTPS, and Keyvault compares the rest on this device. Nothing else is sent.'**
  String get privacyPolicyBody;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUse;

  /// No description provided for @termsBody.
  ///
  /// In en, this message translates to:
  /// **'This is a local password manager. You keep the master password. There is no account and no recovery service.'**
  String get termsBody;

  /// No description provided for @sharingMineTitle.
  ///
  /// In en, this message translates to:
  /// **'My sharing key'**
  String get sharingMineTitle;

  /// No description provided for @sharingFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint'**
  String get sharingFingerprint;

  /// No description provided for @sharingWords.
  ///
  /// In en, this message translates to:
  /// **'Six words to read aloud'**
  String get sharingWords;

  /// No description provided for @sharingExport.
  ///
  /// In en, this message translates to:
  /// **'Export as file'**
  String get sharingExport;

  /// No description provided for @sharingAddContact.
  ///
  /// In en, this message translates to:
  /// **'Add a contact'**
  String get sharingAddContact;

  /// No description provided for @sharingScan.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get sharingScan;

  /// No description provided for @sharingImportFile.
  ///
  /// In en, this message translates to:
  /// **'Open file'**
  String get sharingImportFile;

  /// No description provided for @sharingName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sharingName;

  /// No description provided for @sharingMarkVerified.
  ///
  /// In en, this message translates to:
  /// **'Mark as verified'**
  String get sharingMarkVerified;

  /// No description provided for @sharingVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get sharingVerified;

  /// No description provided for @sharingNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get sharingNotVerified;

  /// No description provided for @sharingUnverifiedWarning.
  ///
  /// In en, this message translates to:
  /// **'This contact is not verified. Compare the fingerprint in person before you share.'**
  String get sharingUnverifiedWarning;

  /// No description provided for @sharingCopyWarning.
  ///
  /// In en, this message translates to:
  /// **'They keep a copy. You cannot take it back, and later changes are not sent.'**
  String get sharingCopyWarning;

  /// No description provided for @sharingOmitTotp.
  ///
  /// In en, this message translates to:
  /// **'Leave out the one-time code'**
  String get sharingOmitTotp;

  /// No description provided for @sharingOmitTotpHelp.
  ///
  /// In en, this message translates to:
  /// **'The code changes often, so it stays out of the share.'**
  String get sharingOmitTotpHelp;

  /// No description provided for @sharingShareItem.
  ///
  /// In en, this message translates to:
  /// **'Share an item'**
  String get sharingShareItem;

  /// No description provided for @sharingImportItem.
  ///
  /// In en, this message translates to:
  /// **'Import a shared item'**
  String get sharingImportItem;

  /// No description provided for @sharingTooBig.
  ///
  /// In en, this message translates to:
  /// **'This item is too big for a QR code. Save it as a file.'**
  String get sharingTooBig;

  /// No description provided for @sharingSaveFile.
  ///
  /// In en, this message translates to:
  /// **'Save as file'**
  String get sharingSaveFile;

  /// No description provided for @sharingSender.
  ///
  /// In en, this message translates to:
  /// **'Sender'**
  String get sharingSender;

  /// No description provided for @sharingUnknownSender.
  ///
  /// In en, this message translates to:
  /// **'Unknown sender'**
  String get sharingUnknownSender;

  /// No description provided for @sharingAddToVault.
  ///
  /// In en, this message translates to:
  /// **'Add to vault'**
  String get sharingAddToVault;

  /// No description provided for @sharingAlreadyImported.
  ///
  /// In en, this message translates to:
  /// **'This share is already in the vault.'**
  String get sharingAlreadyImported;

  /// No description provided for @sharingCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare this fingerprint in person before you mark it verified.'**
  String get sharingCompare;

  /// No description provided for @sharingContacts.
  ///
  /// In en, this message translates to:
  /// **'Contacts'**
  String get sharingContacts;

  /// No description provided for @sharingChooseItem.
  ///
  /// In en, this message translates to:
  /// **'Choose an item'**
  String get sharingChooseItem;

  /// No description provided for @sharingChooseContact.
  ///
  /// In en, this message translates to:
  /// **'Choose a contact'**
  String get sharingChooseContact;

  /// No description provided for @sharingCreateShare.
  ///
  /// In en, this message translates to:
  /// **'Create share'**
  String get sharingCreateShare;

  /// No description provided for @sharingEmptyKey.
  ///
  /// In en, this message translates to:
  /// **'Scan a QR code or open a key file.'**
  String get sharingEmptyKey;

  /// No description provided for @sharingEmptyShare.
  ///
  /// In en, this message translates to:
  /// **'Scan a QR code or open a share file.'**
  String get sharingEmptyShare;

  /// No description provided for @sharingCouldNotRead.
  ///
  /// In en, this message translates to:
  /// **'That file could not be read.'**
  String get sharingCouldNotRead;

  /// No description provided for @sharingNoContacts.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet.'**
  String get sharingNoContacts;

  /// No description provided for @sharingNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items to share.'**
  String get sharingNoItems;

  /// No description provided for @sharingConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you before this key or item leaves the vault.'**
  String get sharingConfirmBody;

  /// No description provided for @sharingExpired.
  ///
  /// In en, this message translates to:
  /// **'This share has expired. Ask the sender for a new one.'**
  String get sharingExpired;

  /// No description provided for @sharingNotYetValid.
  ///
  /// In en, this message translates to:
  /// **'This share is dated too far in the future. Check the clock, or ask the sender for a new one.'**
  String get sharingNotYetValid;

  /// No description provided for @sharingUnverifiedImport.
  ///
  /// In en, this message translates to:
  /// **'This sender is not verified. Read these six words together before you import.'**
  String get sharingUnverifiedImport;

  /// No description provided for @passwordRepeated.
  ///
  /// In en, this message translates to:
  /// **'This password repeats the same characters. Use a longer mix.'**
  String get passwordRepeated;

  /// No description provided for @passwordWeakScore.
  ///
  /// In en, this message translates to:
  /// **'This password is too easy to guess. A longer phrase is harder to crack.'**
  String get passwordWeakScore;

  /// No description provided for @breachedPassword.
  ///
  /// In en, this message translates to:
  /// **'This password has appeared in known breaches. Choose a different one.'**
  String get breachedPassword;

  /// No description provided for @breachUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The breach check could not be reached. Try again, or continue without it.'**
  String get breachUnavailable;

  /// No description provided for @breachOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Check for known breaches?'**
  String get breachOfferTitle;

  /// No description provided for @breachOfferBody.
  ///
  /// In en, this message translates to:
  /// **'Keyvault can ask Have I Been Pwned whether this password has appeared in a breach. Only the first five characters of a hash are sent, over HTTPS. Nothing is sent unless you choose Check.'**
  String get breachOfferBody;

  /// No description provided for @breachCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get breachCheck;

  /// No description provided for @breachNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get breachNotNow;

  /// No description provided for @breachResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Known breaches'**
  String get breachResultsTitle;

  /// No description provided for @breachResultsNone.
  ///
  /// In en, this message translates to:
  /// **'None of the saved passwords appeared in known breaches.'**
  String get breachResultsNone;

  /// No description provided for @breachResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} saved passwords appeared in known breaches.'**
  String breachResultsCount(int count);

  /// No description provided for @keystoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Key storage'**
  String get keystoreTitle;

  /// No description provided for @keystoreStrongbox.
  ///
  /// In en, this message translates to:
  /// **'StrongBox'**
  String get keystoreStrongbox;

  /// No description provided for @keystoreTee.
  ///
  /// In en, this message translates to:
  /// **'Hardware (TEE)'**
  String get keystoreTee;

  /// No description provided for @keystoreUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not reported by this device'**
  String get keystoreUnknown;

  /// No description provided for @keystoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Where this device keeps keys. Read only.'**
  String get keystoreHelp;

  /// No description provided for @tamperTitle.
  ///
  /// In en, this message translates to:
  /// **'This copy of Keyvault may have been changed'**
  String get tamperTitle;

  /// No description provided for @tamperCert.
  ///
  /// In en, this message translates to:
  /// **'The app signature does not match the release build.'**
  String get tamperCert;

  /// No description provided for @tamperRoot.
  ///
  /// In en, this message translates to:
  /// **'This device shows signs of root access.'**
  String get tamperRoot;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @tamperDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get tamperDismiss;

  /// No description provided for @autofillSetService.
  ///
  /// In en, this message translates to:
  /// **'Set as autofill service'**
  String get autofillSetService;

  /// No description provided for @autofillSetServiceHelp.
  ///
  /// In en, this message translates to:
  /// **'Opens Android\'s list so you can choose Keyvault.'**
  String get autofillSetServiceHelp;

  /// No description provided for @autofillStatusOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get autofillStatusOff;

  /// No description provided for @autofillStatusOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get autofillStatusOn;

  /// No description provided for @autofillOnboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Use Keyvault to fill logins'**
  String get autofillOnboardingTitle;

  /// No description provided for @autofillOnboardingBody.
  ///
  /// In en, this message translates to:
  /// **'Choose Keyvault in Android\'s autofill settings. Filling stays on this device. A password is used only after you unlock.'**
  String get autofillOnboardingBody;

  /// No description provided for @autofillOnboardingStep.
  ///
  /// In en, this message translates to:
  /// **'Settings, then Passwords and accounts, then Autofill service.'**
  String get autofillOnboardingStep;

  /// No description provided for @autofillUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock to fill'**
  String get autofillUnlockTitle;

  /// No description provided for @autofillUnlockBody.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you. Nothing from the vault is offered until this succeeds.'**
  String get autofillUnlockBody;

  /// No description provided for @autofillUseFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get autofillUseFingerprint;

  /// No description provided for @autofillUsePassword.
  ///
  /// In en, this message translates to:
  /// **'Use master password'**
  String get autofillUsePassword;

  /// No description provided for @autofillPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a login'**
  String get autofillPickTitle;

  /// No description provided for @autofillSaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save to Keyvault?'**
  String get autofillSaveTitle;

  /// No description provided for @autofillSaveBody.
  ///
  /// In en, this message translates to:
  /// **'Keep this sign-in on this device. Nothing is sent.'**
  String get autofillSaveBody;

  /// No description provided for @autofillSaveFor.
  ///
  /// In en, this message translates to:
  /// **'For {app}'**
  String autofillSaveFor(String app);

  /// No description provided for @autofillSignerTitle.
  ///
  /// In en, this message translates to:
  /// **'This app\'s signature changed'**
  String get autofillSignerTitle;

  /// No description provided for @autofillSignerBody.
  ///
  /// In en, this message translates to:
  /// **'The app asking to be filled is not the one you linked. Keyvault will not offer that login.'**
  String get autofillSignerBody;

  /// No description provided for @autofillDontFill.
  ///
  /// In en, this message translates to:
  /// **'Don\'t fill'**
  String get autofillDontFill;

  /// No description provided for @autofillSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Example Bank'**
  String get autofillSuggestion;

  /// No description provided for @autofillUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update password?'**
  String get autofillUpdateTitle;

  /// No description provided for @autofillUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'A login for this username is already saved. The password on this device is replaced. Nothing is sent.'**
  String get autofillUpdateBody;

  /// No description provided for @autofillUpdateAction.
  ///
  /// In en, this message translates to:
  /// **'Update password'**
  String get autofillUpdateAction;

  /// No description provided for @autofillTrustSignature.
  ///
  /// In en, this message translates to:
  /// **'Trust new signature'**
  String get autofillTrustSignature;

  /// No description provided for @autofillTrustBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the master password to store the new signature. A fingerprint is not enough for this.'**
  String get autofillTrustBody;

  /// No description provided for @autofillTrustAction.
  ///
  /// In en, this message translates to:
  /// **'Trust and continue'**
  String get autofillTrustAction;

  /// No description provided for @autofillNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No saved login matches this screen.'**
  String get autofillNoMatch;

  /// No description provided for @autofillHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get autofillHistory;

  /// No description provided for @autoSync.
  ///
  /// In en, this message translates to:
  /// **'Auto sync'**
  String get autoSync;

  /// No description provided for @autoSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Sync after you unlock, when you come back, after a change, and when the app locks.'**
  String get autoSyncHelp;

  /// No description provided for @icloudSync.
  ///
  /// In en, this message translates to:
  /// **'iCloud'**
  String get icloudSync;

  /// No description provided for @icloudSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep an encrypted copy in iCloud.'**
  String get icloudSyncHelp;

  /// No description provided for @folderSync.
  ///
  /// In en, this message translates to:
  /// **'Folder sync'**
  String get folderSync;

  /// No description provided for @folderSyncHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep an encrypted copy in a folder you choose.'**
  String get folderSyncHelp;

  /// No description provided for @folderChooseTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get folderChooseTitle;

  /// No description provided for @folderChooseBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a folder on this phone, a card, or a drive. Keyvault stores only the encrypted vault there. Another app can sync that folder.'**
  String get folderChooseBody;

  /// No description provided for @folderChooseButton.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get folderChooseButton;

  /// No description provided for @folderSampleName.
  ///
  /// In en, this message translates to:
  /// **'Documents / Keyvault'**
  String get folderSampleName;

  /// No description provided for @lastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last synced'**
  String get lastSynced;

  /// No description provided for @lastSyncedSample.
  ///
  /// In en, this message translates to:
  /// **'Today, 2:14'**
  String get lastSyncedSample;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @backupsKept.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backups kept'**
  String get backupsKept;

  /// No description provided for @followsAutoSync.
  ///
  /// In en, this message translates to:
  /// **'Follows Auto sync'**
  String get followsAutoSync;

  /// No description provided for @stopSyncing.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing'**
  String get stopSyncing;

  /// No description provided for @syncResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync finished'**
  String get syncResultTitle;

  /// No description provided for @syncAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get syncAdded;

  /// No description provided for @syncUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get syncUpdated;

  /// No description provided for @syncConflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get syncConflicts;

  /// No description provided for @syncDifferentVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'This copy is a different vault'**
  String get syncDifferentVaultTitle;

  /// No description provided for @syncDifferentVaultBody.
  ///
  /// In en, this message translates to:
  /// **'The folder file does not belong to this vault. Nothing was replaced. Your items on this phone are unchanged.'**
  String get syncDifferentVaultBody;

  /// No description provided for @folderUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Folder unavailable'**
  String get folderUnavailableTitle;

  /// No description provided for @folderUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Keyvault can no longer read that folder. The vault on this phone is unchanged. Choose the folder again to resume.'**
  String get folderUnavailableBody;

  /// No description provided for @chooseAgain.
  ///
  /// In en, this message translates to:
  /// **'Choose again'**
  String get chooseAgain;

  /// No description provided for @restoreFolder.
  ///
  /// In en, this message translates to:
  /// **'Restore from folder'**
  String get restoreFolder;

  /// No description provided for @restoreFolderHelp.
  ///
  /// In en, this message translates to:
  /// **'Open the encrypted vault file from the folder, then enter its master password.'**
  String get restoreFolderHelp;

  /// No description provided for @syncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get syncStatusSynced;

  /// No description provided for @categorySecureNote.
  ///
  /// In en, this message translates to:
  /// **'Secure note'**
  String get categorySecureNote;

  /// No description provided for @websiteOrApp.
  ///
  /// In en, this message translates to:
  /// **'Website or app'**
  String get websiteOrApp;

  /// No description provided for @moreFields.
  ///
  /// In en, this message translates to:
  /// **'More fields'**
  String get moreFields;

  /// No description provided for @fewerFields.
  ///
  /// In en, this message translates to:
  /// **'Fewer fields'**
  String get fewerFields;

  /// No description provided for @discardItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this item?'**
  String get discardItemTitle;

  /// No description provided for @discardItemBody.
  ///
  /// In en, this message translates to:
  /// **'What you typed will not be saved.'**
  String get discardItemBody;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @sheetHandle.
  ///
  /// In en, this message translates to:
  /// **'Sheet handle'**
  String get sheetHandle;

  /// No description provided for @importPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Import preview'**
  String get importPreviewTitle;

  /// No description provided for @importAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get importAdded;

  /// No description provided for @importUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get importUpdated;

  /// No description provided for @importSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get importSkipped;

  /// No description provided for @importDeleteExport.
  ///
  /// In en, this message translates to:
  /// **'Delete the export file'**
  String get importDeleteExport;

  /// No description provided for @importDeleteExportBody.
  ///
  /// In en, this message translates to:
  /// **'This file is plaintext. Delete it when the import finishes.'**
  String get importDeleteExportBody;

  /// No description provided for @historyPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous passwords'**
  String get historyPrevious;

  /// No description provided for @attachmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachmentsTitle;

  /// No description provided for @expiryReminder.
  ///
  /// In en, this message translates to:
  /// **'Expires 12 Jan 2027'**
  String get expiryReminder;

  /// No description provided for @expiryGeneric.
  ///
  /// In en, this message translates to:
  /// **'An item expires soon'**
  String get expiryGeneric;

  /// No description provided for @travelMode.
  ///
  /// In en, this message translates to:
  /// **'Travel mode'**
  String get travelMode;

  /// No description provided for @travelSafe.
  ///
  /// In en, this message translates to:
  /// **'Safe for travel'**
  String get travelSafe;

  /// No description provided for @emergencyKit.
  ///
  /// In en, this message translates to:
  /// **'Emergency kit'**
  String get emergencyKit;

  /// No description provided for @emergencyWritePassword.
  ///
  /// In en, this message translates to:
  /// **'Write the master password here by hand'**
  String get emergencyWritePassword;

  /// No description provided for @attachCaps.
  ///
  /// In en, this message translates to:
  /// **'10 MB per file · 100 MB total'**
  String get attachCaps;

  /// No description provided for @travelHonest.
  ///
  /// In en, this message translates to:
  /// **'Items that are not marked safe are removed from this phone. A copy on this phone, even encrypted, does not stop someone who forces the vault open.'**
  String get travelHonest;

  /// No description provided for @emergencyFolder.
  ///
  /// In en, this message translates to:
  /// **'Backup folder: Documents / Keyvault'**
  String get emergencyFolder;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
