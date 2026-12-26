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
  /// **'Restore'**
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
  /// **'Import'**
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
  /// **'After you copy a password, copy the current one-time code 5 seconds later.'**
  String get autoCopyTotpHelp;

  /// No description provided for @autoCopyTotpHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When this is on and you copy a login password, Keyvault copies the password first so you can paste it. Five seconds later it copies the current one-time code. Opening an item never copies anything. If Android autofill fills a login that has a one-time code, the current code is copied immediately.'**
  String get autoCopyTotpHelpBody;

  /// No description provided for @passwordCopiedTotpSoon.
  ///
  /// In en, this message translates to:
  /// **'Password copied — one-time code will copy in 5s'**
  String get passwordCopiedTotpSoon;

  /// No description provided for @copyNow.
  ///
  /// In en, this message translates to:
  /// **'Copy now'**
  String get copyNow;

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
  /// **'Cloud Sync'**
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
  /// **'The vault and these settings stay on this device. Keyvault makes network requests only when you start them. An optional Have I Been Pwned breach check sends the first five characters of a password SHA-1 hash over HTTPS (k-anonymity); Keyvault compares the rest on this device. If you enable optional cloud sync, Keyvault syncs end-to-end encrypted vault data with Google Drive, Dropbox, WebDAV, or S3-compatible storage. Plaintext passwords and analytics are never sent.'**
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
  /// **'Pick a folder on this phone, a card, or a drive. Keyvault creates a Keyvault folder inside it and stores only the encrypted vault and backups there. Another app can sync that folder.'**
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

  /// No description provided for @folderSubfolderHelp.
  ///
  /// In en, this message translates to:
  /// **'Files stay in the Keyvault folder inside the folder you choose.'**
  String get folderSubfolderHelp;

  /// No description provided for @folderVaultSample.
  ///
  /// In en, this message translates to:
  /// **'vault.keyvault · 18 KB'**
  String get folderVaultSample;

  /// No description provided for @restoreVaultMissing.
  ///
  /// In en, this message translates to:
  /// **'No encrypted vault was found in that folder or in its Keyvault folder.'**
  String get restoreVaultMissing;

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
  /// **'Sync conflicts'**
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
  /// **'Choose the folder you synced, or the Keyvault folder inside it. Keyvault opens the encrypted vault, then asks for its master password.'**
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
  /// **'Travel Mode'**
  String get travelMode;

  /// No description provided for @travelSafe.
  ///
  /// In en, this message translates to:
  /// **'Safe for travel'**
  String get travelSafe;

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

  /// No description provided for @locked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get locked;

  /// No description provided for @searchItems.
  ///
  /// In en, this message translates to:
  /// **'Search {count} items'**
  String searchItems(int count);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @weakPassword.
  ///
  /// In en, this message translates to:
  /// **'Weak password'**
  String get weakPassword;

  /// No description provided for @reusedPassword.
  ///
  /// In en, this message translates to:
  /// **'Reused password'**
  String get reusedPassword;

  /// No description provided for @reusedWith.
  ///
  /// In en, this message translates to:
  /// **'Reused with {title}'**
  String reusedWith(String title);

  /// No description provided for @samePasswordAs.
  ///
  /// In en, this message translates to:
  /// **'Same password as {title}'**
  String samePasswordAs(String title);

  /// No description provided for @changeAction.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeAction;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @passwordsMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords match'**
  String get passwordsMatch;

  /// No description provided for @noRecovery.
  ///
  /// In en, this message translates to:
  /// **'There is no recovery. If you forget the master password, nobody can open this vault. Keep a backup.'**
  String get noRecovery;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepOf(int step, int total);

  /// No description provided for @biometricStepTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock with your fingerprint?'**
  String get biometricStepTitle;

  /// No description provided for @biometricStepBody.
  ///
  /// In en, this message translates to:
  /// **'Open Keyvault with a touch. The master password always works too.'**
  String get biometricStepBody;

  /// No description provided for @biometricStayInAndroid.
  ///
  /// In en, this message translates to:
  /// **'Fingerprints stay in Android. Keyvault never sees them.'**
  String get biometricStayInAndroid;

  /// No description provided for @biometricAfterRestart.
  ///
  /// In en, this message translates to:
  /// **'After a restart, Keyvault asks for the master password once.'**
  String get biometricAfterRestart;

  /// No description provided for @biometricChangeLater.
  ///
  /// In en, this message translates to:
  /// **'Change this any time in Settings, Security.'**
  String get biometricChangeLater;

  /// No description provided for @turnOnFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Turn on fingerprint'**
  String get turnOnFingerprint;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @settingsAppearanceHelp.
  ///
  /// In en, this message translates to:
  /// **'Dark · Liquid Glass'**
  String get settingsAppearanceHelp;

  /// No description provided for @lockNowShort.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get lockNowShort;

  /// No description provided for @vaultEncryptedOnDevice.
  ///
  /// In en, this message translates to:
  /// **'{count} items · Encrypted on this device'**
  String vaultEncryptedOnDevice(int count);

  /// No description provided for @securityValue.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock {timeout} · Master password'**
  String securityValue(String timeout);

  /// No description provided for @autofillOffHelp.
  ///
  /// In en, this message translates to:
  /// **'Let Android offer saved logins in other apps.'**
  String get autofillOffHelp;

  /// No description provided for @syncBackupValue.
  ///
  /// In en, this message translates to:
  /// **'Folder sync · {status}'**
  String syncBackupValue(String status);

  /// No description provided for @sharingContactsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} contacts'**
  String sharingContactsCount(int count);

  /// No description provided for @advancedHelp.
  ///
  /// In en, this message translates to:
  /// **'Backup, breach check, erase'**
  String get advancedHelp;

  /// No description provided for @aboutHelp.
  ///
  /// In en, this message translates to:
  /// **'Release notes, licences, privacy'**
  String get aboutHelp;

  /// No description provided for @languageValueSystem.
  ///
  /// In en, this message translates to:
  /// **'System language'**
  String get languageValueSystem;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncing;

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'Sync error'**
  String get syncError;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get syncFailed;

  /// No description provided for @syncFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Keyvault could not write to the folder. Your vault on this phone is fine and still works.'**
  String get syncFailedBody;

  /// No description provided for @retryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get retryNow;

  /// No description provided for @retryingIn.
  ///
  /// In en, this message translates to:
  /// **'Retrying in {seconds} s'**
  String retryingIn(int seconds);

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @synced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get synced;

  /// No description provided for @chooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get chooseFolder;

  /// No description provided for @folderPermissionNote.
  ///
  /// In en, this message translates to:
  /// **'Keyvault only reads and writes this folder. No new permission.'**
  String get folderPermissionNote;

  /// No description provided for @stopSyncingHelp.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing releases the folder permission and leaves the files.'**
  String get stopSyncingHelp;

  /// No description provided for @restoreAsNew.
  ///
  /// In en, this message translates to:
  /// **'Restore as new'**
  String get restoreAsNew;

  /// No description provided for @keepPhoneCopy.
  ///
  /// In en, this message translates to:
  /// **'Keep phone copy'**
  String get keepPhoneCopy;

  /// No description provided for @rollbackTitle.
  ///
  /// In en, this message translates to:
  /// **'The folder copy is older'**
  String get rollbackTitle;

  /// No description provided for @rollbackBody.
  ///
  /// In en, this message translates to:
  /// **'This file is older than the last one this phone wrote. A sync app may have restored an old copy. Your phone copy was kept.'**
  String get rollbackBody;

  /// No description provided for @conflictBanner.
  ///
  /// In en, this message translates to:
  /// **'{count} item changed on both devices. The newer edit was kept. The other version is in backup 1.'**
  String conflictBanner(int count);

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @lastResult.
  ///
  /// In en, this message translates to:
  /// **'Last result'**
  String get lastResult;

  /// No description provided for @lastResultSummary.
  ///
  /// In en, this message translates to:
  /// **'{added} added · {updated} updated'**
  String lastResultSummary(int added, int updated);

  /// No description provided for @syncReadFolder.
  ///
  /// In en, this message translates to:
  /// **'Read the folder copy'**
  String get syncReadFolder;

  /// No description provided for @syncMergeItems.
  ///
  /// In en, this message translates to:
  /// **'Merge items'**
  String get syncMergeItems;

  /// No description provided for @syncWriteFile.
  ///
  /// In en, this message translates to:
  /// **'Write the encrypted file'**
  String get syncWriteFile;

  /// No description provided for @mergingItems.
  ///
  /// In en, this message translates to:
  /// **'Merging {count} items'**
  String mergingItems(int count);

  /// No description provided for @restoreFolderStepsTitle.
  ///
  /// In en, this message translates to:
  /// **'What happens next'**
  String get restoreFolderStepsTitle;

  /// No description provided for @restoreFolderStep1.
  ///
  /// In en, this message translates to:
  /// **'Keyvault opens the file from the folder'**
  String get restoreFolderStep1;

  /// No description provided for @restoreFolderStep2.
  ///
  /// In en, this message translates to:
  /// **'Your master password unlocks it on this phone'**
  String get restoreFolderStep2;

  /// No description provided for @restoreFolderStep3.
  ///
  /// In en, this message translates to:
  /// **'The vault on this phone is replaced'**
  String get restoreFolderStep3;

  /// No description provided for @restoreReplaceWarning.
  ///
  /// In en, this message translates to:
  /// **'Replace the vault on this device with the selected file? This cannot be undone.'**
  String get restoreReplaceWarning;

  /// No description provided for @backupUsesTodayPassword.
  ///
  /// In en, this message translates to:
  /// **'A backup opens with the master password you use today. Keep the file somewhere safe.'**
  String get backupUsesTodayPassword;

  /// No description provided for @lastBackupNever.
  ///
  /// In en, this message translates to:
  /// **'Last backup · Never'**
  String get lastBackupNever;

  /// No description provided for @auditNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{need} of {total} logins need attention'**
  String auditNeedAttention(int need, int total);

  /// No description provided for @fixAction.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get fixAction;

  /// No description provided for @fixNext.
  ///
  /// In en, this message translates to:
  /// **'Fix next'**
  String get fixNext;

  /// No description provided for @checksHeading.
  ///
  /// In en, this message translates to:
  /// **'Checks'**
  String get checksHeading;

  /// No description provided for @oldPasswords.
  ///
  /// In en, this message translates to:
  /// **'Old passwords'**
  String get oldPasswords;

  /// No description provided for @twoFaSetUp.
  ///
  /// In en, this message translates to:
  /// **'2FA set up'**
  String get twoFaSetUp;

  /// No description provided for @excludedFromAuditRow.
  ///
  /// In en, this message translates to:
  /// **'Excluded from audit'**
  String get excludedFromAuditRow;

  /// No description provided for @emptyVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get emptyVaultTitle;

  /// No description provided for @emptyVaultBody.
  ///
  /// In en, this message translates to:
  /// **'Add your first login. Everything stays encrypted on this phone.'**
  String get emptyVaultBody;

  /// No description provided for @addItemHelp.
  ///
  /// In en, this message translates to:
  /// **'Username, password and website'**
  String get addItemHelp;

  /// No description provided for @importBackupHelp.
  ///
  /// In en, this message translates to:
  /// **'Open an encrypted Keyvault file'**
  String get importBackupHelp;

  /// No description provided for @setupHeading.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get setupHeading;

  /// No description provided for @turnOnAutofill.
  ///
  /// In en, this message translates to:
  /// **'Turn on Autofill'**
  String get turnOnAutofill;

  /// No description provided for @turnOnAutofillHelp.
  ///
  /// In en, this message translates to:
  /// **'Fill logins in other apps'**
  String get turnOnAutofillHelp;

  /// No description provided for @fingerprintUnlock.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint unlock'**
  String get fingerprintUnlock;

  /// No description provided for @backUpToFolder.
  ///
  /// In en, this message translates to:
  /// **'Back up to a folder'**
  String get backUpToFolder;

  /// No description provided for @backUpToFolderHelp.
  ///
  /// In en, this message translates to:
  /// **'Keeps an encrypted copy'**
  String get backUpToFolderHelp;

  /// No description provided for @locksAgain.
  ///
  /// In en, this message translates to:
  /// **'Locks again after {timeout} in the background'**
  String locksAgain(String timeout);

  /// No description provided for @wrongPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'That master password is not correct. Check your keyboard language and try again.'**
  String get wrongPasswordHint;

  /// No description provided for @tooManyTries.
  ///
  /// In en, this message translates to:
  /// **'Too many tries'**
  String get tooManyTries;

  /// No description provided for @tooManyTriesBody.
  ///
  /// In en, this message translates to:
  /// **'For your safety, wait a moment before trying again.'**
  String get tooManyTriesBody;

  /// No description provided for @fingerprintAfterWait.
  ///
  /// In en, this message translates to:
  /// **'Your fingerprint works again after the wait.'**
  String get fingerprintAfterWait;

  /// No description provided for @autofillStep1.
  ///
  /// In en, this message translates to:
  /// **'Open Android settings'**
  String get autofillStep1;

  /// No description provided for @autofillStep2.
  ///
  /// In en, this message translates to:
  /// **'Passwords and accounts, then Autofill service'**
  String get autofillStep2;

  /// No description provided for @autofillStep3.
  ///
  /// In en, this message translates to:
  /// **'Choose Keyvault'**
  String get autofillStep3;

  /// No description provided for @autofillWhatYouSee.
  ///
  /// In en, this message translates to:
  /// **'What you will see · Android'**
  String get autofillWhatYouSee;

  /// No description provided for @autofillNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get autofillNone;

  /// No description provided for @autofillTrustFill.
  ///
  /// In en, this message translates to:
  /// **'Fills only after you unlock'**
  String get autofillTrustFill;

  /// No description provided for @autofillTrustMatch.
  ///
  /// In en, this message translates to:
  /// **'Only in the app or site you saved it for'**
  String get autofillTrustMatch;

  /// No description provided for @autofillTrustLocal.
  ///
  /// In en, this message translates to:
  /// **'Nothing leaves this phone'**
  String get autofillTrustLocal;

  /// No description provided for @chooseAnotherFile.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get chooseAnotherFile;

  /// No description provided for @encryptedLabel.
  ///
  /// In en, this message translates to:
  /// **'Encrypted'**
  String get encryptedLabel;

  /// No description provided for @previewHeading.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get previewHeading;

  /// No description provided for @themeHelpGlass.
  ///
  /// In en, this message translates to:
  /// **'Frosted surfaces. Uses the Light, Dark, or System choice above.'**
  String get themeHelpGlass;

  /// No description provided for @newItem.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get newItem;

  /// No description provided for @syncFinished.
  ///
  /// In en, this message translates to:
  /// **'Sync finished'**
  String get syncFinished;

  /// No description provided for @folderCopyOlder.
  ///
  /// In en, this message translates to:
  /// **'The folder copy is older'**
  String get folderCopyOlder;

  /// No description provided for @openAudit.
  ///
  /// In en, this message translates to:
  /// **'Open Audit'**
  String get openAudit;

  /// No description provided for @lockAction.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get lockAction;

  /// No description provided for @allGood.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get allGood;

  /// No description provided for @weakCount.
  ///
  /// In en, this message translates to:
  /// **'{count} Weak'**
  String weakCount(int count);

  /// No description provided for @reusedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} Reused'**
  String reusedCount(int count);

  /// No description provided for @okCount.
  ///
  /// In en, this message translates to:
  /// **'{count} OK'**
  String okCount(int count);

  /// No description provided for @autofillMatches.
  ///
  /// In en, this message translates to:
  /// **'Autofill matches'**
  String get autofillMatches;

  /// No description provided for @shareWithContact.
  ///
  /// In en, this message translates to:
  /// **'Share with a contact'**
  String get shareWithContact;

  /// No description provided for @shareWithContactHelp.
  ///
  /// In en, this message translates to:
  /// **'Locked to their sharing key'**
  String get shareWithContactHelp;

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @oneTimeSetup.
  ///
  /// In en, this message translates to:
  /// **'One-time code setup key'**
  String get oneTimeSetup;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @addANote.
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get addANote;

  /// No description provided for @generatorInline.
  ///
  /// In en, this message translates to:
  /// **'Generator options'**
  String get generatorInline;

  /// No description provided for @useInThisLogin.
  ///
  /// In en, this message translates to:
  /// **'Use in this login'**
  String get useInThisLogin;

  /// No description provided for @passwordHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get passwordHistory;

  /// No description provided for @passwordHistoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count} previous passwords'**
  String passwordHistoryCount(int count);

  /// No description provided for @passwordHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No previous passwords'**
  String get passwordHistoryEmpty;

  /// No description provided for @passwordHistoryHelp.
  ///
  /// In en, this message translates to:
  /// **'Passwords this item used before'**
  String get passwordHistoryHelp;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @clearHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear password history?'**
  String get clearHistoryTitle;

  /// No description provided for @clearHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'Previous passwords for this item are removed. The current password stays.'**
  String get clearHistoryBody;

  /// No description provided for @historyReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced {when}'**
  String historyReplaced(String when);

  /// No description provided for @importFromApp.
  ///
  /// In en, this message translates to:
  /// **'Import from another app'**
  String get importFromApp;

  /// No description provided for @importFromAppHelp.
  ///
  /// In en, this message translates to:
  /// **'Chrome, Samsung Pass, Bitwarden, Enpass, 1Password, or KeePass'**
  String get importFromAppHelp;

  /// No description provided for @importSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Import passwords'**
  String get importSourceTitle;

  /// No description provided for @importSourceBody.
  ///
  /// In en, this message translates to:
  /// **'Choose the app that wrote the export. The file stays on this phone.'**
  String get importSourceBody;

  /// No description provided for @importChrome.
  ///
  /// In en, this message translates to:
  /// **'Chrome / Google Password Manager'**
  String get importChrome;

  /// No description provided for @importChromeHelp.
  ///
  /// In en, this message translates to:
  /// **'CSV'**
  String get importChromeHelp;

  /// No description provided for @importBitwarden.
  ///
  /// In en, this message translates to:
  /// **'Bitwarden'**
  String get importBitwarden;

  /// No description provided for @importBitwardenHelp.
  ///
  /// In en, this message translates to:
  /// **'Encrypted or plain JSON, CSV'**
  String get importBitwardenHelp;

  /// No description provided for @importEnpass.
  ///
  /// In en, this message translates to:
  /// **'Enpass'**
  String get importEnpass;

  /// No description provided for @importEnpassHelp.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup (.enpassbackup, .enpassvault) or JSON'**
  String get importEnpassHelp;

  /// No description provided for @importOnePassword.
  ///
  /// In en, this message translates to:
  /// **'1Password'**
  String get importOnePassword;

  /// No description provided for @importOnePasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'.1pux archive or CSV'**
  String get importOnePasswordHelp;

  /// No description provided for @importKeePass.
  ///
  /// In en, this message translates to:
  /// **'KeePass / KeePassXC'**
  String get importKeePass;

  /// No description provided for @importKeePassHelp.
  ///
  /// In en, this message translates to:
  /// **'Encrypted vault (.kdbx)'**
  String get importKeePassHelp;

  /// No description provided for @importUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock backup'**
  String get importUnlockTitle;

  /// No description provided for @importUnlockBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the master password for this export. Decryption stays on this phone.'**
  String get importUnlockBody;

  /// No description provided for @importMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Master password'**
  String get importMasterPassword;

  /// No description provided for @importAddKeyfile.
  ///
  /// In en, this message translates to:
  /// **'Add keyfile (optional)'**
  String get importAddKeyfile;

  /// No description provided for @importClearKeyfile.
  ///
  /// In en, this message translates to:
  /// **'Remove keyfile'**
  String get importClearKeyfile;

  /// No description provided for @importDecryptPreview.
  ///
  /// In en, this message translates to:
  /// **'Decrypt and preview'**
  String get importDecryptPreview;

  /// No description provided for @importWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'That password did not open this backup.'**
  String get importWrongPassword;

  /// No description provided for @importBitwardenAccountEncrypted.
  ///
  /// In en, this message translates to:
  /// **'This Bitwarden file is locked to the account. Export a password-protected encrypted JSON file.'**
  String get importBitwardenAccountEncrypted;

  /// No description provided for @importInvalidFile.
  ///
  /// In en, this message translates to:
  /// **'That file could not be read as this app\'s export.'**
  String get importInvalidFile;

  /// No description provided for @importChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose export file'**
  String get importChooseFile;

  /// No description provided for @importDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get importDuplicates;

  /// No description provided for @importToAdd.
  ///
  /// In en, this message translates to:
  /// **'New items'**
  String get importToAdd;

  /// No description provided for @importWarnings.
  ///
  /// In en, this message translates to:
  /// **'Warnings'**
  String get importWarnings;

  /// No description provided for @importUpdateDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Update matching passwords'**
  String get importUpdateDuplicates;

  /// No description provided for @importSkipDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Skip duplicates'**
  String get importSkipDuplicates;

  /// No description provided for @importDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Import finished'**
  String get importDoneTitle;

  /// No description provided for @importFileDeleted.
  ///
  /// In en, this message translates to:
  /// **'The plaintext export file was deleted.'**
  String get importFileDeleted;

  /// No description provided for @importFileKeep.
  ///
  /// In en, this message translates to:
  /// **'Delete the export file yourself. This phone could not remove it.'**
  String get importFileKeep;

  /// No description provided for @importPlaintextWarning.
  ///
  /// In en, this message translates to:
  /// **'The export is plaintext. Delete it when the import finishes.'**
  String get importPlaintextWarning;

  /// No description provided for @encryptedBitwarden.
  ///
  /// In en, this message translates to:
  /// **'This Bitwarden file is locked to the account. Export a password-protected encrypted JSON file.'**
  String get encryptedBitwarden;

  /// No description provided for @importRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get importRejected;

  /// No description provided for @coverLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault locked'**
  String get coverLockedTitle;

  /// No description provided for @coverPasswordsHidden.
  ///
  /// In en, this message translates to:
  /// **'Passwords hidden on cover'**
  String get coverPasswordsHidden;

  /// No description provided for @coverTouchFor2fa.
  ///
  /// In en, this message translates to:
  /// **'Touch sensor for 2FA'**
  String get coverTouchFor2fa;

  /// No description provided for @coverQuickCopy.
  ///
  /// In en, this message translates to:
  /// **'2FA Quick Copy'**
  String get coverQuickCopy;

  /// No description provided for @coverOneTimeCode.
  ///
  /// In en, this message translates to:
  /// **'One-time code'**
  String get coverOneTimeCode;

  /// No description provided for @coverNoCodes.
  ///
  /// In en, this message translates to:
  /// **'No one-time codes saved'**
  String get coverNoCodes;

  /// No description provided for @coverGlanceSetting.
  ///
  /// In en, this message translates to:
  /// **'Cover screen 2FA glance'**
  String get coverGlanceSetting;

  /// No description provided for @coverGlanceHelp.
  ///
  /// In en, this message translates to:
  /// **'When the phone is folded shut, keep one-time codes on the cover. Passwords stay hidden. Off locks the vault.'**
  String get coverGlanceHelp;

  /// No description provided for @flexReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only top · Flex mode'**
  String get flexReadOnly;

  /// No description provided for @revealAction.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get revealAction;

  /// No description provided for @coverCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get coverCopy;

  /// No description provided for @privacyHeading.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacyHeading;

  /// No description provided for @syncOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get syncOff;

  /// No description provided for @expiryReminders.
  ///
  /// In en, this message translates to:
  /// **'Expiry reminders'**
  String get expiryReminders;

  /// No description provided for @expiryRemindersHelp.
  ///
  /// In en, this message translates to:
  /// **'A generic reminder when a card, ID, or note is close to its date. The notice never names the item.'**
  String get expiryRemindersHelp;

  /// No description provided for @expiryLeadTime.
  ///
  /// In en, this message translates to:
  /// **'Remind before'**
  String get expiryLeadTime;

  /// No description provided for @expiryLeadDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String expiryLeadDays(int days);

  /// No description provided for @expiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String expiresOn(String date);

  /// No description provided for @expiresInDays.
  ///
  /// In en, this message translates to:
  /// **'Expires in {days} days'**
  String expiresInDays(int days);

  /// No description provided for @expiresToday.
  ///
  /// In en, this message translates to:
  /// **'Expires today'**
  String get expiresToday;

  /// No description provided for @expiredBadge.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expiredBadge;

  /// No description provided for @expiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get expiringSoon;

  /// No description provided for @expiryDate.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get expiryDate;

  /// No description provided for @expiryDateHint.
  ///
  /// In en, this message translates to:
  /// **'YYYY-MM-DD'**
  String get expiryDateHint;

  /// No description provided for @clearExpiry.
  ///
  /// In en, this message translates to:
  /// **'Clear date'**
  String get clearExpiry;

  /// No description provided for @travelModeOn.
  ///
  /// In en, this message translates to:
  /// **'Travel Mode is on. Only items marked safe for travel are shown.'**
  String get travelModeOn;

  /// No description provided for @travelModeHelp.
  ///
  /// In en, this message translates to:
  /// **'Hides items that are not marked safe for travel. They stay encrypted in the vault.'**
  String get travelModeHelp;

  /// No description provided for @travelModeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm to turn Travel Mode off'**
  String get travelModeConfirm;

  /// No description provided for @attachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach file'**
  String get attachFile;

  /// No description provided for @attachmentUsage.
  ///
  /// In en, this message translates to:
  /// **'{used} / {limit} MB'**
  String attachmentUsage(String used, String limit);

  /// No description provided for @attachmentDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get attachmentDelete;

  /// No description provided for @attachmentViewer.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get attachmentViewer;

  /// No description provided for @attachmentTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That file is over the 10 MB limit.'**
  String get attachmentTooLarge;

  /// No description provided for @attachmentVaultFull.
  ///
  /// In en, this message translates to:
  /// **'Attachments in this vault are at the 100 MB limit.'**
  String get attachmentVaultFull;

  /// No description provided for @notifyExpiryTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyvault'**
  String get notifyExpiryTitle;

  /// No description provided for @notifyExpiryBody.
  ///
  /// In en, this message translates to:
  /// **'You have items expiring soon in Keyvault'**
  String get notifyExpiryBody;

  /// No description provided for @websiteIcons.
  ///
  /// In en, this message translates to:
  /// **'Website icons'**
  String get websiteIcons;

  /// No description provided for @websiteIconsHelp.
  ///
  /// In en, this message translates to:
  /// **'Off by default. When on, only bare domain names are requested.'**
  String get websiteIconsHelp;

  /// No description provided for @clearIconCache.
  ///
  /// In en, this message translates to:
  /// **'Clear icon cache'**
  String get clearIconCache;

  /// No description provided for @iconCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Icon cache cleared'**
  String get iconCacheCleared;

  /// No description provided for @passwordCopied.
  ///
  /// In en, this message translates to:
  /// **'Password copied'**
  String get passwordCopied;

  /// No description provided for @usernameCopied.
  ///
  /// In en, this message translates to:
  /// **'Username copied'**
  String get usernameCopied;

  /// No description provided for @otpCopied.
  ///
  /// In en, this message translates to:
  /// **'One-time code copied'**
  String get otpCopied;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @auditReused.
  ///
  /// In en, this message translates to:
  /// **'Reused'**
  String get auditReused;

  /// No description provided for @encryptionAndRecovery.
  ///
  /// In en, this message translates to:
  /// **'Encryption & Recovery'**
  String get encryptionAndRecovery;

  /// No description provided for @vaultFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Vault Format'**
  String get vaultFormatLabel;

  /// No description provided for @vaultFormatV2.
  ///
  /// In en, this message translates to:
  /// **'v2'**
  String get vaultFormatV2;

  /// No description provided for @vaultFormatLegacy.
  ///
  /// In en, this message translates to:
  /// **'Legacy'**
  String get vaultFormatLegacy;

  /// No description provided for @kdfPresetLabel.
  ///
  /// In en, this message translates to:
  /// **'Argon2id KDF'**
  String get kdfPresetLabel;

  /// No description provided for @kdfPresetSummary.
  ///
  /// In en, this message translates to:
  /// **'{preset} · {memory} KiB · {passes} passes · {lanes} lanes'**
  String kdfPresetSummary(String preset, int memory, int passes, int lanes);

  /// No description provided for @kdfStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get kdfStandard;

  /// No description provided for @kdfStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get kdfStrong;

  /// No description provided for @kdfHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get kdfHigh;

  /// No description provided for @kdfCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get kdfCustom;

  /// No description provided for @benchmarkAndUpgradeKdf.
  ///
  /// In en, this message translates to:
  /// **'Benchmark & Upgrade KDF'**
  String get benchmarkAndUpgradeKdf;

  /// No description provided for @kdfUpgradeHelp.
  ///
  /// In en, this message translates to:
  /// **'Measure unlock time on this device, then re-wrap the password slot with the chosen preset.'**
  String get kdfUpgradeHelp;

  /// No description provided for @benchmarkKdf.
  ///
  /// In en, this message translates to:
  /// **'Benchmark'**
  String get benchmarkKdf;

  /// No description provided for @upgradeKdf.
  ///
  /// In en, this message translates to:
  /// **'Upgrade KDF'**
  String get upgradeKdf;

  /// No description provided for @kdfBenchmarkResult.
  ///
  /// In en, this message translates to:
  /// **'Unlock derivation took {millis} ms.'**
  String kdfBenchmarkResult(int millis);

  /// No description provided for @emergencyRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Emergency Recovery Key'**
  String get emergencyRecoveryKey;

  /// No description provided for @recoveryKeyReady.
  ///
  /// In en, this message translates to:
  /// **'A recovery key is stored as a wrapped slot.'**
  String get recoveryKeyReady;

  /// No description provided for @recoveryKeyMissing.
  ///
  /// In en, this message translates to:
  /// **'Generate a recovery key so you can unlock if the master password is lost.'**
  String get recoveryKeyMissing;

  /// No description provided for @generateRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Generate recovery key'**
  String get generateRecoveryKey;

  /// No description provided for @rotateRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Rotate recovery key'**
  String get rotateRecoveryKey;

  /// No description provided for @recoveryKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Write this key down and keep it offline. Keyvault never stores the plaintext recovery key.'**
  String get recoveryKeyHelp;

  /// No description provided for @copyRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Copy recovery key'**
  String get copyRecoveryKey;

  /// No description provided for @savedRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'I saved my recovery key'**
  String get savedRecoveryKey;

  /// No description provided for @useRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Use recovery key'**
  String get useRecoveryKey;

  /// No description provided for @recoveryUnlockHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the emergency recovery key for this vault.'**
  String get recoveryUnlockHelp;

  /// No description provided for @recoveryKeyField.
  ///
  /// In en, this message translates to:
  /// **'Recovery key'**
  String get recoveryKeyField;

  /// No description provided for @unlockWithRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Unlock with recovery key'**
  String get unlockWithRecoveryKey;

  /// No description provided for @useMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Use master password'**
  String get useMasterPassword;

  /// No description provided for @wrongRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'That recovery key is not correct.'**
  String get wrongRecoveryKey;

  /// No description provided for @recoverySetNewPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'The vault is open. You can set a new master password now.'**
  String get recoverySetNewPasswordHelp;

  /// No description provided for @setNewMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Set new master password'**
  String get setNewMasterPassword;

  /// No description provided for @skipNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Keep current master password'**
  String get skipNewPassword;

  /// No description provided for @chooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose icon'**
  String get chooseIcon;

  /// No description provided for @changeIcon.
  ///
  /// In en, this message translates to:
  /// **'Change icon'**
  String get changeIcon;

  /// No description provided for @removeIcon.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeIcon;

  /// No description provided for @customIconInvalid.
  ///
  /// In en, this message translates to:
  /// **'That file is not a PNG, JPEG, or WebP image that Keyvault can use.'**
  String get customIconInvalid;

  /// No description provided for @currentMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Current master password'**
  String get currentMasterPassword;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the master password.'**
  String get passwordRequired;

  /// No description provided for @masterPasswordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Master password updated'**
  String get masterPasswordUpdated;

  /// No description provided for @vaultErased.
  ///
  /// In en, this message translates to:
  /// **'Vault erased'**
  String get vaultErased;

  /// No description provided for @kdfUpgraded.
  ///
  /// In en, this message translates to:
  /// **'KDF upgraded'**
  String get kdfUpgraded;

  /// No description provided for @recoveryKeyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recovery key ready'**
  String get recoveryKeyUpdated;

  /// No description provided for @hardwareKeys.
  ///
  /// In en, this message translates to:
  /// **'Hardware Keys'**
  String get hardwareKeys;

  /// No description provided for @hardwareKeysHelp.
  ///
  /// In en, this message translates to:
  /// **'Unlock with the master password and a FIDO2 key over NFC or USB-C.'**
  String get hardwareKeysHelp;

  /// No description provided for @addHardwareKey.
  ///
  /// In en, this message translates to:
  /// **'Add hardware key'**
  String get addHardwareKey;

  /// No description provided for @hardwareKeyNickname.
  ///
  /// In en, this message translates to:
  /// **'Key nickname'**
  String get hardwareKeyNickname;

  /// No description provided for @hardwareTransportNfc.
  ///
  /// In en, this message translates to:
  /// **'NFC'**
  String get hardwareTransportNfc;

  /// No description provided for @hardwareTransportUsb.
  ///
  /// In en, this message translates to:
  /// **'USB-C'**
  String get hardwareTransportUsb;

  /// No description provided for @hardwareKeyAddedOn.
  ///
  /// In en, this message translates to:
  /// **'Added {date}'**
  String hardwareKeyAddedOn(String date);

  /// No description provided for @removeHardwareKey.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeHardwareKey;

  /// No description provided for @requireHardwareKey.
  ///
  /// In en, this message translates to:
  /// **'Require hardware key'**
  String get requireHardwareKey;

  /// No description provided for @hardwareTapPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap an NFC key or plug in a USB-C hardware key.'**
  String get hardwareTapPrompt;

  /// No description provided for @hardwareWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the hardware key…'**
  String get hardwareWaiting;

  /// No description provided for @hardwarePin.
  ///
  /// In en, this message translates to:
  /// **'Hardware key PIN'**
  String get hardwarePin;

  /// No description provided for @hardwareNfcDisabled.
  ///
  /// In en, this message translates to:
  /// **'Turn on NFC to use a hardware key.'**
  String get hardwareNfcDisabled;

  /// No description provided for @hardwareUsbDenied.
  ///
  /// In en, this message translates to:
  /// **'USB permission was denied.'**
  String get hardwareUsbDenied;

  /// No description provided for @hardwareUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This key does not support hmac-secret.'**
  String get hardwareUnsupported;

  /// No description provided for @hardwareCancelled.
  ///
  /// In en, this message translates to:
  /// **'Hardware key request cancelled.'**
  String get hardwareCancelled;

  /// No description provided for @hardwarePinRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the hardware key PIN.'**
  String get hardwarePinRequired;

  /// No description provided for @hardwarePinInvalid.
  ///
  /// In en, this message translates to:
  /// **'That hardware key PIN is not correct.'**
  String get hardwarePinInvalid;

  /// No description provided for @hardwareKeyAdded.
  ///
  /// In en, this message translates to:
  /// **'Hardware key added'**
  String get hardwareKeyAdded;

  /// No description provided for @hardwareKeyRemoved.
  ///
  /// In en, this message translates to:
  /// **'Hardware key removed'**
  String get hardwareKeyRemoved;

  /// No description provided for @useRecoveryKeyFallback.
  ///
  /// In en, this message translates to:
  /// **'Use recovery key'**
  String get useRecoveryKeyFallback;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @settingHelpTooltip.
  ///
  /// In en, this message translates to:
  /// **'About {title}'**
  String settingHelpTooltip(String title);

  /// No description provided for @helpVaultFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault Format'**
  String get helpVaultFormatTitle;

  /// No description provided for @helpVaultFormatBody.
  ///
  /// In en, this message translates to:
  /// **'Vault Format v2 stores an authenticated header, a password slot, and optional recovery and hardware-key slots. It keeps older vaults readable while making tampering easier to detect.'**
  String get helpVaultFormatBody;

  /// No description provided for @helpKdfTitle.
  ///
  /// In en, this message translates to:
  /// **'Argon2id KDF'**
  String get helpKdfTitle;

  /// No description provided for @helpKdfBody.
  ///
  /// In en, this message translates to:
  /// **'Argon2id turns your master password into the vault key. A stronger preset uses more memory and time, which makes guessing the password slower on this device.'**
  String get helpKdfBody;

  /// No description provided for @helpHardwareKeysTitle.
  ///
  /// In en, this message translates to:
  /// **'Hardware Keys'**
  String get helpHardwareKeysTitle;

  /// No description provided for @helpHardwareKeysBody.
  ///
  /// In en, this message translates to:
  /// **'A FIDO2 key can unlock over NFC or USB-C together with the master password. The key never leaves a secret that Keyvault can reuse without the physical device.'**
  String get helpHardwareKeysBody;

  /// No description provided for @helpRecoveryKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency Recovery Key'**
  String get helpRecoveryKeyTitle;

  /// No description provided for @helpRecoveryKeyBody.
  ///
  /// In en, this message translates to:
  /// **'The recovery key can unlock the vault if you forget the master password. Write it down and keep it offline. Keyvault never stores the plaintext recovery key.'**
  String get helpRecoveryKeyBody;

  /// No description provided for @helpClipboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear clipboard'**
  String get helpClipboardTitle;

  /// No description provided for @helpClipboardBody.
  ///
  /// In en, this message translates to:
  /// **'After you copy a password, Keyvault can wipe it from the clipboard after a short delay. That lowers the chance another app reads it later.'**
  String get helpClipboardBody;

  /// No description provided for @helpScreenshotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow screenshots'**
  String get helpScreenshotsTitle;

  /// No description provided for @helpScreenshotsBody.
  ///
  /// In en, this message translates to:
  /// **'Screenshots are blocked by default so vault contents do not appear in recents or screen recordings. Turn this on only when you need to capture the screen.'**
  String get helpScreenshotsBody;

  /// No description provided for @helpSharingKeysTitle.
  ///
  /// In en, this message translates to:
  /// **'Sharing keys'**
  String get helpSharingKeysTitle;

  /// No description provided for @helpSharingKeysBody.
  ///
  /// In en, this message translates to:
  /// **'Sharing keys encrypt an item for someone you trust so you can send it through any app. Only a contact who holds the matching key can open it.'**
  String get helpSharingKeysBody;

  /// No description provided for @helpFolderSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync and Backup'**
  String get helpFolderSyncTitle;

  /// No description provided for @helpFolderSyncBody.
  ///
  /// In en, this message translates to:
  /// **'Folder sync keeps an encrypted copy of the vault in a folder you choose, such as a cloud drive folder. The folder only ever sees ciphertext.'**
  String get helpFolderSyncBody;

  /// No description provided for @helpBreachCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Breach check'**
  String get helpBreachCheckTitle;

  /// No description provided for @helpBreachCheckBody.
  ///
  /// In en, this message translates to:
  /// **'The breach check uses k-anonymity: only a short hash prefix is sent, never the password itself. You can see if a password appeared in a known leak without revealing it.'**
  String get helpBreachCheckBody;

  /// No description provided for @helpAutofillTitle.
  ///
  /// In en, this message translates to:
  /// **'Autofill'**
  String get helpAutofillTitle;

  /// No description provided for @helpAutofillBody.
  ///
  /// In en, this message translates to:
  /// **'Autofill lets Keyvault offer saved logins in other apps and browsers. It stays on this device and fills only after you unlock the vault.'**
  String get helpAutofillBody;

  /// No description provided for @settingsAutofillPasskeys.
  ///
  /// In en, this message translates to:
  /// **'Autofill & Passkeys'**
  String get settingsAutofillPasskeys;

  /// No description provided for @categoryPasskey.
  ///
  /// In en, this message translates to:
  /// **'Passkeys'**
  String get categoryPasskey;

  /// No description provided for @passkeyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No passkeys yet'**
  String get passkeyEmpty;

  /// No description provided for @passkeyEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'A site or app can save a passkey here after you turn on Keyvault in Android passkey settings.'**
  String get passkeyEmptyHelp;

  /// No description provided for @passkeyRpId.
  ///
  /// In en, this message translates to:
  /// **'Site'**
  String get passkeyRpId;

  /// No description provided for @passkeyUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get passkeyUsername;

  /// No description provided for @passkeyCreated.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String passkeyCreated(String date);

  /// No description provided for @passkeyLastUsed.
  ///
  /// In en, this message translates to:
  /// **'Last used {date}'**
  String passkeyLastUsed(String date);

  /// No description provided for @passkeyNeverUsed.
  ///
  /// In en, this message translates to:
  /// **'Not used yet'**
  String get passkeyNeverUsed;

  /// No description provided for @passkeyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete passkey'**
  String get passkeyDelete;

  /// No description provided for @passkeyDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this passkey?'**
  String get passkeyDeleteTitle;

  /// No description provided for @passkeyDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The site will no longer accept this passkey from Keyvault. A tombstone is kept so a future sync can tell your other devices.'**
  String get passkeyDeleteBody;

  /// No description provided for @passkeyLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked passkeys'**
  String get passkeyLinked;

  /// No description provided for @passkeyStandalone.
  ///
  /// In en, this message translates to:
  /// **'Saved in this vault'**
  String get passkeyStandalone;

  /// No description provided for @passkeyAlgorithmEs256.
  ///
  /// In en, this message translates to:
  /// **'ES256'**
  String get passkeyAlgorithmEs256;

  /// No description provided for @passkeyAlgorithmEd25519.
  ///
  /// In en, this message translates to:
  /// **'Ed25519'**
  String get passkeyAlgorithmEd25519;

  /// No description provided for @passkeysCredentialManager.
  ///
  /// In en, this message translates to:
  /// **'Passkeys (Android Credential Manager)'**
  String get passkeysCredentialManager;

  /// No description provided for @passkeysCredentialManagerHelp.
  ///
  /// In en, this message translates to:
  /// **'Let Android offer Keyvault passkeys in apps and browsers.'**
  String get passkeysCredentialManagerHelp;

  /// No description provided for @passkeysOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open passkey settings'**
  String get passkeysOpenSettings;

  /// No description provided for @passkeysOpenSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Android could not open passkey settings. Open Settings, then Passwords, passkeys, and autofill.'**
  String get passkeysOpenSettingsFailed;

  /// No description provided for @passkeysStatusUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Needs Android 14'**
  String get passkeysStatusUnsupported;

  /// No description provided for @passkeysStatusOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get passkeysStatusOff;

  /// No description provided for @passkeysStatusOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get passkeysStatusOn;

  /// No description provided for @helpPasskeysTitle.
  ///
  /// In en, this message translates to:
  /// **'Passkeys'**
  String get helpPasskeysTitle;

  /// No description provided for @helpPasskeysBody.
  ///
  /// In en, this message translates to:
  /// **'A passkey lets you sign in without typing a password. Keyvault keeps the passkey in this vault and can link it to a login. Nothing is sent to a Keyvault server.'**
  String get helpPasskeysBody;

  /// No description provided for @passkeysAppleTitle.
  ///
  /// In en, this message translates to:
  /// **'Passkeys (Apple AutoFill)'**
  String get passkeysAppleTitle;

  /// No description provided for @passkeysAppleHelp.
  ///
  /// In en, this message translates to:
  /// **'Passkeys stay in this vault and can be linked to a login. Native Apple AutoFill is ready for signed Apple builds.'**
  String get passkeysAppleHelp;

  /// No description provided for @passkeysDesktopTitle.
  ///
  /// In en, this message translates to:
  /// **'Passkeys'**
  String get passkeysDesktopTitle;

  /// No description provided for @passkeysDesktopHelp.
  ///
  /// In en, this message translates to:
  /// **'The in-app passkey vault and login linking work on this device now. Desktop and browser WebAuthn autofill is planned for v26.'**
  String get passkeysDesktopHelp;

  /// No description provided for @passkeysStatusApple.
  ///
  /// In en, this message translates to:
  /// **'In-app vault active'**
  String get passkeysStatusApple;

  /// No description provided for @passkeysStatusDesktop.
  ///
  /// In en, this message translates to:
  /// **'In-app vault active'**
  String get passkeysStatusDesktop;

  /// No description provided for @autofillHostOther.
  ///
  /// In en, this message translates to:
  /// **'System autofill for this platform is not required to store or link passkeys. The vault stays on this device.'**
  String get autofillHostOther;

  /// No description provided for @passkeyProviderUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock to use a passkey'**
  String get passkeyProviderUnlockTitle;

  /// No description provided for @passkeyProviderUnlockBody.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you. The passkey stays in the vault until this succeeds.'**
  String get passkeyProviderUnlockBody;

  /// No description provided for @passkeyProviderCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Save this passkey?'**
  String get passkeyProviderCreateTitle;

  /// No description provided for @passkeyProviderCreateBody.
  ///
  /// In en, this message translates to:
  /// **'Keyvault will keep a passkey for {rp} as {user}.'**
  String passkeyProviderCreateBody(String rp, String user);

  /// No description provided for @passkeyProviderGetTitle.
  ///
  /// In en, this message translates to:
  /// **'Use this passkey?'**
  String get passkeyProviderGetTitle;

  /// No description provided for @passkeyProviderGetBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {rp} as {user}.'**
  String passkeyProviderGetBody(String rp, String user);

  /// No description provided for @passkeyProviderConfirm.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get passkeyProviderConfirm;

  /// No description provided for @passkeyProviderCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get passkeyProviderCancel;

  /// No description provided for @passkeyLinkLogin.
  ///
  /// In en, this message translates to:
  /// **'Link to login'**
  String get passkeyLinkLogin;

  /// No description provided for @passkeyChangeLogin.
  ///
  /// In en, this message translates to:
  /// **'Change login'**
  String get passkeyChangeLogin;

  /// No description provided for @passkeyUnlinkLogin.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get passkeyUnlinkLogin;

  /// No description provided for @passkeyLinkedLogin.
  ///
  /// In en, this message translates to:
  /// **'Linked login'**
  String get passkeyLinkedLogin;

  /// No description provided for @passkeyNoLinkedLogin.
  ///
  /// In en, this message translates to:
  /// **'Not linked to a login'**
  String get passkeyNoLinkedLogin;

  /// No description provided for @passkeyPickLogin.
  ///
  /// In en, this message translates to:
  /// **'Choose a login'**
  String get passkeyPickLogin;

  /// No description provided for @passkeyLinkPasskey.
  ///
  /// In en, this message translates to:
  /// **'Link passkey'**
  String get passkeyLinkPasskey;

  /// No description provided for @passkeyNoUnlinked.
  ///
  /// In en, this message translates to:
  /// **'No unlinked passkeys'**
  String get passkeyNoUnlinked;

  /// No description provided for @cloudSyncHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Zero-knowledge sync'**
  String get cloudSyncHelpTitle;

  /// No description provided for @cloudSyncHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Keyvault encrypts the vault on this device before anything is uploaded. The remote store only sees a sealed file and a small note with a time and a hash. It never sees titles, usernames, passwords, passkeys, or icons.'**
  String get cloudSyncHelpBody;

  /// No description provided for @cloudSyncHelpWebdavTitle.
  ///
  /// In en, this message translates to:
  /// **'WebDAV'**
  String get cloudSyncHelpWebdavTitle;

  /// No description provided for @cloudSyncHelpWebdavBody.
  ///
  /// In en, this message translates to:
  /// **'WebDAV is a standard way to keep files on a server you choose. Keyvault uploads only the encrypted vault. Prefer https. Use http only if you accept that the network can see the sealed file in transit.'**
  String get cloudSyncHelpWebdavBody;

  /// No description provided for @cloudSyncHelpS3Title.
  ///
  /// In en, this message translates to:
  /// **'S3-compatible storage'**
  String get cloudSyncHelpS3Title;

  /// No description provided for @cloudSyncHelpS3Body.
  ///
  /// In en, this message translates to:
  /// **'This works with Cloudflare R2, Backblaze B2, MinIO, AWS S3, and Wasabi. You enter the endpoint, bucket, and keys. Keyvault signs each request on this device and uploads only the encrypted vault.'**
  String get cloudSyncHelpS3Body;

  /// No description provided for @cloudSyncHelpOauthTitle.
  ///
  /// In en, this message translates to:
  /// **'Account sign-in'**
  String get cloudSyncHelpOauthTitle;

  /// No description provided for @cloudSyncHelpOauthBody.
  ///
  /// In en, this message translates to:
  /// **'Google Drive and Dropbox ask you to sign in. Keyvault uses PKCE, which keeps the sign-in secret on this device. Tokens are stored encrypted with the vault key, never in plain settings.'**
  String get cloudSyncHelpOauthBody;

  /// No description provided for @cloudSyncHelpIcloudTitle.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive'**
  String get cloudSyncHelpIcloudTitle;

  /// No description provided for @cloudSyncHelpIcloudBody.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive sync works on iPhone, iPad, and Mac. On other systems Keyvault shows that status and leaves the button idle. Nothing is uploaded from this device.'**
  String get cloudSyncHelpIcloudBody;

  /// No description provided for @cloudSyncHelpFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Local folder'**
  String get cloudSyncHelpFolderTitle;

  /// No description provided for @cloudSyncHelpFolderBody.
  ///
  /// In en, this message translates to:
  /// **'A folder on this device, a card, or a folder another app already syncs. Keyvault writes the same encrypted vault and uses the same merge rules as the cloud targets.'**
  String get cloudSyncHelpFolderBody;

  /// No description provided for @cloudProviderGdrive.
  ///
  /// In en, this message translates to:
  /// **'Google Drive'**
  String get cloudProviderGdrive;

  /// No description provided for @cloudProviderOnedrive.
  ///
  /// In en, this message translates to:
  /// **'OneDrive'**
  String get cloudProviderOnedrive;

  /// No description provided for @cloudProviderDropbox.
  ///
  /// In en, this message translates to:
  /// **'Dropbox'**
  String get cloudProviderDropbox;

  /// No description provided for @cloudProviderIcloud.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive'**
  String get cloudProviderIcloud;

  /// No description provided for @cloudProviderWebdav.
  ///
  /// In en, this message translates to:
  /// **'WebDAV'**
  String get cloudProviderWebdav;

  /// No description provided for @cloudProviderS3.
  ///
  /// In en, this message translates to:
  /// **'S3-compatible'**
  String get cloudProviderS3;

  /// No description provided for @cloudProviderFolder.
  ///
  /// In en, this message translates to:
  /// **'Local Folder'**
  String get cloudProviderFolder;

  /// No description provided for @cloudStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get cloudStatusConnected;

  /// No description provided for @cloudStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get cloudStatusSynced;

  /// No description provided for @cloudStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get cloudStatusOffline;

  /// No description provided for @cloudStatusConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get cloudStatusConflict;

  /// No description provided for @cloudStatusNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get cloudStatusNotConfigured;

  /// No description provided for @cloudStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get cloudStatusFailed;

  /// No description provided for @cloudFolderPermission.
  ///
  /// In en, this message translates to:
  /// **'Folder access was revoked. Choose the folder again.'**
  String get cloudFolderPermission;

  /// No description provided for @cloudAppleOnly.
  ///
  /// In en, this message translates to:
  /// **'iOS and macOS only'**
  String get cloudAppleOnly;

  /// No description provided for @cloudChooseProvider.
  ///
  /// In en, this message translates to:
  /// **'Choose a sync target'**
  String get cloudChooseProvider;

  /// No description provided for @cloudSetup.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get cloudSetup;

  /// No description provided for @cloudDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get cloudDisconnect;

  /// No description provided for @cloudTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get cloudTestConnection;

  /// No description provided for @cloudServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get cloudServerUrl;

  /// No description provided for @cloudUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get cloudUsername;

  /// No description provided for @cloudPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get cloudPassword;

  /// No description provided for @cloudRemoteFolder.
  ///
  /// In en, this message translates to:
  /// **'Remote folder'**
  String get cloudRemoteFolder;

  /// No description provided for @cloudHttpWarning.
  ///
  /// In en, this message translates to:
  /// **'This address uses http. The sealed vault can be seen on the network. Continue only if you trust that network.'**
  String get cloudHttpWarning;

  /// No description provided for @cloudAllowHttp.
  ///
  /// In en, this message translates to:
  /// **'Allow http for this server'**
  String get cloudAllowHttp;

  /// No description provided for @cloudEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get cloudEndpoint;

  /// No description provided for @cloudRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get cloudRegion;

  /// No description provided for @cloudBucket.
  ///
  /// In en, this message translates to:
  /// **'Bucket'**
  String get cloudBucket;

  /// No description provided for @cloudPrefix.
  ///
  /// In en, this message translates to:
  /// **'Path prefix'**
  String get cloudPrefix;

  /// No description provided for @cloudAccessKey.
  ///
  /// In en, this message translates to:
  /// **'Access key'**
  String get cloudAccessKey;

  /// No description provided for @cloudSecretKey.
  ///
  /// In en, this message translates to:
  /// **'Secret key'**
  String get cloudSecretKey;

  /// No description provided for @cloudClientId.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get cloudClientId;

  /// No description provided for @cloudRedirectUri.
  ///
  /// In en, this message translates to:
  /// **'Redirect URI'**
  String get cloudRedirectUri;

  /// No description provided for @cloudAuthCode.
  ///
  /// In en, this message translates to:
  /// **'Authorization code'**
  String get cloudAuthCode;

  /// No description provided for @cloudOpenSignIn.
  ///
  /// In en, this message translates to:
  /// **'Create sign-in link'**
  String get cloudOpenSignIn;

  /// No description provided for @cloudFinishSignIn.
  ///
  /// In en, this message translates to:
  /// **'Finish sign-in'**
  String get cloudFinishSignIn;

  /// No description provided for @cloudSignInLink.
  ///
  /// In en, this message translates to:
  /// **'Sign-in link'**
  String get cloudSignInLink;

  /// No description provided for @cloudAutoSyncUnlockSave.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync on unlock and save'**
  String get cloudAutoSyncUnlockSave;

  /// No description provided for @cloudNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get cloudNeverSynced;

  /// No description provided for @cloudConflictBanner.
  ///
  /// In en, this message translates to:
  /// **'{count} conflict copies were kept so nothing was lost.'**
  String cloudConflictBanner(int count);

  /// No description provided for @cloudConnectionOk.
  ///
  /// In en, this message translates to:
  /// **'Connection succeeded'**
  String get cloudConnectionOk;

  /// No description provided for @cloudConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get cloudConnectionFailed;

  /// No description provided for @cloudBearerToken.
  ///
  /// In en, this message translates to:
  /// **'Bearer token'**
  String get cloudBearerToken;

  /// No description provided for @cloudIcloudUnavailable.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive is available on iPhone, iPad, and Mac.'**
  String get cloudIcloudUnavailable;

  /// No description provided for @cloudFileSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud File Sync (Google Drive or Device)'**
  String get cloudFileSyncTitle;

  /// No description provided for @cloudFileSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a file in Drive or on this device. No account setup.'**
  String get cloudFileSyncSubtitle;

  /// No description provided for @cloudFileSyncHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud File Sync'**
  String get cloudFileSyncHelpTitle;

  /// No description provided for @cloudFileSyncHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Create or open one encrypted vault file with the system picker. Google Drive and device folders both work. Keyvault never sees the other files in that account.'**
  String get cloudFileSyncHelpBody;

  /// No description provided for @cloudFileCreate.
  ///
  /// In en, this message translates to:
  /// **'Create synced vault file'**
  String get cloudFileCreate;

  /// No description provided for @cloudFileOpen.
  ///
  /// In en, this message translates to:
  /// **'Open existing vault file'**
  String get cloudFileOpen;

  /// No description provided for @cloudSignInGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get cloudSignInGoogle;

  /// No description provided for @cloudSignInMicrosoft.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Microsoft'**
  String get cloudSignInMicrosoft;

  /// No description provided for @cloudSignInDropbox.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Dropbox'**
  String get cloudSignInDropbox;

  /// No description provided for @cloudSignOut.
  ///
  /// In en, this message translates to:
  /// **'Disconnect / Sign out'**
  String get cloudSignOut;

  /// No description provided for @cloudSignInUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Direct account sign-in is not enabled in this build yet.'**
  String get cloudSignInUnavailable;

  /// No description provided for @cloudSignInUseFileSync.
  ///
  /// In en, this message translates to:
  /// **'Use Cloud File Sync above to sync with Google Drive right away.'**
  String get cloudSignInUseFileSync;

  /// No description provided for @cloudAdvancedSelfHosted.
  ///
  /// In en, this message translates to:
  /// **'Advanced (Self-hosted)'**
  String get cloudAdvancedSelfHosted;

  /// No description provided for @desktopSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get desktopSettingsTitle;

  /// No description provided for @desktopSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Window, idle lock, clipboard, and tray'**
  String get desktopSettingsSubtitle;

  /// No description provided for @desktopSettingsHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get desktopSettingsHelpTitle;

  /// No description provided for @desktopSettingsHelpBody.
  ///
  /// In en, this message translates to:
  /// **'These options apply to the Windows, macOS, and Linux app. Auto-lock still uses the idle timer in Security. Clipboard auto-clear still uses the timer in Security. Close-to-tray hides the window when a system tray is available. On a headless Linux session the window simply closes.'**
  String get desktopSettingsHelpBody;

  /// No description provided for @desktopAutoLockHelp.
  ///
  /// In en, this message translates to:
  /// **'Uses the Auto-lock timer from Security. The vault locks after that idle time.'**
  String get desktopAutoLockHelp;

  /// No description provided for @desktopClipboardHelp.
  ///
  /// In en, this message translates to:
  /// **'Uses the clipboard clear timer from Security. A copied password is removed after that time.'**
  String get desktopClipboardHelp;

  /// No description provided for @desktopCloseToTray.
  ///
  /// In en, this message translates to:
  /// **'Close to tray'**
  String get desktopCloseToTray;

  /// No description provided for @desktopCloseToTrayHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep Keyvault running in the tray when you close the window. If this computer has no tray, closing the window quits.'**
  String get desktopCloseToTrayHelp;

  /// No description provided for @browserExtensionTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser Extension'**
  String get browserExtensionTitle;

  /// No description provided for @browserExtensionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fill logins from this unlocked desktop vault'**
  String get browserExtensionSubtitle;

  /// No description provided for @browserExtensionHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Browser Extension'**
  String get browserExtensionHelpTitle;

  /// No description provided for @browserExtensionHelpBody.
  ///
  /// In en, this message translates to:
  /// **'The extension never stores your master password or vault. It asks the unlocked Keyvault desktop app for matching logins. If the vault is locked, the extension shows Locked and receives no secrets. Install browser integration writes the native messaging files for Chrome, Chromium, Edge, Brave, and Firefox. Then add the Keyvault extension in the browser.'**
  String get browserExtensionHelpBody;

  /// No description provided for @browserExtensionConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get browserExtensionConnected;

  /// No description provided for @browserExtensionLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get browserExtensionLocked;

  /// No description provided for @browserExtensionInstalled.
  ///
  /// In en, this message translates to:
  /// **'Browser integration is installed for this user.'**
  String get browserExtensionInstalled;

  /// No description provided for @browserExtensionNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Browser integration is not installed yet.'**
  String get browserExtensionNotInstalled;

  /// No description provided for @browserExtensionPairing.
  ///
  /// In en, this message translates to:
  /// **'Allow browser pairing'**
  String get browserExtensionPairing;

  /// No description provided for @browserExtensionPairingHelp.
  ///
  /// In en, this message translates to:
  /// **'When this is off, the extension is treated as locked and receives no secrets.'**
  String get browserExtensionPairingHelp;

  /// No description provided for @browserExtensionInstall.
  ///
  /// In en, this message translates to:
  /// **'Install browser integration'**
  String get browserExtensionInstall;

  /// No description provided for @browserExtensionInstallDone.
  ///
  /// In en, this message translates to:
  /// **'Native messaging manifests were written for this user.'**
  String get browserExtensionInstallDone;

  /// No description provided for @browserExtensionInstallMissingHost.
  ///
  /// In en, this message translates to:
  /// **'The keyvault-nmh helper was not found next to the app.'**
  String get browserExtensionInstallMissingHost;

  /// No description provided for @vaultSwitcher.
  ///
  /// In en, this message translates to:
  /// **'Vaults'**
  String get vaultSwitcher;

  /// No description provided for @vaultSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep separate vaults, like Personal and Work.'**
  String get vaultSettingsSubtitle;

  /// No description provided for @vaultScreenHelp.
  ///
  /// In en, this message translates to:
  /// **'Each vault is a separate locked collection with its own password.'**
  String get vaultScreenHelp;

  /// No description provided for @vaultRename.
  ///
  /// In en, this message translates to:
  /// **'Rename vault'**
  String get vaultRename;

  /// No description provided for @helpVaultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Vaults'**
  String get helpVaultsTitle;

  /// No description provided for @helpVaultsBody.
  ///
  /// In en, this message translates to:
  /// **'A vault is a separate locked collection, such as Personal or Work. Each vault has its own password. Open Vaults to switch or add one.'**
  String get helpVaultsBody;

  /// No description provided for @vaultPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get vaultPersonal;

  /// No description provided for @vaultNew.
  ///
  /// In en, this message translates to:
  /// **'New vault'**
  String get vaultNew;

  /// No description provided for @vaultAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a vault'**
  String get vaultAdd;

  /// No description provided for @vaultManage.
  ///
  /// In en, this message translates to:
  /// **'Manage vaults'**
  String get vaultManage;

  /// No description provided for @vaultName.
  ///
  /// In en, this message translates to:
  /// **'Vault name'**
  String get vaultName;

  /// No description provided for @vaultCreate.
  ///
  /// In en, this message translates to:
  /// **'Create vault'**
  String get vaultCreate;

  /// No description provided for @vaultDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete vault'**
  String get vaultDelete;

  /// No description provided for @vaultDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}? This cannot be undone.'**
  String vaultDeleteConfirm(String name);

  /// No description provided for @vaultItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String vaultItemCount(int count);

  /// No description provided for @vaultIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Vault ID'**
  String get vaultIdLabel;

  /// No description provided for @categorySsh.
  ///
  /// In en, this message translates to:
  /// **'SSH Key'**
  String get categorySsh;

  /// No description provided for @categoryApi.
  ///
  /// In en, this message translates to:
  /// **'API Token'**
  String get categoryApi;

  /// No description provided for @sshComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get sshComment;

  /// No description provided for @sshPublicKey.
  ///
  /// In en, this message translates to:
  /// **'Public key'**
  String get sshPublicKey;

  /// No description provided for @sshPrivateKey.
  ///
  /// In en, this message translates to:
  /// **'Private key'**
  String get sshPrivateKey;

  /// No description provided for @sshFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint'**
  String get sshFingerprint;

  /// No description provided for @sshGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate Ed25519 key'**
  String get sshGenerate;

  /// No description provided for @sshCopyPublic.
  ///
  /// In en, this message translates to:
  /// **'Copy public key'**
  String get sshCopyPublic;

  /// No description provided for @sshCopyFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Copy fingerprint'**
  String get sshCopyFingerprint;

  /// No description provided for @sshCopyPrivate.
  ///
  /// In en, this message translates to:
  /// **'Copy private key'**
  String get sshCopyPrivate;

  /// No description provided for @apiProvider.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get apiProvider;

  /// No description provided for @apiToken.
  ///
  /// In en, this message translates to:
  /// **'Token'**
  String get apiToken;

  /// No description provided for @apiScopes.
  ///
  /// In en, this message translates to:
  /// **'Scopes'**
  String get apiScopes;

  /// No description provided for @apiEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Environment'**
  String get apiEnvironment;

  /// No description provided for @customFields.
  ///
  /// In en, this message translates to:
  /// **'Custom fields'**
  String get customFields;

  /// No description provided for @customFieldAdd.
  ///
  /// In en, this message translates to:
  /// **'Add custom field'**
  String get customFieldAdd;

  /// No description provided for @customFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get customFieldLabel;

  /// No description provided for @customFieldValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get customFieldValue;

  /// No description provided for @customFieldText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get customFieldText;

  /// No description provided for @customFieldHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get customFieldHidden;

  /// No description provided for @customFieldUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get customFieldUrl;

  /// No description provided for @customFieldDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get customFieldDate;

  /// No description provided for @customFieldTotp.
  ///
  /// In en, this message translates to:
  /// **'One-time code'**
  String get customFieldTotp;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @reveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get reveal;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @filterWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get filterWeak;

  /// No description provided for @filterReused.
  ///
  /// In en, this message translates to:
  /// **'Reused'**
  String get filterReused;

  /// No description provided for @filterExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get filterExpiring;

  /// No description provided for @filterHas2fa.
  ///
  /// In en, this message translates to:
  /// **'Has 2FA'**
  String get filterHas2fa;

  /// No description provided for @filterAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get filterAttachments;

  /// No description provided for @bulkSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get bulkSelect;

  /// No description provided for @bulkSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String bulkSelected(int count);

  /// No description provided for @bulkAddTag.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get bulkAddTag;

  /// No description provided for @bulkMoveShort.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get bulkMoveShort;

  /// No description provided for @bulkTagShort.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get bulkTagShort;

  /// No description provided for @bulkDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} items?'**
  String bulkDeleteConfirm(int count);

  /// No description provided for @moveToVault.
  ///
  /// In en, this message translates to:
  /// **'Move to vault'**
  String get moveToVault;

  /// No description provided for @copyToVault.
  ///
  /// In en, this message translates to:
  /// **'Copy to vault'**
  String get copyToVault;

  /// No description provided for @emergencyKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency Kit'**
  String get emergencyKitTitle;

  /// No description provided for @emergencyKitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Printable offline recovery sheet'**
  String get emergencyKitSubtitle;

  /// No description provided for @emergencyKitUnlock.
  ///
  /// In en, this message translates to:
  /// **'Enter the master password to preview the Emergency Kit.'**
  String get emergencyKitUnlock;

  /// No description provided for @emergencyKitPasswordBlank.
  ///
  /// In en, this message translates to:
  /// **'Master password: write it here by hand. It is never printed.'**
  String get emergencyKitPasswordBlank;

  /// No description provided for @emergencyKitInstructions.
  ///
  /// In en, this message translates to:
  /// **'Keep this sheet offline. Restore the vault file, then enter the master password you wrote down. If you forget it, use the recovery key.'**
  String get emergencyKitInstructions;

  /// No description provided for @emergencyKitSave.
  ///
  /// In en, this message translates to:
  /// **'Save PDF'**
  String get emergencyKitSave;

  /// No description provided for @helpEmergencyKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency Kit'**
  String get helpEmergencyKitTitle;

  /// No description provided for @helpEmergencyKitBody.
  ///
  /// In en, this message translates to:
  /// **'The Emergency Kit is a printable sheet with the vault name, vault ID, and creation date. It never prints the master password. Write the password by hand and store the sheet offline, away from the vault file. Generation stays on this device and makes no network calls.'**
  String get helpEmergencyKitBody;

  /// No description provided for @recentlyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recently deleted'**
  String get recentlyDeleted;

  /// No description provided for @recentlyDeletedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in Recently deleted.'**
  String get recentlyDeletedEmpty;

  /// No description provided for @recentlyDeletedHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently deleted'**
  String get recentlyDeletedHelpTitle;

  /// No description provided for @recentlyDeletedHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Deleted items stay here for 30 days. Restore brings an item back. Delete permanently or Empty trash removes it for good. After 30 days, items are removed automatically.'**
  String get recentlyDeletedHelpBody;

  /// No description provided for @daysRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} days left'**
  String daysRemaining(int count);

  /// No description provided for @restoreItem.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreItem;

  /// No description provided for @deletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deletePermanently;

  /// No description provided for @emptyTrash.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get emptyTrash;

  /// No description provided for @emptyTrashConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete everything in Recently deleted?'**
  String get emptyTrashConfirm;

  /// No description provided for @deletePermanentlyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete this item? This cannot be undone.'**
  String get deletePermanentlyConfirm;

  /// No description provided for @scanQrCode.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scanQrCode;

  /// No description provided for @scanTotpHelp.
  ///
  /// In en, this message translates to:
  /// **'Scan a two-factor setup QR code. Keyvault fills the TOTP secret, and the title or username if they are empty.'**
  String get scanTotpHelp;

  /// No description provided for @totpQrInvalid.
  ///
  /// In en, this message translates to:
  /// **'That QR code is not a valid 2FA setup code.'**
  String get totpQrInvalid;

  /// No description provided for @totpScanUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The camera could not scan a QR code on this device.'**
  String get totpScanUnavailable;

  /// No description provided for @totpScanPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission is needed to scan a 2FA setup code. Allow camera access, then try again.'**
  String get totpScanPermissionDenied;

  /// No description provided for @totpScanHint.
  ///
  /// In en, this message translates to:
  /// **'Align the 2FA QR code inside the frame'**
  String get totpScanHint;

  /// No description provided for @toggleFlashlight.
  ///
  /// In en, this message translates to:
  /// **'Toggle flashlight'**
  String get toggleFlashlight;

  /// No description provided for @categoryWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get categoryWifi;

  /// No description provided for @wifiSsid.
  ///
  /// In en, this message translates to:
  /// **'Network name'**
  String get wifiSsid;

  /// No description provided for @wifiSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get wifiSecurity;

  /// No description provided for @wifiSecurityWpa2.
  ///
  /// In en, this message translates to:
  /// **'WPA2/WPA3'**
  String get wifiSecurityWpa2;

  /// No description provided for @wifiSecurityWpa.
  ///
  /// In en, this message translates to:
  /// **'WPA'**
  String get wifiSecurityWpa;

  /// No description provided for @wifiSecurityWep.
  ///
  /// In en, this message translates to:
  /// **'WEP'**
  String get wifiSecurityWep;

  /// No description provided for @wifiSecurityOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get wifiSecurityOpen;

  /// No description provided for @wifiHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden network'**
  String get wifiHidden;

  /// No description provided for @wifiHiddenYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get wifiHiddenYes;

  /// No description provided for @wifiHiddenNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get wifiHiddenNo;

  /// No description provided for @wifiHiddenHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn this on if the network does not broadcast its name.'**
  String get wifiHiddenHelp;

  /// No description provided for @shareViaQr.
  ///
  /// In en, this message translates to:
  /// **'Share via QR'**
  String get shareViaQr;

  /// No description provided for @wifiQrCaption.
  ///
  /// In en, this message translates to:
  /// **'Scan this code to join {ssid}.'**
  String wifiQrCaption(String ssid);

  /// No description provided for @wifiQrHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Wi-Fi'**
  String get wifiQrHelpTitle;

  /// No description provided for @wifiQrHelpBody.
  ///
  /// In en, this message translates to:
  /// **'The QR code contains the network name, password, and security type. Anyone who scans it can join the network.'**
  String get wifiQrHelpBody;

  /// No description provided for @auditDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get auditDuplicates;

  /// No description provided for @duplicatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate finder'**
  String get duplicatesTitle;

  /// No description provided for @duplicatesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No duplicate logins.'**
  String get duplicatesEmpty;

  /// No description provided for @duplicatesHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get duplicatesHelpTitle;

  /// No description provided for @duplicatesHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Logins with the same website and username are grouped here. Merge keeps the most complete copy and moves the extra copy to Recently deleted.'**
  String get duplicatesHelpBody;

  /// No description provided for @mergeDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get mergeDuplicates;

  /// No description provided for @moveToTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get moveToTrash;

  /// No description provided for @duplicateGroupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{host} · {username}'**
  String duplicateGroupSubtitle(String host, String username);

  /// No description provided for @syncConflictsHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync conflicts'**
  String get syncConflictsHelpTitle;

  /// No description provided for @syncConflictsHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When the same item changed on two devices, both versions are kept. Compare them and keep this device, the synced version, or both.'**
  String get syncConflictsHelpBody;

  /// No description provided for @conflictReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Conflict review'**
  String get conflictReviewTitle;

  /// No description provided for @conflictReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sync conflicts.'**
  String get conflictReviewEmpty;

  /// No description provided for @keepThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Keep this device'**
  String get keepThisDevice;

  /// No description provided for @keepSyncedVersion.
  ///
  /// In en, this message translates to:
  /// **'Keep synced version'**
  String get keepSyncedVersion;

  /// No description provided for @keepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get keepBoth;

  /// No description provided for @syncedVersion.
  ///
  /// In en, this message translates to:
  /// **'Synced version'**
  String get syncedVersion;

  /// No description provided for @conflictField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get conflictField;

  /// No description provided for @autofillInline.
  ///
  /// In en, this message translates to:
  /// **'Inline keyboard suggestions'**
  String get autofillInline;

  /// No description provided for @autofillInlineHelp.
  ///
  /// In en, this message translates to:
  /// **'Show Keyvault chips above the keyboard on Android 11 and later.'**
  String get autofillInlineHelp;

  /// No description provided for @autofillInlineHelpBody.
  ///
  /// In en, this message translates to:
  /// **'On Android 11 and later, Keyvault can offer a chip above the keyboard. If the keyboard cannot show chips, Android falls back to the usual dropdown. Secrets still appear only after you unlock.'**
  String get autofillInlineHelpBody;

  /// No description provided for @autofillCards.
  ///
  /// In en, this message translates to:
  /// **'Fill credit cards'**
  String get autofillCards;

  /// No description provided for @autofillCardsHelp.
  ///
  /// In en, this message translates to:
  /// **'Offer saved cards on payment forms.'**
  String get autofillCardsHelp;

  /// No description provided for @autofillCardsHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When a form asks for a card number, expiry, or security code, Keyvault can offer cards from the unlocked vault. You unlock first. Card numbers are never placed in the first suggestion.'**
  String get autofillCardsHelpBody;

  /// No description provided for @autofillIdentity.
  ///
  /// In en, this message translates to:
  /// **'Fill identity details'**
  String get autofillIdentity;

  /// No description provided for @autofillIdentityHelp.
  ///
  /// In en, this message translates to:
  /// **'Offer saved names, addresses, phones, and emails.'**
  String get autofillIdentityHelp;

  /// No description provided for @autofillIdentityHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When a form asks for a name, postal address, phone, or email, Keyvault can offer identity items from the unlocked vault. You unlock first.'**
  String get autofillIdentityHelpBody;

  /// No description provided for @autofillSavePrompt.
  ///
  /// In en, this message translates to:
  /// **'Ask to save new logins'**
  String get autofillSavePrompt;

  /// No description provided for @autofillSavePromptHelp.
  ///
  /// In en, this message translates to:
  /// **'After a sign-in, offer to save or update the item.'**
  String get autofillSavePromptHelp;

  /// No description provided for @autofillSavePromptHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When Android sees a new password, card, or identity, Keyvault can ask to save it. If the vault is locked, you unlock first. An existing login with the same username is updated instead of duplicated.'**
  String get autofillSavePromptHelpBody;

  /// No description provided for @fillTotpAutomaticallyHelpBody.
  ///
  /// In en, this message translates to:
  /// **'When this is on and a form has a one-time code field, Keyvault fills the current code after you unlock. The code is never placed in the first suggestion.'**
  String get fillTotpAutomaticallyHelpBody;

  /// No description provided for @importSamsung.
  ///
  /// In en, this message translates to:
  /// **'Samsung Pass'**
  String get importSamsung;

  /// No description provided for @importSamsungHelp.
  ///
  /// In en, this message translates to:
  /// **'CSV, including tab-separated and Korean headers'**
  String get importSamsungHelp;

  /// No description provided for @importAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Detected format'**
  String get importAutoDetect;

  /// No description provided for @importOverrideFormat.
  ///
  /// In en, this message translates to:
  /// **'Choose a different format'**
  String get importOverrideFormat;

  /// No description provided for @importLogins.
  ///
  /// In en, this message translates to:
  /// **'Logins'**
  String get importLogins;

  /// No description provided for @importCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get importCards;

  /// No description provided for @importIdentities.
  ///
  /// In en, this message translates to:
  /// **'Identities'**
  String get importIdentities;

  /// No description provided for @importNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get importNotes;

  /// No description provided for @importKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get importKeepBoth;

  /// No description provided for @importReplaceDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Replace matching items'**
  String get importReplaceDuplicates;

  /// No description provided for @importPickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose an export file'**
  String get importPickFile;

  /// No description provided for @importPickFileHelp.
  ///
  /// In en, this message translates to:
  /// **'Keyvault detects Chrome, Samsung Pass, Bitwarden, or 1Password. You can override the format.'**
  String get importPickFileHelp;

  /// No description provided for @backupKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup and Emergency Kit'**
  String get backupKitTitle;

  /// No description provided for @backupKitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted archive, restore, and printable recovery sheet'**
  String get backupKitSubtitle;

  /// No description provided for @kvbackupExport.
  ///
  /// In en, this message translates to:
  /// **'Export encrypted .kvbackup'**
  String get kvbackupExport;

  /// No description provided for @kvbackupExportHelp.
  ///
  /// In en, this message translates to:
  /// **'Wrap the vault and attachments with a backup password. The file is never plaintext.'**
  String get kvbackupExportHelp;

  /// No description provided for @kvbackupPassword.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get kvbackupPassword;

  /// No description provided for @kvbackupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm backup password'**
  String get kvbackupConfirm;

  /// No description provided for @kvbackupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from .kvbackup'**
  String get kvbackupRestore;

  /// No description provided for @kvbackupRestoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose a .kvbackup file, enter the backup password, then the vault master password.'**
  String get kvbackupRestoreHelp;

  /// No description provided for @kvbackupWarning.
  ///
  /// In en, this message translates to:
  /// **'A .kvbackup file is encrypted. Keep the backup password offline. Keyvault never writes a plaintext archive.'**
  String get kvbackupWarning;

  /// No description provided for @kvbackupHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup'**
  String get kvbackupHelpTitle;

  /// No description provided for @kvbackupHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Export writes a password-protected .kvbackup archive using Argon2id and XChaCha20-Poly1305. Restore asks for the backup password first, then the master password of the vault inside. A wrong password leaves the current vault untouched.'**
  String get kvbackupHelpBody;

  /// No description provided for @emergencyKitShare.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get emergencyKitShare;

  /// No description provided for @emergencyKitSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get emergencyKitSync;

  /// No description provided for @helpBackupKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup and Emergency Kit'**
  String get helpBackupKitTitle;

  /// No description provided for @helpBackupKitBody.
  ///
  /// In en, this message translates to:
  /// **'Use this screen to export or restore a password-protected .kvbackup archive and to print an Emergency Kit. The kit lists the vault name, sync location, and recovery steps. It never prints the master password or recovery key.'**
  String get helpBackupKitBody;

  /// No description provided for @swipeActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Swipe actions'**
  String get swipeActionsTitle;

  /// No description provided for @swipeRightAction.
  ///
  /// In en, this message translates to:
  /// **'Swipe right'**
  String get swipeRightAction;

  /// No description provided for @swipeLeftAction.
  ///
  /// In en, this message translates to:
  /// **'Swipe left'**
  String get swipeLeftAction;

  /// No description provided for @swipeActionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get swipeActionOff;

  /// No description provided for @helpSwipeActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Swipe actions'**
  String get helpSwipeActionsTitle;

  /// No description provided for @helpSwipeActionsBody.
  ///
  /// In en, this message translates to:
  /// **'Choose what a vault row does when you slide it right or left. Slide past the mark and release to run the action. Off turns that direction off. If an item has no password, username, or one-time code, that copy action stays unavailable for the row.'**
  String get helpSwipeActionsBody;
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
