import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_shape.dart';
import 'package:keyvault/src/kv_slider.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Edge-to-edge bars. The status bar stays transparent so the page colour
/// shows through, and the icons flip with the theme.
SystemUiOverlayStyle keyvaultStatusBar(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData keyvaultTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = kvColorScheme(brightness);
  final surface = scheme.surface;
  final primary = scheme.primary;
  final menuFill = dark ? KvColors.darkSurfaceHigh : KvColors.lightSurfaceHigh;
  final menuBorder = dark ? const Color(0x33FFFFFF) : scheme.outlineVariant;
  final menuShape = kvSuperellipse(
    radius: KvRadii.menu,
    side: BorderSide(color: menuBorder, width: 1),
  );
  final menuStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(menuFill),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    shadowColor: WidgetStatePropertyAll(
      Colors.black.withValues(alpha: dark ? 0.45 : 0.18),
    ),
    elevation: const WidgetStatePropertyAll(6),
    shape: WidgetStatePropertyAll(menuShape),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    canvasColor: menuFill,
    cardColor: menuFill,
    scaffoldBackgroundColor: surface,
    fontFamily: 'KeyvaultSans',
    textTheme: kvTextTheme(scheme.onSurface, scheme.onSurfaceVariant),
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: kvPageTransitionsTheme,
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    extensions: [dark ? KvStatus.dark : KvStatus.light],
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: kvTextTheme(
        scheme.onSurface,
        scheme.onSurfaceVariant,
      ).titleLarge,
      systemOverlayStyle: keyvaultStatusBar(brightness),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark
          ? KvColors.darkSurfaceHigh
          : KvColors.lightSurfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: kvSuperellipse(radius: KvRadii.dialog),
    ),
    sliderTheme: kvSliderTheme(
      scheme,
      surface: surface,
      track: (dark ? KvStatus.dark : KvStatus.light).track,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: menuFill,
      surfaceTintColor: Colors.transparent,
      shape: kvSuperellipse(radius: KvRadii.sheet),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: menuFill,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: dark ? 0.45 : 0.18),
      shape: menuShape,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(menuStyle: menuStyle),
    menuTheme: MenuThemeData(style: menuStyle),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: scheme.onPrimary,
      elevation: 6,
      shape: const CircleBorder(),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const CircleBorder()),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      indicatorShape: StadiumBorder(),
    ),
    filledButtonTheme: _neutralButtons(dark: dark),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? KvColors.darkSurfaceHigh : KvColors.lightSurfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(
        fontFamily: 'KeyvaultSans',
        color: scheme.onInverseSurface,
      ),
    ),
  );
}

FilledButtonThemeData _neutralButtons({required bool dark}) {
  return FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: dark ? const Color(0xFFE8E8E8) : const Color(0xFF1A1A1A),
      foregroundColor: dark ? Colors.black : Colors.white,
      disabledBackgroundColor: dark
          ? const Color(0xFF2A2A2A)
          : const Color(0xFFE4E4E4),
      disabledForegroundColor: dark
          ? const Color(0xFFBDBDBD)
          : const Color(0xFF4A4A4A),
    ),
  );
}

/// Frosted type on a transparent scaffold so the gradient shows through.
ThemeData liquidGlassTheme({
  required bool reduced,
  required Brightness brightness,
}) {
  final palette = glassPalette(brightness);
  final dark = brightness == Brightness.dark;
  final base = kvColorScheme(brightness);
  final scheme = base.copyWith(surface: Colors.transparent);
  final menuFill = dark ? kDarkGlassFill : Colors.white;
  final menuBorder = dark ? kDarkGlassHairline : const Color(0x1712141C);
  final menuShape = kvSuperellipse(
    radius: KvRadii.menu,
    side: BorderSide(color: menuBorder, width: 1),
  );
  final menuStyle = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(menuFill),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(6),
    shape: WidgetStatePropertyAll(menuShape),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: menuFill,
    cardColor: menuFill,
    fontFamily: 'KeyvaultSans',
    textTheme: kvTextTheme(scheme.onSurface, scheme.onSurfaceVariant),
    pageTransitionsTheme: kvPageTransitionsTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: kvTextTheme(
        scheme.onSurface,
        scheme.onSurfaceVariant,
      ).titleLarge,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: keyvaultStatusBar(brightness),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: kvSuperellipse(radius: KvRadii.dialog),
    ),
    sliderTheme: kvSliderTheme(
      scheme,
      surface: dark ? KvColors.darkSurface : KvColors.lightSurface,
      track: (dark ? KvStatus.dark : KvStatus.light).track,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: reduced
          ? (dark ? KvColors.darkSurfaceHigh : KvColors.lightSurfaceHigh)
          : menuFill,
      surfaceTintColor: Colors.transparent,
      shape: kvSuperellipse(radius: KvRadii.sheet),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: menuFill,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: menuShape,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(menuStyle: menuStyle),
    menuTheme: MenuThemeData(style: menuStyle),
    extensions: [
      VaultChrome(glass: true, reduced: reduced),
      dark ? KvStatus.dark : KvStatus.light,
    ],
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.primary,
      foregroundColor: dark ? Colors.black : Colors.white,
      elevation: 4,
    ),
    filledButtonTheme: _neutralButtons(dark: dark),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.onSurface,
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1A1A1A) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(
        fontFamily: 'KeyvaultSans',
        color: scheme.onInverseSurface,
      ),
    ),
  );
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );
  }
}

