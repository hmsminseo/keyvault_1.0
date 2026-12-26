// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get welcomeBody =>
      'Your vault stays on this device. Start a new one, or bring back an encrypted backup.';

  @override
  String get welcomeLocal => 'Stays on this device';

  @override
  String get welcomeEncrypt => 'Strong encryption';

  @override
  String get welcomePrivate => 'No tracking';

  @override
  String get welcomeNew => 'I\'m new';

  @override
  String get welcomeExisting => 'I already have a vault';

  @override
  String get restoreTitle => 'Restore a vault';

  @override
  String get restoreFile => 'Restore from encrypted backup file';

  @override
  String get restoreFileHelp =>
      'Choose a backup exported by this app, then enter that backup\'s master password.';

  @override
  String get restoreDrive => 'Google Drive';

  @override
  String get restoreWifi => 'Wi-Fi from another device';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get restorePassword => 'Restore';

  @override
  String get restoreButton => 'Restore';

  @override
  String get createVaultTitle => 'Create a vault';

  @override
  String get createVaultBody =>
      'The vault stays on this device. The master password is never stored and never sent anywhere.';

  @override
  String get masterPassword => 'Master password';

  @override
  String get confirmPassword => 'Confirm master password';

  @override
  String get passwordsDoNotMatch => 'The passwords do not match.';

  @override
  String passwordTooShort(int min) {
    return 'Use at least $min characters.';
  }

  @override
  String get createVaultButton => 'Create vault';

  @override
  String get strengthEmpty => 'Enter a password';

  @override
  String get strengthWeak => 'Weak';

  @override
  String get strengthFair => 'Fair';

  @override
  String get strengthGood => 'Good';

  @override
  String get strengthStrong => 'Strong';

  @override
  String get unlockTitle => 'Unlock';

  @override
  String get unlockBody => 'Enter the master password for this vault.';

  @override
  String get unlockButton => 'Unlock';

  @override
  String get biometricUnlock => 'Unlock with biometrics';

  @override
  String get wrongPassword => 'That master password is not correct.';

  @override
  String lockedOut(int seconds) {
    return 'Try again in $seconds seconds.';
  }

  @override
  String get damagedVault => 'This vault file is damaged.';

  @override
  String get tamperedVault => 'This vault file failed its integrity check.';

  @override
  String get unsupportedVersion => 'This vault was written by a newer version.';

  @override
  String get genericError => 'That action could not be completed.';

  @override
  String get logins => 'Logins';

  @override
  String get generator => 'Generator';

  @override
  String get settings => 'Settings';

  @override
  String get searchLabel => 'Search';

  @override
  String get searchHint => 'Title, username, password, URL, or notes';

  @override
  String get noLogins => 'No logins yet';

  @override
  String get noMatches => 'No matching logins';

  @override
  String get addLogin => 'Add login';

  @override
  String get editLogin => 'Edit login';

  @override
  String get deleteLogin => 'Delete';

  @override
  String get deleteTitle => 'Delete this login?';

  @override
  String get deleteBody =>
      'The login is hidden immediately. A tombstone is kept so a future sync can tell your other devices.';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get fieldTitle => 'Title';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get url => 'URL';

  @override
  String get notes => 'Notes';

  @override
  String get totpSecret => 'TOTP secret';

  @override
  String get showPassword => 'Show password';

  @override
  String get showField => 'Show';

  @override
  String get hideField => 'Hide';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get copyUsername => 'Copy username';

  @override
  String get copyPassword => 'Copy password';

  @override
  String get copied => 'Copied, clears in 30s';

  @override
  String get totpCode => 'Authentication code';

  @override
  String totpRemaining(int seconds) {
    return '$seconds seconds remaining';
  }

  @override
  String get passwordMode => 'Password';

  @override
  String get passphraseMode => 'Passphrase';

  @override
  String get lengthLabel => 'Length';

  @override
  String get wordCount => 'Words';

  @override
  String get lowercase => 'Lowercase';

  @override
  String get uppercase => 'Uppercase';

  @override
  String get digits => 'Digits';

  @override
  String get symbols => 'Symbols';

  @override
  String get excludeAmbiguous => 'Exclude ambiguous characters';

  @override
  String get separator => 'Separator';

  @override
  String get generate => 'Generate';

  @override
  String get generatePassword => 'Generate password';

  @override
  String get generatorOptions => 'Generator options';

  @override
  String get hideGeneratorOptions => 'Hide generator options';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get generatorNeedsSet => 'Choose at least one character set.';

  @override
  String get generatedValue => 'Generated value';

  @override
  String get useInNewLogin => 'Use in a new login';

  @override
  String get autoLock => 'Auto-lock';

  @override
  String get autoLockHelp =>
      'Lock after this much idle time. Leaving the app always locks it.';

  @override
  String get seconds30 => '30 seconds';

  @override
  String get minute1 => '1 minute';

  @override
  String get minutes5 => '5 minutes';

  @override
  String get minutes15 => '15 minutes';

  @override
  String get minutes30 => '30 minutes';

  @override
  String get hour1 => '1 hour';

  @override
  String get biometric => 'Biometric unlock';

  @override
  String get biometricHelp =>
      'Off by default. The master password always works.';

  @override
  String get biometricUnavailable =>
      'Biometrics are not available on this device.';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageKorean => 'Korean';

  @override
  String get changeMasterPassword => 'Change master password';

  @override
  String get newMasterPassword => 'New master password';

  @override
  String get exportBackup => 'Export encrypted backup';

  @override
  String get importBackup => 'Import encrypted backup';

  @override
  String get importConfirm => 'Import';

  @override
  String get replace => 'Replace';

  @override
  String get lockNow => 'Lock now';

  @override
  String get sectionSecurity => 'Security';

  @override
  String get sectionVault => 'Vault';

  @override
  String get sectionGeneral => 'General';

  @override
  String get titleRequired => 'Enter a title.';

  @override
  String get totpInvalid => 'That TOTP secret is not valid.';

  @override
  String get back => 'Back';

  @override
  String biometricReason(String appName) {
    return 'Confirm it is you to unlock $appName.';
  }

  @override
  String get loginDetails => 'Login details';

  @override
  String get working => 'Working';

  @override
  String get hasTotp => 'Has a one-time code';

  @override
  String get allItems => 'All Items';

  @override
  String get browse => 'Browse';

  @override
  String get audit => 'Audit';

  @override
  String get addItem => 'Add item';

  @override
  String get categories => 'Categories';

  @override
  String get tags => 'Tags';

  @override
  String get categoryLogin => 'Login';

  @override
  String get categoryCard => 'Credit Card';

  @override
  String get categoryIdentity => 'Identity';

  @override
  String get categoryNote => 'Note';

  @override
  String get categoryPassword => 'Password';

  @override
  String get categoryMore => 'More';

  @override
  String get sort => 'Sort';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortRecent => 'Recently changed';

  @override
  String get favoritesFirst => 'Show favorites first';

  @override
  String get favorite => 'Favorite';

  @override
  String get sectionPasswords => 'Passwords';

  @override
  String get sectionWebsites => 'Websites';

  @override
  String get auditWeak => 'Weak';

  @override
  String get auditIdentical => 'Identical';

  @override
  String get auditOld => 'Expired/Old';

  @override
  String get auditCompromised => 'Compromised';

  @override
  String get auditBreached => 'Breached';

  @override
  String get auditTotp => '2FA Supported';

  @override
  String get auditExcluded => 'Excluded Passwords';

  @override
  String get checkOnlineSoon => 'Check online (coming soon)';

  @override
  String get passwordGenerator => 'Password Generator';

  @override
  String get settingsVaults => 'Vaults';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsAutofill => 'Autofill';

  @override
  String get settingsAdvanced => 'Advanced';

  @override
  String get settingsHelp => 'Help';

  @override
  String get settingsAbout => 'About';

  @override
  String get autofillLater =>
      'Autofill arrives in a later version. This build does not use the network.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBody =>
      'The vault stays on this device. The master password is never stored.';

  @override
  String get helpBody =>
      'Items are encrypted on this device. Weak, reused, and old passwords are checked offline. Compromised-password and breach checks need a network service and are not in this version.';

  @override
  String get theme => 'Theme';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSystem => 'System';

  @override
  String get themeGlass => 'Liquid Glass';

  @override
  String get themeGlassHelp =>
      'Frosted surfaces. Uses the Light, Dark, or System choice above.';

  @override
  String get reduceTransparency => 'Reduce transparency';

  @override
  String get reduceTransparencyHelp =>
      'Blur the glass much more (70%) so the background still shows through. List rows skip the blur. High contrast does this too.';

  @override
  String get licencesHeading => 'Licences';

  @override
  String get licencesBody =>
      'Pretendard Regular and Bold are used under the SIL Open Font License 1.1. The EFF large wordlist is CC BY 3.0.';

  @override
  String get auditAge => 'Password age';

  @override
  String get auditAgeHelp => 'Passwords older than this are listed as old.';

  @override
  String auditAgeDays(int days) {
    return '$days days';
  }

  @override
  String get chooseCategory => 'Choose a category';

  @override
  String get noItems => 'No items yet';

  @override
  String get retryBiometric => 'Retry biometric unlock';

  @override
  String get biometricLockout =>
      'Biometric unlock is off after too many attempts. Enter the master password. You can turn it on again in Settings.';

  @override
  String get biometricInvalidated =>
      'Biometrics changed, so unlock is off. Enter the master password. You can turn it on again in Settings.';

  @override
  String get cardHolder => 'Name on card';

  @override
  String get cardNumber => 'Card number';

  @override
  String get cardExpiry => 'Expiry';

  @override
  String get cardCvv => 'Security code';

  @override
  String get noteBody => 'Note';

  @override
  String get firstName => 'First name';

  @override
  String get lastName => 'Last name';

  @override
  String get email => 'Email';

  @override
  String get phone => 'Phone';

  @override
  String get address => 'Address';

  @override
  String get idNumber => 'ID number';

  @override
  String get tagsField => 'Tags';

  @override
  String get tagsHint => 'Separate tags with commas';

  @override
  String get excludeFromAudit => 'Exclude from audit';

  @override
  String get selectItem => 'Select an item';

  @override
  String get chooseSetting => 'Choose a setting';

  @override
  String get details => 'Details';

  @override
  String get editItem => 'Edit';

  @override
  String get thisDevice => 'This device';

  @override
  String get moreTypesLater => 'Other item types can be added later.';

  @override
  String get phase2Placeholder => 'Not in this version.';

  @override
  String get unlockSound => 'Unlock sound';

  @override
  String get showItemCounts => 'Show item counts on Browse';

  @override
  String get showSubtitles => 'Show subtitles';

  @override
  String get changeMasterPasswordHelp =>
      'Replace the password that opens this vault.';

  @override
  String get lockAfter => 'Lock after';

  @override
  String get lockImmediately => 'Immediately';

  @override
  String get lockOnLeave => 'Lock when leaving the app';

  @override
  String get autoLockNote =>
      'Biometrics can open the vault after it locks itself. After a restart, the master password is required.';

  @override
  String get displayHeading => 'Display';

  @override
  String get hideSensitive => 'Hide sensitive fields';

  @override
  String get clipboardHeading => 'Clipboard';

  @override
  String get clearClipboard => 'Clear clipboard after';

  @override
  String get seconds15 => '15 seconds';

  @override
  String get clipboardNever => 'Never';

  @override
  String get autofillIntro =>
      'Choose Keyvault in Android\'s autofill settings. Filling stays on this device. A password is used only after you unlock.';

  @override
  String get autofillService => 'Android autofill service';

  @override
  String get autofillServiceHelp =>
      'Let Android offer saved logins in other apps.';

  @override
  String get passkeys => 'Passkeys';

  @override
  String get passkeysHelp => 'Sign in with a passkey stored in this vault.';

  @override
  String get autoCopyTotp => 'Auto-copy one-time codes';

  @override
  String get autoCopyTotpHelp =>
      'After you copy a password, copy the current one-time code 5 seconds later.';

  @override
  String get autoCopyTotpHelpBody =>
      'When this is on and you copy a login password, Keyvault copies the password first so you can paste it. Five seconds later it copies the current one-time code. Opening an item never copies anything. If Android autofill fills a login that has a one-time code, the current code is copied immediately.';

  @override
  String get passwordCopiedTotpSoon =>
      'Password copied — one-time code will copy in 5s';

  @override
  String get copyNow => 'Copy now';

  @override
  String get autofillAccessibility => 'Autofill using accessibility';

  @override
  String get autofillAccessibilityHelp =>
      'Fill logins by reading the screen, without the system autofill service.';

  @override
  String get autofillExactMatch => 'Match exact website address';

  @override
  String get autofillExactMatchHelp =>
      'Offer a login only when the address matches exactly.';

  @override
  String get fillTotpAutomatically => 'Fill one-time codes automatically';

  @override
  String get fillTotpAutomaticallyHelp =>
      'Put the current code into the field when a site asks for it.';

  @override
  String get settingsSync => 'Cloud Sync';

  @override
  String get driveSync => 'Google Drive sync';

  @override
  String get driveSyncHelp =>
      'Keep an encrypted copy of the vault in Google Drive.';

  @override
  String get wifiSync => 'Wi-Fi sync between your devices';

  @override
  String get wifiSyncHelp =>
      'Send the vault to another device on the same Wi-Fi network.';

  @override
  String get driveRestore => 'Restore from Google Drive';

  @override
  String get driveRestoreHelp =>
      'Bring back a vault that was saved in Google Drive.';

  @override
  String get backup => 'Backup';

  @override
  String get backupHelp => 'Create an encrypted backup file.';

  @override
  String get sharingKeys => 'Sharing keys';

  @override
  String get sharingKeysHelp =>
      'Encrypt items with a key you share, to send them safely through any app.';

  @override
  String get checkCompromised => 'Check compromised passwords';

  @override
  String get checkCompromisedHelp =>
      'See if a password has appeared in a known breach.';

  @override
  String get desktopApp => 'Desktop app';

  @override
  String get desktopAppHelp => 'Open this vault on a computer.';

  @override
  String get browserExtension => 'Browser extension';

  @override
  String get browserExtensionHelp => 'Fill logins from a browser.';

  @override
  String get allowScreenshots => 'Allow screenshots';

  @override
  String get eraseEverything => 'Erase everything';

  @override
  String get eraseConfirmTitle => 'Erase everything?';

  @override
  String get eraseConfirmBody =>
      'This deletes the vault on this device. Enter the master password to confirm.';

  @override
  String get erasePassword => 'Master password';

  @override
  String get eraseAction => 'Erase';

  @override
  String get releaseNotes => 'Release notes';

  @override
  String get releaseNotesBody =>
      'Liquid Glass, a heavier frost when transparency is reduced, and this settings layout.';

  @override
  String get openSourceLicences => 'Open source licences';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get privacyPolicyBody =>
      'The vault and these settings stay on this device. Keyvault makes network requests only when you start them. An optional Have I Been Pwned breach check sends the first five characters of a password SHA-1 hash over HTTPS (k-anonymity); Keyvault compares the rest on this device. If you enable optional cloud sync, Keyvault syncs end-to-end encrypted vault data with Google Drive, Dropbox, WebDAV, or S3-compatible storage. Plaintext passwords and analytics are never sent.';

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get termsBody =>
      'This is a local password manager. You keep the master password. There is no account and no recovery service.';

  @override
  String get sharingMineTitle => 'My sharing key';

  @override
  String get sharingFingerprint => 'Fingerprint';

  @override
  String get sharingWords => 'Six words to read aloud';

  @override
  String get sharingExport => 'Export as file';

  @override
  String get sharingAddContact => 'Add a contact';

  @override
  String get sharingScan => 'Scan QR';

  @override
  String get sharingImportFile => 'Open file';

  @override
  String get sharingName => 'Name';

  @override
  String get sharingMarkVerified => 'Mark as verified';

  @override
  String get sharingVerified => 'Verified';

  @override
  String get sharingNotVerified => 'Not verified';

  @override
  String get sharingUnverifiedWarning =>
      'This contact is not verified. Compare the fingerprint in person before you share.';

  @override
  String get sharingCopyWarning =>
      'They keep a copy. You cannot take it back, and later changes are not sent.';

  @override
  String get sharingOmitTotp => 'Leave out the one-time code';

  @override
  String get sharingOmitTotpHelp =>
      'The code changes often, so it stays out of the share.';

  @override
  String get sharingShareItem => 'Share an item';

  @override
  String get sharingImportItem => 'Import a shared item';

  @override
  String get sharingTooBig =>
      'This item is too big for a QR code. Save it as a file.';

  @override
  String get sharingSaveFile => 'Save as file';

  @override
  String get sharingSender => 'Sender';

  @override
  String get sharingUnknownSender => 'Unknown sender';

  @override
  String get sharingAddToVault => 'Add to vault';

  @override
  String get sharingAlreadyImported => 'This share is already in the vault.';

  @override
  String get sharingCompare =>
      'Compare this fingerprint in person before you mark it verified.';

  @override
  String get sharingContacts => 'Contacts';

  @override
  String get sharingChooseItem => 'Choose an item';

  @override
  String get sharingChooseContact => 'Choose a contact';

  @override
  String get sharingCreateShare => 'Create share';

  @override
  String get sharingEmptyKey => 'Scan a QR code or open a key file.';

  @override
  String get sharingEmptyShare => 'Scan a QR code or open a share file.';

  @override
  String get sharingCouldNotRead => 'That file could not be read.';

  @override
  String get sharingNoContacts => 'No contacts yet.';

  @override
  String get sharingNoItems => 'No items to share.';

  @override
  String get sharingConfirmBody =>
      'Confirm it is you before this key or item leaves the vault.';

  @override
  String get sharingExpired =>
      'This share has expired. Ask the sender for a new one.';

  @override
  String get sharingNotYetValid =>
      'This share is dated too far in the future. Check the clock, or ask the sender for a new one.';

  @override
  String get sharingUnverifiedImport =>
      'This sender is not verified. Read these six words together before you import.';

  @override
  String get passwordRepeated =>
      'This password repeats the same characters. Use a longer mix.';

  @override
  String get passwordWeakScore =>
      'This password is too easy to guess. A longer phrase is harder to crack.';

  @override
  String get breachedPassword =>
      'This password has appeared in known breaches. Choose a different one.';

  @override
  String get breachUnavailable =>
      'The breach check could not be reached. Try again, or continue without it.';

  @override
  String get breachOfferTitle => 'Check for known breaches?';

  @override
  String get breachOfferBody =>
      'Keyvault can ask Have I Been Pwned whether this password has appeared in a breach. Only the first five characters of a hash are sent, over HTTPS. Nothing is sent unless you choose Check.';

  @override
  String get breachCheck => 'Check';

  @override
  String get breachNotNow => 'Not now';

  @override
  String get breachResultsTitle => 'Known breaches';

  @override
  String get breachResultsNone =>
      'None of the saved passwords appeared in known breaches.';

  @override
  String breachResultsCount(int count) {
    return '$count saved passwords appeared in known breaches.';
  }

  @override
  String get keystoreTitle => 'Key storage';

  @override
  String get keystoreStrongbox => 'StrongBox';

  @override
  String get keystoreTee => 'Hardware (TEE)';

  @override
  String get keystoreUnknown => 'Not reported by this device';

  @override
  String get keystoreHelp => 'Where this device keeps keys. Read only.';

  @override
  String get tamperTitle => 'This copy of Keyvault may have been changed';

  @override
  String get tamperCert =>
      'The app signature does not match the release build.';

  @override
  String get tamperRoot => 'This device shows signs of root access.';

  @override
  String get done => 'Done';

  @override
  String get tamperDismiss => 'Dismiss';

  @override
  String get autofillSetService => 'Set as autofill service';

  @override
  String get autofillSetServiceHelp =>
      'Opens Android\'s list so you can choose Keyvault.';

  @override
  String get autofillStatusOff => 'Off';

  @override
  String get autofillStatusOn => 'On';

  @override
  String get autofillOnboardingTitle => 'Use Keyvault to fill logins';

  @override
  String get autofillOnboardingBody =>
      'Choose Keyvault in Android\'s autofill settings. Filling stays on this device. A password is used only after you unlock.';

  @override
  String get autofillOnboardingStep =>
      'Settings, then Passwords and accounts, then Autofill service.';

  @override
  String get autofillUnlockTitle => 'Unlock to fill';

  @override
  String get autofillUnlockBody =>
      'Confirm it is you. Nothing from the vault is offered until this succeeds.';

  @override
  String get autofillUseFingerprint => 'Use fingerprint';

  @override
  String get autofillUsePassword => 'Use master password';

  @override
  String get autofillPickTitle => 'Choose a login';

  @override
  String get autofillSaveTitle => 'Save to Keyvault?';

  @override
  String get autofillSaveBody =>
      'Keep this sign-in on this device. Nothing is sent.';

  @override
  String autofillSaveFor(String app) {
    return 'For $app';
  }

  @override
  String get autofillSignerTitle => 'This app\'s signature changed';

  @override
  String get autofillSignerBody =>
      'The app asking to be filled is not the one you linked. Keyvault will not offer that login.';

  @override
  String get autofillDontFill => 'Don\'t fill';

  @override
  String get autofillSuggestion => 'Example Bank';

  @override
  String get autofillUpdateTitle => 'Update password?';

  @override
  String get autofillUpdateBody =>
      'A login for this username is already saved. The password on this device is replaced. Nothing is sent.';

  @override
  String get autofillUpdateAction => 'Update password';

  @override
  String get autofillTrustSignature => 'Trust new signature';

  @override
  String get autofillTrustBody =>
      'Enter the master password to store the new signature. A fingerprint is not enough for this.';

  @override
  String get autofillTrustAction => 'Trust and continue';

  @override
  String get autofillNoMatch => 'No saved login matches this screen.';

  @override
  String get autofillHistory => 'History';

  @override
  String get autoSync => 'Auto sync';

  @override
  String get autoSyncHelp =>
      'Sync after you unlock, when you come back, after a change, and when the app locks.';

  @override
  String get icloudSync => 'iCloud';

  @override
  String get icloudSyncHelp => 'Keep an encrypted copy in iCloud.';

  @override
  String get folderSync => 'Folder sync';

  @override
  String get folderSyncHelp => 'Keep an encrypted copy in a folder you choose.';

  @override
  String get folderChooseTitle => 'Choose a folder';

  @override
  String get folderChooseBody =>
      'Pick a folder on this phone, a card, or a drive. Keyvault creates a Keyvault folder inside it and stores only the encrypted vault and backups there. Another app can sync that folder.';

  @override
  String get folderChooseButton => 'Choose folder';

  @override
  String get folderSampleName => 'Documents / Keyvault';

  @override
  String get folderSubfolderHelp =>
      'Files stay in the Keyvault folder inside the folder you choose.';

  @override
  String get folderVaultSample => 'vault.keyvault · 18 KB';

  @override
  String get restoreVaultMissing =>
      'No encrypted vault was found in that folder or in its Keyvault folder.';

  @override
  String get lastSynced => 'Last synced';

  @override
  String get lastSyncedSample => 'Today, 2:14';

  @override
  String get syncNow => 'Sync now';

  @override
  String get backupsKept => 'Encrypted backups kept';

  @override
  String get followsAutoSync => 'Follows Auto sync';

  @override
  String get stopSyncing => 'Stop syncing';

  @override
  String get syncResultTitle => 'Sync finished';

  @override
  String get syncAdded => 'Added';

  @override
  String get syncUpdated => 'Updated';

  @override
  String get syncConflicts => 'Sync conflicts';

  @override
  String get syncDifferentVaultTitle => 'This copy is a different vault';

  @override
  String get syncDifferentVaultBody =>
      'The folder file does not belong to this vault. Nothing was replaced. Your items on this phone are unchanged.';

  @override
  String get folderUnavailableTitle => 'Folder unavailable';

  @override
  String get folderUnavailableBody =>
      'Keyvault can no longer read that folder. The vault on this phone is unchanged. Choose the folder again to resume.';

  @override
  String get chooseAgain => 'Choose again';

  @override
  String get restoreFolder => 'Restore from folder';

  @override
  String get restoreFolderHelp =>
      'Choose the folder you synced, or the Keyvault folder inside it. Keyvault opens the encrypted vault, then asks for its master password.';

  @override
  String get syncStatusSynced => 'Synced';

  @override
  String get categorySecureNote => 'Secure note';

  @override
  String get websiteOrApp => 'Website or app';

  @override
  String get moreFields => 'More fields';

  @override
  String get fewerFields => 'Fewer fields';

  @override
  String get discardItemTitle => 'Discard this item?';

  @override
  String get discardItemBody => 'What you typed will not be saved.';

  @override
  String get discard => 'Discard';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get sheetHandle => 'Sheet handle';

  @override
  String get importPreviewTitle => 'Import preview';

  @override
  String get importAdded => 'Added';

  @override
  String get importUpdated => 'Updated';

  @override
  String get importSkipped => 'Skipped';

  @override
  String get importDeleteExport => 'Delete the export file';

  @override
  String get importDeleteExportBody =>
      'This file is plaintext. Delete it when the import finishes.';

  @override
  String get historyPrevious => 'Previous passwords';

  @override
  String get attachmentsTitle => 'Attachments';

  @override
  String get expiryReminder => 'Expires 12 Jan 2027';

  @override
  String get expiryGeneric => 'An item expires soon';

  @override
  String get travelMode => 'Travel Mode';

  @override
  String get travelSafe => 'Safe for travel';

  @override
  String get attachCaps => '10 MB per file · 100 MB total';

  @override
  String get travelHonest =>
      'Items that are not marked safe are removed from this phone. A copy on this phone, even encrypted, does not stop someone who forces the vault open.';

  @override
  String get locked => 'Locked';

  @override
  String searchItems(int count) {
    return 'Search $count items';
  }

  @override
  String get filterAll => 'All';

  @override
  String get weakPassword => 'Weak password';

  @override
  String get reusedPassword => 'Reused password';

  @override
  String reusedWith(String title) {
    return 'Reused with $title';
  }

  @override
  String samePasswordAs(String title) {
    return 'Same password as $title';
  }

  @override
  String get changeAction => 'Change';

  @override
  String get copyCode => 'Copy code';

  @override
  String get passwordsMatch => 'Passwords match';

  @override
  String get noRecovery =>
      'There is no recovery. If you forget the master password, nobody can open this vault. Keep a backup.';

  @override
  String stepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get biometricStepTitle => 'Unlock with your fingerprint?';

  @override
  String get biometricStepBody =>
      'Open Keyvault with a touch. The master password always works too.';

  @override
  String get biometricStayInAndroid =>
      'Fingerprints stay in Android. Keyvault never sees them.';

  @override
  String get biometricAfterRestart =>
      'After a restart, Keyvault asks for the master password once.';

  @override
  String get biometricChangeLater =>
      'Change this any time in Settings, Security.';

  @override
  String get turnOnFingerprint => 'Turn on fingerprint';

  @override
  String get notNow => 'Not now';

  @override
  String get appearance => 'Appearance';

  @override
  String get settingsAppearanceHelp => 'Dark · Liquid Glass';

  @override
  String get lockNowShort => 'Lock now';

  @override
  String vaultEncryptedOnDevice(int count) {
    return '$count items · Encrypted on this device';
  }

  @override
  String securityValue(String timeout) {
    return 'Auto-lock $timeout · Master password';
  }

  @override
  String get autofillOffHelp => 'Let Android offer saved logins in other apps.';

  @override
  String syncBackupValue(String status) {
    return 'Folder sync · $status';
  }

  @override
  String sharingContactsCount(int count) {
    return '$count contacts';
  }

  @override
  String get advancedHelp => 'Backup, breach check, erase';

  @override
  String get aboutHelp => 'Release notes, licences, privacy';

  @override
  String get languageValueSystem => 'System language';

  @override
  String get syncing => 'Syncing…';

  @override
  String get syncError => 'Sync error';

  @override
  String get syncFailed => 'Sync failed';

  @override
  String get syncFailedBody =>
      'Keyvault could not write to the folder. Your vault on this phone is fine and still works.';

  @override
  String get retryNow => 'Retry now';

  @override
  String retryingIn(int seconds) {
    return 'Retrying in $seconds s';
  }

  @override
  String get unavailable => 'Unavailable';

  @override
  String get synced => 'Synced';

  @override
  String get chooseFolder => 'Choose a folder';

  @override
  String get folderPermissionNote =>
      'Keyvault only reads and writes this folder. No new permission.';

  @override
  String get stopSyncingHelp =>
      'Stop syncing releases the folder permission and leaves the files.';

  @override
  String get restoreAsNew => 'Restore as new';

  @override
  String get keepPhoneCopy => 'Keep phone copy';

  @override
  String get rollbackTitle => 'The folder copy is older';

  @override
  String get rollbackBody =>
      'This file is older than the last one this phone wrote. A sync app may have restored an old copy. Your phone copy was kept.';

  @override
  String conflictBanner(int count) {
    return '$count item changed on both devices. The newer edit was kept. The other version is in backup 1.';
  }

  @override
  String get review => 'Review';

  @override
  String get lastResult => 'Last result';

  @override
  String lastResultSummary(int added, int updated) {
    return '$added added · $updated updated';
  }

  @override
  String get syncReadFolder => 'Read the folder copy';

  @override
  String get syncMergeItems => 'Merge items';

  @override
  String get syncWriteFile => 'Write the encrypted file';

  @override
  String mergingItems(int count) {
    return 'Merging $count items';
  }

  @override
  String get restoreFolderStepsTitle => 'What happens next';

  @override
  String get restoreFolderStep1 => 'Keyvault opens the file from the folder';

  @override
  String get restoreFolderStep2 =>
      'Your master password unlocks it on this phone';

  @override
  String get restoreFolderStep3 => 'The vault on this phone is replaced';

  @override
  String get restoreReplaceWarning =>
      'Replace the vault on this device with the selected file? This cannot be undone.';

  @override
  String get backupUsesTodayPassword =>
      'A backup opens with the master password you use today. Keep the file somewhere safe.';

  @override
  String get lastBackupNever => 'Last backup · Never';

  @override
  String auditNeedAttention(int need, int total) {
    return '$need of $total logins need attention';
  }

  @override
  String get fixAction => 'Fix';

  @override
  String get fixNext => 'Fix next';

  @override
  String get checksHeading => 'Checks';

  @override
  String get oldPasswords => 'Old passwords';

  @override
  String get twoFaSetUp => '2FA set up';

  @override
  String get excludedFromAuditRow => 'Excluded from audit';

  @override
  String get emptyVaultTitle => 'No items yet';

  @override
  String get emptyVaultBody =>
      'Add your first login. Everything stays encrypted on this phone.';

  @override
  String get addItemHelp => 'Username, password and website';

  @override
  String get importBackupHelp => 'Open an encrypted Keyvault file';

  @override
  String get setupHeading => 'Set up';

  @override
  String get turnOnAutofill => 'Turn on Autofill';

  @override
  String get turnOnAutofillHelp => 'Fill logins in other apps';

  @override
  String get fingerprintUnlock => 'Fingerprint unlock';

  @override
  String get backUpToFolder => 'Back up to a folder';

  @override
  String get backUpToFolderHelp => 'Keeps an encrypted copy';

  @override
  String locksAgain(String timeout) {
    return 'Locks again after $timeout in the background';
  }

  @override
  String get wrongPasswordHint =>
      'That master password is not correct. Check your keyboard language and try again.';

  @override
  String get tooManyTries => 'Too many tries';

  @override
  String get tooManyTriesBody =>
      'For your safety, wait a moment before trying again.';

  @override
  String get fingerprintAfterWait =>
      'Your fingerprint works again after the wait.';

  @override
  String get autofillStep1 => 'Open Android settings';

  @override
  String get autofillStep2 => 'Passwords and accounts, then Autofill service';

  @override
  String get autofillStep3 => 'Choose Keyvault';

  @override
  String get autofillWhatYouSee => 'What you will see · Android';

  @override
  String get autofillNone => 'None';

  @override
  String get autofillTrustFill => 'Fills only after you unlock';

  @override
  String get autofillTrustMatch => 'Only in the app or site you saved it for';

  @override
  String get autofillTrustLocal => 'Nothing leaves this phone';

  @override
  String get chooseAnotherFile => 'Choose another file';

  @override
  String get encryptedLabel => 'Encrypted';

  @override
  String get previewHeading => 'Preview';

  @override
  String get themeHelpGlass =>
      'Frosted surfaces. Uses the Light, Dark, or System choice above.';

  @override
  String get newItem => 'New item';

  @override
  String get syncFinished => 'Sync finished';

  @override
  String get folderCopyOlder => 'The folder copy is older';

  @override
  String get openAudit => 'Open Audit';

  @override
  String get lockAction => 'Lock';

  @override
  String get allGood => 'OK';

  @override
  String weakCount(int count) {
    return '$count Weak';
  }

  @override
  String reusedCount(int count) {
    return '$count Reused';
  }

  @override
  String okCount(int count) {
    return '$count OK';
  }

  @override
  String get autofillMatches => 'Autofill matches';

  @override
  String get shareWithContact => 'Share with a contact';

  @override
  String get shareWithContactHelp => 'Locked to their sharing key';

  @override
  String get website => 'Website';

  @override
  String get oneTimeSetup => 'One-time code setup key';

  @override
  String get optional => 'Optional';

  @override
  String get addANote => 'Add a note';

  @override
  String get generatorInline => 'Generator options';

  @override
  String get useInThisLogin => 'Use in this login';

  @override
  String get passwordHistory => 'History';

  @override
  String passwordHistoryCount(int count) {
    return '$count previous passwords';
  }

  @override
  String get passwordHistoryEmpty => 'No previous passwords';

  @override
  String get passwordHistoryHelp => 'Passwords this item used before';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryTitle => 'Clear password history?';

  @override
  String get clearHistoryBody =>
      'Previous passwords for this item are removed. The current password stays.';

  @override
  String historyReplaced(String when) {
    return 'Replaced $when';
  }

  @override
  String get importFromApp => 'Import from another app';

  @override
  String get importFromAppHelp =>
      'Chrome, Samsung Pass, Bitwarden, Enpass, 1Password, or KeePass';

  @override
  String get importSourceTitle => 'Import passwords';

  @override
  String get importSourceBody =>
      'Choose the app that wrote the export. The file stays on this phone.';

  @override
  String get importChrome => 'Chrome / Google Password Manager';

  @override
  String get importChromeHelp => 'CSV';

  @override
  String get importBitwarden => 'Bitwarden';

  @override
  String get importBitwardenHelp => 'Encrypted or plain JSON, CSV';

  @override
  String get importEnpass => 'Enpass';

  @override
  String get importEnpassHelp =>
      'Encrypted backup (.enpassbackup, .enpassvault) or JSON';

  @override
  String get importOnePassword => '1Password';

  @override
  String get importOnePasswordHelp => '.1pux archive or CSV';

  @override
  String get importKeePass => 'KeePass / KeePassXC';

  @override
  String get importKeePassHelp => 'Encrypted vault (.kdbx)';

  @override
  String get importUnlockTitle => 'Unlock backup';

  @override
  String get importUnlockBody =>
      'Enter the master password for this export. Decryption stays on this phone.';

  @override
  String get importMasterPassword => 'Master password';

  @override
  String get importAddKeyfile => 'Add keyfile (optional)';

  @override
  String get importClearKeyfile => 'Remove keyfile';

  @override
  String get importDecryptPreview => 'Decrypt and preview';

  @override
  String get importWrongPassword => 'That password did not open this backup.';

  @override
  String get importBitwardenAccountEncrypted =>
      'This Bitwarden file is locked to the account. Export a password-protected encrypted JSON file.';

  @override
  String get importInvalidFile =>
      'That file could not be read as this app\'s export.';

  @override
  String get importChooseFile => 'Choose export file';

  @override
  String get importDuplicates => 'Duplicates';

  @override
  String get importToAdd => 'New items';

  @override
  String get importWarnings => 'Warnings';

  @override
  String get importUpdateDuplicates => 'Update matching passwords';

  @override
  String get importSkipDuplicates => 'Skip duplicates';

  @override
  String get importDoneTitle => 'Import finished';

  @override
  String get importFileDeleted => 'The plaintext export file was deleted.';

  @override
  String get importFileKeep =>
      'Delete the export file yourself. This phone could not remove it.';

  @override
  String get importPlaintextWarning =>
      'The export is plaintext. Delete it when the import finishes.';

  @override
  String get encryptedBitwarden =>
      'This Bitwarden file is locked to the account. Export a password-protected encrypted JSON file.';

  @override
  String get importRejected => 'Rejected';

  @override
  String get coverLockedTitle => 'Vault locked';

  @override
  String get coverPasswordsHidden => 'Passwords hidden on cover';

  @override
  String get coverTouchFor2fa => 'Touch sensor for 2FA';

  @override
  String get coverQuickCopy => '2FA Quick Copy';

  @override
  String get coverOneTimeCode => 'One-time code';

  @override
  String get coverNoCodes => 'No one-time codes saved';

  @override
  String get coverGlanceSetting => 'Cover screen 2FA glance';

  @override
  String get coverGlanceHelp =>
      'When the phone is folded shut, keep one-time codes on the cover. Passwords stay hidden. Off locks the vault.';

  @override
  String get flexReadOnly => 'Read-only top · Flex mode';

  @override
  String get revealAction => 'Reveal';

  @override
  String get coverCopy => 'Copy';

  @override
  String get privacyHeading => 'Privacy';

  @override
  String get syncOff => 'Off';

  @override
  String get expiryReminders => 'Expiry reminders';

  @override
  String get expiryRemindersHelp =>
      'A generic reminder when a card, ID, or note is close to its date. The notice never names the item.';

  @override
  String get expiryLeadTime => 'Remind before';

  @override
  String expiryLeadDays(int days) {
    return '$days days';
  }

  @override
  String expiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String expiresInDays(int days) {
    return 'Expires in $days days';
  }

  @override
  String get expiresToday => 'Expires today';

  @override
  String get expiredBadge => 'Expired';

  @override
  String get expiringSoon => 'Expiring soon';

  @override
  String get expiryDate => 'Expiry date';

  @override
  String get expiryDateHint => 'YYYY-MM-DD';

  @override
  String get clearExpiry => 'Clear date';

  @override
  String get travelModeOn =>
      'Travel Mode is on. Only items marked safe for travel are shown.';

  @override
  String get travelModeHelp =>
      'Hides items that are not marked safe for travel. They stay encrypted in the vault.';

  @override
  String get travelModeConfirm => 'Confirm to turn Travel Mode off';

  @override
  String get attachFile => 'Attach file';

  @override
  String attachmentUsage(String used, String limit) {
    return '$used / $limit MB';
  }

  @override
  String get attachmentDelete => 'Remove attachment';

  @override
  String get attachmentViewer => 'Attachment';

  @override
  String get attachmentTooLarge => 'That file is over the 10 MB limit.';

  @override
  String get attachmentVaultFull =>
      'Attachments in this vault are at the 100 MB limit.';

  @override
  String get notifyExpiryTitle => 'Keyvault';

  @override
  String get notifyExpiryBody => 'You have items expiring soon in Keyvault';

  @override
  String get websiteIcons => 'Website icons';

  @override
  String get websiteIconsHelp =>
      'Off by default. When on, only bare domain names are requested.';

  @override
  String get clearIconCache => 'Clear icon cache';

  @override
  String get iconCacheCleared => 'Icon cache cleared';

  @override
  String get passwordCopied => 'Password copied';

  @override
  String get usernameCopied => 'Username copied';

  @override
  String get otpCopied => 'One-time code copied';

  @override
  String get favorites => 'Favorites';

  @override
  String get auditReused => 'Reused';

  @override
  String get encryptionAndRecovery => 'Encryption & Recovery';

  @override
  String get vaultFormatLabel => 'Vault Format';

  @override
  String get vaultFormatV2 => 'v2';

  @override
  String get vaultFormatLegacy => 'Legacy';

  @override
  String get kdfPresetLabel => 'Argon2id KDF';

  @override
  String kdfPresetSummary(String preset, int memory, int passes, int lanes) {
    return '$preset · $memory KiB · $passes passes · $lanes lanes';
  }

  @override
  String get kdfStandard => 'Standard';

  @override
  String get kdfStrong => 'Strong';

  @override
  String get kdfHigh => 'High';

  @override
  String get kdfCustom => 'Custom';

  @override
  String get benchmarkAndUpgradeKdf => 'Benchmark & Upgrade KDF';

  @override
  String get kdfUpgradeHelp =>
      'Measure unlock time on this device, then re-wrap the password slot with the chosen preset.';

  @override
  String get benchmarkKdf => 'Benchmark';

  @override
  String get upgradeKdf => 'Upgrade KDF';

  @override
  String kdfBenchmarkResult(int millis) {
    return 'Unlock derivation took $millis ms.';
  }

  @override
  String get emergencyRecoveryKey => 'Emergency Recovery Key';

  @override
  String get recoveryKeyReady => 'A recovery key is stored as a wrapped slot.';

  @override
  String get recoveryKeyMissing =>
      'Generate a recovery key so you can unlock if the master password is lost.';

  @override
  String get generateRecoveryKey => 'Generate recovery key';

  @override
  String get rotateRecoveryKey => 'Rotate recovery key';

  @override
  String get recoveryKeyHelp =>
      'Write this key down and keep it offline. Keyvault never stores the plaintext recovery key.';

  @override
  String get copyRecoveryKey => 'Copy recovery key';

  @override
  String get savedRecoveryKey => 'I saved my recovery key';

  @override
  String get useRecoveryKey => 'Use recovery key';

  @override
  String get recoveryUnlockHelp =>
      'Enter the emergency recovery key for this vault.';

  @override
  String get recoveryKeyField => 'Recovery key';

  @override
  String get unlockWithRecoveryKey => 'Unlock with recovery key';

  @override
  String get useMasterPassword => 'Use master password';

  @override
  String get wrongRecoveryKey => 'That recovery key is not correct.';

  @override
  String get recoverySetNewPasswordHelp =>
      'The vault is open. You can set a new master password now.';

  @override
  String get setNewMasterPassword => 'Set new master password';

  @override
  String get skipNewPassword => 'Keep current master password';

  @override
  String get chooseIcon => 'Choose icon';

  @override
  String get changeIcon => 'Change icon';

  @override
  String get removeIcon => 'Remove';

  @override
  String get customIconInvalid =>
      'That file is not a PNG, JPEG, or WebP image that Keyvault can use.';

  @override
  String get currentMasterPassword => 'Current master password';

  @override
  String get passwordRequired => 'Enter the master password.';

  @override
  String get masterPasswordUpdated => 'Master password updated';

  @override
  String get vaultErased => 'Vault erased';

  @override
  String get kdfUpgraded => 'KDF upgraded';

  @override
  String get recoveryKeyUpdated => 'Recovery key ready';

  @override
  String get hardwareKeys => 'Hardware Keys';

  @override
  String get hardwareKeysHelp =>
      'Unlock with the master password and a FIDO2 key over NFC or USB-C.';

  @override
  String get addHardwareKey => 'Add hardware key';

  @override
  String get hardwareKeyNickname => 'Key nickname';

  @override
  String get hardwareTransportNfc => 'NFC';

  @override
  String get hardwareTransportUsb => 'USB-C';

  @override
  String hardwareKeyAddedOn(String date) {
    return 'Added $date';
  }

  @override
  String get removeHardwareKey => 'Remove';

  @override
  String get requireHardwareKey => 'Require hardware key';

  @override
  String get hardwareTapPrompt =>
      'Tap an NFC key or plug in a USB-C hardware key.';

  @override
  String get hardwareWaiting => 'Waiting for the hardware key…';

  @override
  String get hardwarePin => 'Hardware key PIN';

  @override
  String get hardwareNfcDisabled => 'Turn on NFC to use a hardware key.';

  @override
  String get hardwareUsbDenied => 'USB permission was denied.';

  @override
  String get hardwareUnsupported => 'This key does not support hmac-secret.';

  @override
  String get hardwareCancelled => 'Hardware key request cancelled.';

  @override
  String get hardwarePinRequired => 'Enter the hardware key PIN.';

  @override
  String get hardwarePinInvalid => 'That hardware key PIN is not correct.';

  @override
  String get hardwareKeyAdded => 'Hardware key added';

  @override
  String get hardwareKeyRemoved => 'Hardware key removed';

  @override
  String get useRecoveryKeyFallback => 'Use recovery key';

  @override
  String get gotIt => 'Got it';

  @override
  String settingHelpTooltip(String title) {
    return 'About $title';
  }

  @override
  String get helpVaultFormatTitle => 'Vault Format';

  @override
  String get helpVaultFormatBody =>
      'Vault Format v2 stores an authenticated header, a password slot, and optional recovery and hardware-key slots. It keeps older vaults readable while making tampering easier to detect.';

  @override
  String get helpKdfTitle => 'Argon2id KDF';

  @override
  String get helpKdfBody =>
      'Argon2id turns your master password into the vault key. A stronger preset uses more memory and time, which makes guessing the password slower on this device.';

  @override
  String get helpHardwareKeysTitle => 'Hardware Keys';

  @override
  String get helpHardwareKeysBody =>
      'A FIDO2 key can unlock over NFC or USB-C together with the master password. The key never leaves a secret that Keyvault can reuse without the physical device.';

  @override
  String get helpRecoveryKeyTitle => 'Emergency Recovery Key';

  @override
  String get helpRecoveryKeyBody =>
      'The recovery key can unlock the vault if you forget the master password. Write it down and keep it offline. Keyvault never stores the plaintext recovery key.';

  @override
  String get helpClipboardTitle => 'Clear clipboard';

  @override
  String get helpClipboardBody =>
      'After you copy a password, Keyvault can wipe it from the clipboard after a short delay. That lowers the chance another app reads it later.';

  @override
  String get helpScreenshotsTitle => 'Allow screenshots';

  @override
  String get helpScreenshotsBody =>
      'Screenshots are blocked by default so vault contents do not appear in recents or screen recordings. Turn this on only when you need to capture the screen.';

  @override
  String get helpSharingKeysTitle => 'Sharing keys';

  @override
  String get helpSharingKeysBody =>
      'Sharing keys encrypt an item for someone you trust so you can send it through any app. Only a contact who holds the matching key can open it.';

  @override
  String get helpFolderSyncTitle => 'Sync and Backup';

  @override
  String get helpFolderSyncBody =>
      'Folder sync keeps an encrypted copy of the vault in a folder you choose, such as a cloud drive folder. The folder only ever sees ciphertext.';

  @override
  String get helpBreachCheckTitle => 'Breach check';

  @override
  String get helpBreachCheckBody =>
      'The breach check uses k-anonymity: only a short hash prefix is sent, never the password itself. You can see if a password appeared in a known leak without revealing it.';

  @override
  String get helpAutofillTitle => 'Autofill';

  @override
  String get helpAutofillBody =>
      'Autofill lets Keyvault offer saved logins in other apps and browsers. It stays on this device and fills only after you unlock the vault.';

  @override
  String get settingsAutofillPasskeys => 'Autofill & Passkeys';

  @override
  String get categoryPasskey => 'Passkeys';

  @override
  String get passkeyEmpty => 'No passkeys yet';

  @override
  String get passkeyEmptyHelp =>
      'A site or app can save a passkey here after you turn on Keyvault in Android passkey settings.';

  @override
  String get passkeyRpId => 'Site';

  @override
  String get passkeyUsername => 'Username';

  @override
  String passkeyCreated(String date) {
    return 'Created $date';
  }

  @override
  String passkeyLastUsed(String date) {
    return 'Last used $date';
  }

  @override
  String get passkeyNeverUsed => 'Not used yet';

  @override
  String get passkeyDelete => 'Delete passkey';

  @override
  String get passkeyDeleteTitle => 'Delete this passkey?';

  @override
  String get passkeyDeleteBody =>
      'The site will no longer accept this passkey from Keyvault. A tombstone is kept so a future sync can tell your other devices.';

  @override
  String get passkeyLinked => 'Linked passkeys';

  @override
  String get passkeyStandalone => 'Saved in this vault';

  @override
  String get passkeyAlgorithmEs256 => 'ES256';

  @override
  String get passkeyAlgorithmEd25519 => 'Ed25519';

  @override
  String get passkeysCredentialManager =>
      'Passkeys (Android Credential Manager)';

  @override
  String get passkeysCredentialManagerHelp =>
      'Let Android offer Keyvault passkeys in apps and browsers.';

  @override
  String get passkeysOpenSettings => 'Open passkey settings';

  @override
  String get passkeysOpenSettingsFailed =>
      'Android could not open passkey settings. Open Settings, then Passwords, passkeys, and autofill.';

  @override
  String get passkeysStatusUnsupported => 'Needs Android 14';

  @override
  String get passkeysStatusOff => 'Off';

  @override
  String get passkeysStatusOn => 'On';

  @override
  String get helpPasskeysTitle => 'Passkeys';

  @override
  String get helpPasskeysBody =>
      'A passkey lets you sign in without typing a password. Keyvault keeps the passkey in this vault and can link it to a login. Nothing is sent to a Keyvault server.';

  @override
  String get passkeysAppleTitle => 'Passkeys (Apple AutoFill)';

  @override
  String get passkeysAppleHelp =>
      'Passkeys stay in this vault and can be linked to a login. Native Apple AutoFill is ready for signed Apple builds.';

  @override
  String get passkeysDesktopTitle => 'Passkeys';

  @override
  String get passkeysDesktopHelp =>
      'The in-app passkey vault and login linking work on this device now. Desktop and browser WebAuthn autofill is planned for v26.';

  @override
  String get passkeysStatusApple => 'In-app vault active';

  @override
  String get passkeysStatusDesktop => 'In-app vault active';

  @override
  String get autofillHostOther =>
      'System autofill for this platform is not required to store or link passkeys. The vault stays on this device.';

  @override
  String get passkeyProviderUnlockTitle => 'Unlock to use a passkey';

  @override
  String get passkeyProviderUnlockBody =>
      'Confirm it is you. The passkey stays in the vault until this succeeds.';

  @override
  String get passkeyProviderCreateTitle => 'Save this passkey?';

  @override
  String passkeyProviderCreateBody(String rp, String user) {
    return 'Keyvault will keep a passkey for $rp as $user.';
  }

  @override
  String get passkeyProviderGetTitle => 'Use this passkey?';

  @override
  String passkeyProviderGetBody(String rp, String user) {
    return 'Sign in to $rp as $user.';
  }

  @override
  String get passkeyProviderConfirm => 'Continue';

  @override
  String get passkeyProviderCancel => 'Cancel';

  @override
  String get passkeyLinkLogin => 'Link to login';

  @override
  String get passkeyChangeLogin => 'Change login';

  @override
  String get passkeyUnlinkLogin => 'Unlink';

  @override
  String get passkeyLinkedLogin => 'Linked login';

  @override
  String get passkeyNoLinkedLogin => 'Not linked to a login';

  @override
  String get passkeyPickLogin => 'Choose a login';

  @override
  String get passkeyLinkPasskey => 'Link passkey';

  @override
  String get passkeyNoUnlinked => 'No unlinked passkeys';

  @override
  String get cloudSyncHelpTitle => 'Zero-knowledge sync';

  @override
  String get cloudSyncHelpBody =>
      'Keyvault encrypts the vault on this device before anything is uploaded. The remote store only sees a sealed file and a small note with a time and a hash. It never sees titles, usernames, passwords, passkeys, or icons.';

  @override
  String get cloudSyncHelpWebdavTitle => 'WebDAV';

  @override
  String get cloudSyncHelpWebdavBody =>
      'WebDAV is a standard way to keep files on a server you choose. Keyvault uploads only the encrypted vault. Prefer https. Use http only if you accept that the network can see the sealed file in transit.';

  @override
  String get cloudSyncHelpS3Title => 'S3-compatible storage';

  @override
  String get cloudSyncHelpS3Body =>
      'This works with Cloudflare R2, Backblaze B2, MinIO, AWS S3, and Wasabi. You enter the endpoint, bucket, and keys. Keyvault signs each request on this device and uploads only the encrypted vault.';

  @override
  String get cloudSyncHelpOauthTitle => 'Account sign-in';

  @override
  String get cloudSyncHelpOauthBody =>
      'Google Drive and Dropbox ask you to sign in. Keyvault uses PKCE, which keeps the sign-in secret on this device. Tokens are stored encrypted with the vault key, never in plain settings.';

  @override
  String get cloudSyncHelpIcloudTitle => 'iCloud Drive';

  @override
  String get cloudSyncHelpIcloudBody =>
      'iCloud Drive sync works on iPhone, iPad, and Mac. On other systems Keyvault shows that status and leaves the button idle. Nothing is uploaded from this device.';

  @override
  String get cloudSyncHelpFolderTitle => 'Local folder';

  @override
  String get cloudSyncHelpFolderBody =>
      'A folder on this device, a card, or a folder another app already syncs. Keyvault writes the same encrypted vault and uses the same merge rules as the cloud targets.';

  @override
  String get cloudProviderGdrive => 'Google Drive';

  @override
  String get cloudProviderOnedrive => 'OneDrive';

  @override
  String get cloudProviderDropbox => 'Dropbox';

  @override
  String get cloudProviderIcloud => 'iCloud Drive';

  @override
  String get cloudProviderWebdav => 'WebDAV';

  @override
  String get cloudProviderS3 => 'S3-compatible';

  @override
  String get cloudProviderFolder => 'Local Folder';

  @override
  String get cloudStatusConnected => 'Connected';

  @override
  String get cloudStatusSynced => 'Synced';

  @override
  String get cloudStatusOffline => 'Offline';

  @override
  String get cloudStatusConflict => 'Conflict';

  @override
  String get cloudStatusNotConfigured => 'Not configured';

  @override
  String get cloudStatusFailed => 'Sync failed';

  @override
  String get cloudFolderPermission =>
      'Folder access was revoked. Choose the folder again.';

  @override
  String get cloudAppleOnly => 'iOS and macOS only';

  @override
  String get cloudChooseProvider => 'Choose a sync target';

  @override
  String get cloudSetup => 'Set up';

  @override
  String get cloudDisconnect => 'Disconnect';

  @override
  String get cloudTestConnection => 'Test connection';

  @override
  String get cloudServerUrl => 'Server URL';

  @override
  String get cloudUsername => 'Username';

  @override
  String get cloudPassword => 'Password';

  @override
  String get cloudRemoteFolder => 'Remote folder';

  @override
  String get cloudHttpWarning =>
      'This address uses http. The sealed vault can be seen on the network. Continue only if you trust that network.';

  @override
  String get cloudAllowHttp => 'Allow http for this server';

  @override
  String get cloudEndpoint => 'Endpoint URL';

  @override
  String get cloudRegion => 'Region';

  @override
  String get cloudBucket => 'Bucket';

  @override
  String get cloudPrefix => 'Path prefix';

  @override
  String get cloudAccessKey => 'Access key';

  @override
  String get cloudSecretKey => 'Secret key';

  @override
  String get cloudClientId => 'Client ID';

  @override
  String get cloudRedirectUri => 'Redirect URI';

  @override
  String get cloudAuthCode => 'Authorization code';

  @override
  String get cloudOpenSignIn => 'Create sign-in link';

  @override
  String get cloudFinishSignIn => 'Finish sign-in';

  @override
  String get cloudSignInLink => 'Sign-in link';

  @override
  String get cloudAutoSyncUnlockSave => 'Auto-sync on unlock and save';

  @override
  String get cloudNeverSynced => 'Not synced yet';

  @override
  String cloudConflictBanner(int count) {
    return '$count conflict copies were kept so nothing was lost.';
  }

  @override
  String get cloudConnectionOk => 'Connection succeeded';

  @override
  String get cloudConnectionFailed => 'Connection failed';

  @override
  String get cloudBearerToken => 'Bearer token';

  @override
  String get cloudIcloudUnavailable =>
      'iCloud Drive is available on iPhone, iPad, and Mac.';

  @override
  String get cloudFileSyncTitle => 'Cloud File Sync (Google Drive or Device)';

  @override
  String get cloudFileSyncSubtitle =>
      'Pick a file in Drive or on this device. No account setup.';

  @override
  String get cloudFileSyncHelpTitle => 'Cloud File Sync';

  @override
  String get cloudFileSyncHelpBody =>
      'Create or open one encrypted vault file with the system picker. Google Drive and device folders both work. Keyvault never sees the other files in that account.';

  @override
  String get cloudFileCreate => 'Create synced vault file';

  @override
  String get cloudFileOpen => 'Open existing vault file';

  @override
  String get cloudSignInGoogle => 'Sign in with Google';

  @override
  String get cloudSignInMicrosoft => 'Sign in with Microsoft';

  @override
  String get cloudSignInDropbox => 'Sign in with Dropbox';

  @override
  String get cloudSignOut => 'Disconnect / Sign out';

  @override
  String get cloudSignInUnavailable =>
      'Direct account sign-in is not enabled in this build yet.';

  @override
  String get cloudSignInUseFileSync =>
      'Use Cloud File Sync above to sync with Google Drive right away.';

  @override
  String get cloudAdvancedSelfHosted => 'Advanced (Self-hosted)';

  @override
  String get desktopSettingsTitle => 'Desktop';

  @override
  String get desktopSettingsSubtitle =>
      'Window, idle lock, clipboard, and tray';

  @override
  String get desktopSettingsHelpTitle => 'Desktop';

  @override
  String get desktopSettingsHelpBody =>
      'These options apply to the Windows, macOS, and Linux app. Auto-lock still uses the idle timer in Security. Clipboard auto-clear still uses the timer in Security. Close-to-tray hides the window when a system tray is available. On a headless Linux session the window simply closes.';

  @override
  String get desktopAutoLockHelp =>
      'Uses the Auto-lock timer from Security. The vault locks after that idle time.';

  @override
  String get desktopClipboardHelp =>
      'Uses the clipboard clear timer from Security. A copied password is removed after that time.';

  @override
  String get desktopCloseToTray => 'Close to tray';

  @override
  String get desktopCloseToTrayHelp =>
      'Keep Keyvault running in the tray when you close the window. If this computer has no tray, closing the window quits.';

  @override
  String get browserExtensionTitle => 'Browser Extension';

  @override
  String get browserExtensionSubtitle =>
      'Fill logins from this unlocked desktop vault';

  @override
  String get browserExtensionHelpTitle => 'Browser Extension';

  @override
  String get browserExtensionHelpBody =>
      'The extension never stores your master password or vault. It asks the unlocked Keyvault desktop app for matching logins. If the vault is locked, the extension shows Locked and receives no secrets. Install browser integration writes the native messaging files for Chrome, Chromium, Edge, Brave, and Firefox. Then add the Keyvault extension in the browser.';

  @override
  String get browserExtensionConnected => 'Connected';

  @override
  String get browserExtensionLocked => 'Locked';

  @override
  String get browserExtensionInstalled =>
      'Browser integration is installed for this user.';

  @override
  String get browserExtensionNotInstalled =>
      'Browser integration is not installed yet.';

  @override
  String get browserExtensionPairing => 'Allow browser pairing';

  @override
  String get browserExtensionPairingHelp =>
      'When this is off, the extension is treated as locked and receives no secrets.';

  @override
  String get browserExtensionInstall => 'Install browser integration';

  @override
  String get browserExtensionInstallDone =>
      'Native messaging manifests were written for this user.';

  @override
  String get browserExtensionInstallMissingHost =>
      'The keyvault-nmh helper was not found next to the app.';

  @override
  String get vaultSwitcher => 'Vaults';

  @override
  String get vaultSettingsSubtitle =>
      'Keep separate vaults, like Personal and Work.';

  @override
  String get vaultScreenHelp =>
      'Each vault is a separate locked collection with its own password.';

  @override
  String get vaultRename => 'Rename vault';

  @override
  String get helpVaultsTitle => 'Vaults';

  @override
  String get helpVaultsBody =>
      'A vault is a separate locked collection, such as Personal or Work. Each vault has its own password. Open Vaults to switch or add one.';

  @override
  String get vaultPersonal => 'Personal';

  @override
  String get vaultNew => 'New vault';

  @override
  String get vaultAdd => 'Add a vault';

  @override
  String get vaultManage => 'Manage vaults';

  @override
  String get vaultName => 'Vault name';

  @override
  String get vaultCreate => 'Create vault';

  @override
  String get vaultDelete => 'Delete vault';

  @override
  String vaultDeleteConfirm(String name) {
    return 'Delete $name? This cannot be undone.';
  }

  @override
  String vaultItemCount(int count) {
    return '$count items';
  }

  @override
  String get vaultIdLabel => 'Vault ID';

  @override
  String get categorySsh => 'SSH Key';

  @override
  String get categoryApi => 'API Token';

  @override
  String get sshComment => 'Comment';

  @override
  String get sshPublicKey => 'Public key';

  @override
  String get sshPrivateKey => 'Private key';

  @override
  String get sshFingerprint => 'Fingerprint';

  @override
  String get sshGenerate => 'Generate Ed25519 key';

  @override
  String get sshCopyPublic => 'Copy public key';

  @override
  String get sshCopyFingerprint => 'Copy fingerprint';

  @override
  String get sshCopyPrivate => 'Copy private key';

  @override
  String get apiProvider => 'Service';

  @override
  String get apiToken => 'Token';

  @override
  String get apiScopes => 'Scopes';

  @override
  String get apiEnvironment => 'Environment';

  @override
  String get customFields => 'Custom fields';

  @override
  String get customFieldAdd => 'Add custom field';

  @override
  String get customFieldLabel => 'Label';

  @override
  String get customFieldValue => 'Value';

  @override
  String get customFieldText => 'Text';

  @override
  String get customFieldHidden => 'Hidden';

  @override
  String get customFieldUrl => 'URL';

  @override
  String get customFieldDate => 'Date';

  @override
  String get customFieldTotp => 'One-time code';

  @override
  String get moveUp => 'Move up';

  @override
  String get reveal => 'Reveal';

  @override
  String get copy => 'Copy';

  @override
  String get filterWeak => 'Weak';

  @override
  String get filterReused => 'Reused';

  @override
  String get filterExpiring => 'Expiring';

  @override
  String get filterHas2fa => 'Has 2FA';

  @override
  String get filterAttachments => 'Attachments';

  @override
  String get bulkSelect => 'Select';

  @override
  String bulkSelected(int count) {
    return '$count selected';
  }

  @override
  String get bulkAddTag => 'Add tag';

  @override
  String get bulkMoveShort => 'Move';

  @override
  String get bulkTagShort => 'Tag';

  @override
  String bulkDeleteConfirm(int count) {
    return 'Delete $count items?';
  }

  @override
  String get moveToVault => 'Move to vault';

  @override
  String get copyToVault => 'Copy to vault';

  @override
  String get emergencyKitTitle => 'Emergency Kit';

  @override
  String get emergencyKitSubtitle => 'Printable offline recovery sheet';

  @override
  String get emergencyKitUnlock =>
      'Enter the master password to preview the Emergency Kit.';

  @override
  String get emergencyKitPasswordBlank =>
      'Master password: write it here by hand. It is never printed.';

  @override
  String get emergencyKitInstructions =>
      'Keep this sheet offline. Restore the vault file, then enter the master password you wrote down. If you forget it, use the recovery key.';

  @override
  String get emergencyKitSave => 'Save PDF';

  @override
  String get helpEmergencyKitTitle => 'Emergency Kit';

  @override
  String get helpEmergencyKitBody =>
      'The Emergency Kit is a printable sheet with the vault name, vault ID, and creation date. It never prints the master password. Write the password by hand and store the sheet offline, away from the vault file. Generation stays on this device and makes no network calls.';

  @override
  String get recentlyDeleted => 'Recently deleted';

  @override
  String get recentlyDeletedEmpty => 'Nothing in Recently deleted.';

  @override
  String get recentlyDeletedHelpTitle => 'Recently deleted';

  @override
  String get recentlyDeletedHelpBody =>
      'Deleted items stay here for 30 days. Restore brings an item back. Delete permanently or Empty trash removes it for good. After 30 days, items are removed automatically.';

  @override
  String daysRemaining(int count) {
    return '$count days left';
  }

  @override
  String get restoreItem => 'Restore';

  @override
  String get deletePermanently => 'Delete permanently';

  @override
  String get emptyTrash => 'Empty trash';

  @override
  String get emptyTrashConfirm =>
      'Permanently delete everything in Recently deleted?';

  @override
  String get deletePermanentlyConfirm =>
      'Permanently delete this item? This cannot be undone.';

  @override
  String get scanQrCode => 'Scan QR code';

  @override
  String get scanTotpHelp =>
      'Scan a two-factor setup QR code. Keyvault fills the TOTP secret, and the title or username if they are empty.';

  @override
  String get totpQrInvalid => 'That QR code is not a valid 2FA setup code.';

  @override
  String get totpScanUnavailable =>
      'The camera could not scan a QR code on this device.';

  @override
  String get totpScanPermissionDenied =>
      'Camera permission is needed to scan a 2FA setup code. Allow camera access, then try again.';

  @override
  String get totpScanHint => 'Align the 2FA QR code inside the frame';

  @override
  String get toggleFlashlight => 'Toggle flashlight';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get wifiSsid => 'Network name';

  @override
  String get wifiSecurity => 'Security';

  @override
  String get wifiSecurityWpa2 => 'WPA2/WPA3';

  @override
  String get wifiSecurityWpa => 'WPA';

  @override
  String get wifiSecurityWep => 'WEP';

  @override
  String get wifiSecurityOpen => 'Open';

  @override
  String get wifiHidden => 'Hidden network';

  @override
  String get wifiHiddenYes => 'Yes';

  @override
  String get wifiHiddenNo => 'No';

  @override
  String get wifiHiddenHelp =>
      'Turn this on if the network does not broadcast its name.';

  @override
  String get shareViaQr => 'Share via QR';

  @override
  String wifiQrCaption(String ssid) {
    return 'Scan this code to join $ssid.';
  }

  @override
  String get wifiQrHelpTitle => 'Share Wi-Fi';

  @override
  String get wifiQrHelpBody =>
      'The QR code contains the network name, password, and security type. Anyone who scans it can join the network.';

  @override
  String get auditDuplicates => 'Duplicates';

  @override
  String get duplicatesTitle => 'Duplicate finder';

  @override
  String get duplicatesEmpty => 'No duplicate logins.';

  @override
  String get duplicatesHelpTitle => 'Duplicates';

  @override
  String get duplicatesHelpBody =>
      'Logins with the same website and username are grouped here. Merge keeps the most complete copy and moves the extra copy to Recently deleted.';

  @override
  String get mergeDuplicates => 'Merge';

  @override
  String get moveToTrash => 'Move to trash';

  @override
  String duplicateGroupSubtitle(String host, String username) {
    return '$host · $username';
  }

  @override
  String get syncConflictsHelpTitle => 'Sync conflicts';

  @override
  String get syncConflictsHelpBody =>
      'When the same item changed on two devices, both versions are kept. Compare them and keep this device, the synced version, or both.';

  @override
  String get conflictReviewTitle => 'Conflict review';

  @override
  String get conflictReviewEmpty => 'No sync conflicts.';

  @override
  String get keepThisDevice => 'Keep this device';

  @override
  String get keepSyncedVersion => 'Keep synced version';

  @override
  String get keepBoth => 'Keep both';

  @override
  String get syncedVersion => 'Synced version';

  @override
  String get conflictField => 'Field';

  @override
  String get autofillInline => 'Inline keyboard suggestions';

  @override
  String get autofillInlineHelp =>
      'Show Keyvault chips above the keyboard on Android 11 and later.';

  @override
  String get autofillInlineHelpBody =>
      'On Android 11 and later, Keyvault can offer a chip above the keyboard. If the keyboard cannot show chips, Android falls back to the usual dropdown. Secrets still appear only after you unlock.';

  @override
  String get autofillCards => 'Fill credit cards';

  @override
  String get autofillCardsHelp => 'Offer saved cards on payment forms.';

  @override
  String get autofillCardsHelpBody =>
      'When a form asks for a card number, expiry, or security code, Keyvault can offer cards from the unlocked vault. You unlock first. Card numbers are never placed in the first suggestion.';

  @override
  String get autofillIdentity => 'Fill identity details';

  @override
  String get autofillIdentityHelp =>
      'Offer saved names, addresses, phones, and emails.';

  @override
  String get autofillIdentityHelpBody =>
      'When a form asks for a name, postal address, phone, or email, Keyvault can offer identity items from the unlocked vault. You unlock first.';

  @override
  String get autofillSavePrompt => 'Ask to save new logins';

  @override
  String get autofillSavePromptHelp =>
      'After a sign-in, offer to save or update the item.';

  @override
  String get autofillSavePromptHelpBody =>
      'When Android sees a new password, card, or identity, Keyvault can ask to save it. If the vault is locked, you unlock first. An existing login with the same username is updated instead of duplicated.';

  @override
  String get fillTotpAutomaticallyHelpBody =>
      'When this is on and a form has a one-time code field, Keyvault fills the current code after you unlock. The code is never placed in the first suggestion.';

  @override
  String get importSamsung => 'Samsung Pass';

  @override
  String get importSamsungHelp =>
      'CSV, including tab-separated and Korean headers';

  @override
  String get importAutoDetect => 'Detected format';

  @override
  String get importOverrideFormat => 'Choose a different format';

  @override
  String get importLogins => 'Logins';

  @override
  String get importCards => 'Cards';

  @override
  String get importIdentities => 'Identities';

  @override
  String get importNotes => 'Notes';

  @override
  String get importKeepBoth => 'Keep both';

  @override
  String get importReplaceDuplicates => 'Replace matching items';

  @override
  String get importPickFile => 'Choose an export file';

  @override
  String get importPickFileHelp =>
      'Keyvault detects Chrome, Samsung Pass, Bitwarden, or 1Password. You can override the format.';

  @override
  String get backupKitTitle => 'Backup and Emergency Kit';

  @override
  String get backupKitSubtitle =>
      'Encrypted archive, restore, and printable recovery sheet';

  @override
  String get kvbackupExport => 'Export encrypted .kvbackup';

  @override
  String get kvbackupExportHelp =>
      'Wrap the vault and attachments with a backup password. The file is never plaintext.';

  @override
  String get kvbackupPassword => 'Backup password';

  @override
  String get kvbackupConfirm => 'Confirm backup password';

  @override
  String get kvbackupRestore => 'Restore from .kvbackup';

  @override
  String get kvbackupRestoreHelp =>
      'Choose a .kvbackup file, enter the backup password, then the vault master password.';

  @override
  String get kvbackupWarning =>
      'A .kvbackup file is encrypted. Keep the backup password offline. Keyvault never writes a plaintext archive.';

  @override
  String get kvbackupHelpTitle => 'Encrypted backup';

  @override
  String get kvbackupHelpBody =>
      'Export writes a password-protected .kvbackup archive using Argon2id and XChaCha20-Poly1305. Restore asks for the backup password first, then the master password of the vault inside. A wrong password leaves the current vault untouched.';

  @override
  String get emergencyKitShare => 'Share PDF';

  @override
  String get emergencyKitSync => 'Sync';

  @override
  String get helpBackupKitTitle => 'Backup and Emergency Kit';

  @override
  String get helpBackupKitBody =>
      'Use this screen to export or restore a password-protected .kvbackup archive and to print an Emergency Kit. The kit lists the vault name, sync location, and recovery steps. It never prints the master password or recovery key.';

  @override
  String get swipeActionsTitle => 'Swipe actions';

  @override
  String get swipeRightAction => 'Swipe right';

  @override
  String get swipeLeftAction => 'Swipe left';

  @override
  String get swipeActionOff => 'Off';

  @override
  String get helpSwipeActionsTitle => 'Swipe actions';

  @override
  String get helpSwipeActionsBody =>
      'Choose what a vault row does when you slide it right or left. Slide past the mark and release to run the action. Off turns that direction off. If an item has no password, username, or one-time code, that copy action stays unavailable for the row.';
}
