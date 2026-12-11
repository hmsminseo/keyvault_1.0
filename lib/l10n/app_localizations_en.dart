// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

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
  String get hidePassword => 'Hide password';

  @override
  String get copyUsername => 'Copy username';

  @override
  String get copyPassword => 'Copy password';

  @override
  String get copied => 'Copied. The clipboard clears in 30 seconds.';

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
  String get importConfirm =>
      'Replace the vault on this device with the selected file? This cannot be undone.';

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
}