class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.score, required this.label});

  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final fill = switch (score) {
      0 || 1 => scheme.error,
      2 => status.warning,
      _ => status.success,
    };
    final reduce = MediaQuery.disableAnimationsOf(context);
    final fraction = (score.clamp(0, 4)) / 4;
    return Semantics(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  ColoredBox(
                    color: status.track,
                    child: const SizedBox.expand(),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: fraction),
                    duration: reduce ? Duration.zero : KvMotion.strength,
                    curve: KvMotion.easeOutStrong,
                    builder: (context, value, _) {
                      return Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AnimatedContainer(
                          duration: reduce ? Duration.zero : KvMotion.strength,
                          curve: KvMotion.easeOutStrong,
                          width: double.infinity,
                          child: FractionallySizedBox(
                            widthFactor: value.clamp(0.0, 1.0),
                            alignment: AlignmentDirectional.centerStart,
                            child: AnimatedContainer(
                              duration: reduce
                                  ? Duration.zero
                                  : KvMotion.strength,
                              curve: KvMotion.easeOutStrong,
                              height: 8,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: score == 0
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : fill,
            ),
          ),
        ],
      ),
    );
  }
}

bool repeatedPassword(String password) {
  final chars = password.characters.toList();
  if (chars.isEmpty) {
    return false;
  }
  if (chars.every((char) => char == chars.first)) {
    return true;
  }
  for (var size = 1; size <= 4; size++) {
    if (chars.length < size * 2 || chars.length % size != 0) {
      continue;
    }
    final block = chars.sublist(0, size).join();
    var same = true;
    for (var index = 0; index < chars.length; index += size) {
      if (chars.sublist(index, index + size).join() != block) {
        same = false;
        break;
      }
    }
    if (same) {
      return true;
    }
  }
  return false;
}

String? passwordFeedback(AppLocalizations l10n, String password, int score) {
  if (password.isEmpty) {
    return null;
  }
  if (password.characters.length < 12) {
    return l10n.passwordTooShort(12);
  }
  if (repeatedPassword(password)) {
    return l10n.passwordRepeated;
  }
  if (score < 3) {
    return l10n.passwordWeakScore;
  }
  return null;
}

String strengthLabel(AppLocalizations l10n, String password, int score) {
  if (password.isEmpty) {
    return l10n.strengthEmpty;
  }
  return switch (score) {
    0 || 1 => l10n.strengthWeak,
    2 => l10n.strengthFair,
    3 => l10n.strengthGood,
    _ => l10n.strengthStrong,
  };
}

String explainToken(AppLocalizations l10n, String? token, int minLength) {
  if (token == null || token.isEmpty) {
    return '';
  }
  if (token.startsWith('locked_out:')) {
    final seconds = int.tryParse(token.split(':').last) ?? 1;
    return l10n.lockedOut(seconds);
  }
  if (token.startsWith('invalid_input:')) {
    final stage = token.substring('invalid_input:'.length);
    return '${l10n.importInvalidFile} ($stage)';
  }
  return switch (token) {
    'wrong_password' => l10n.wrongPassword,
    'password_required' => l10n.passwordRequired,
    'hardware_required' => l10n.hardwareTapPrompt,
    'hardware_nfc_disabled' => l10n.hardwareNfcDisabled,
    'hardware_usb_denied' => l10n.hardwareUsbDenied,
    'hardware_unsupported' => l10n.hardwareUnsupported,
    'hardware_cancelled' => l10n.hardwareCancelled,
    'hardware_pin_required' => l10n.hardwarePinRequired,
    'hardware_pin_invalid' => l10n.hardwarePinInvalid,
    'damaged' => l10n.damagedVault,
    'tampered' => l10n.tamperedVault,
    'unsupported_version' => l10n.unsupportedVersion,
    'weak_password' => l10n.passwordWeakScore,
    'repeated_password' => l10n.passwordRepeated,
    'breached_password' => l10n.breachedPassword,
    'breach_unavailable' => l10n.breachUnavailable,
    'mismatch' => l10n.passwordsDoNotMatch,
    'totp_invalid' => l10n.totpInvalid,
    'title_required' => l10n.titleRequired,
    'biometric_unavailable' => l10n.biometricUnavailable,
    'biometric_lockout' => l10n.biometricLockout,
    'biometric_invalidated' => l10n.biometricInvalidated,
    'too_large' => l10n.sharingTooBig,
    'already_imported' => l10n.sharingAlreadyImported,
    'share_expired' => l10n.sharingExpired,
    'share_not_yet_valid' => l10n.sharingNotYetValid,
    'encrypted_bitwarden' => l10n.importBitwardenAccountEncrypted,
    'bitwarden_account_encrypted' => l10n.importBitwardenAccountEncrypted,
    'needs_password' => l10n.importUnlockTitle,
    'invalid_input' => l10n.importInvalidFile,
    'not_found' => l10n.restoreVaultMissing,
    _ => l10n.genericError,
  };
}
