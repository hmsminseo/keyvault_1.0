import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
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
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2F6FED),
    brightness: brightness,
  );
  const surfaceDark = Color(0xFF000000);
  final surface = dark ? surfaceDark : const Color(0xFFF5F7FB);
  final primary = dark ? const Color(0xFFE8E8E8) : const Color(0xFF1A1A1A);
  final neutral = dark
      ? scheme.copyWith(
          primary: primary,
          onPrimary: Colors.black,
          surface: surfaceDark,
          surfaceTint: Colors.transparent,
          surfaceDim: surfaceDark,
          surfaceBright: const Color(0xFF1A1A1A),
          surfaceContainerLowest: surfaceDark,
          surfaceContainerLow: const Color(0xFF0A0A0A),
          surfaceContainer: const Color(0xFF121212),
          surfaceContainerHigh: const Color(0xFF1A1A1A),
          surfaceContainerHighest: const Color(0xFF242424),
          onSurface: Colors.white,
          onSurfaceVariant: const Color(0xFFC8C8C8),
          outline: const Color(0xFF8A8A8A),
          outlineVariant: const Color(0xFF3A3A3A),
          secondary: const Color(0xFFC8C8C8),
          onSecondary: Colors.black,
          secondaryContainer: const Color(0xFF242424),
          onSecondaryContainer: Colors.white,
          tertiary: const Color(0xFFC8C8C8),
          onTertiary: Colors.black,
          tertiaryContainer: const Color(0xFF242424),
          onTertiaryContainer: Colors.white,
          inverseSurface: Colors.white,
          onInverseSurface: Colors.black,
        )
      : scheme.copyWith(
          primary: primary,
          onPrimary: Colors.white,
          surface: surface,
          surfaceContainer: const Color(0xFFFFFFFF),
          secondary: const Color(0xFF3A3A3A),
          tertiary: const Color(0xFF3A3A3A),
        );
  return ThemeData(
    useMaterial3: true,
    colorScheme: neutral,
    scaffoldBackgroundColor: surface,
    fontFamily: 'KeyvaultSans',
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? surfaceDark : null,
      foregroundColor: dark ? Colors.white : null,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: keyvaultStatusBar(brightness),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF141414) : null,
      surfaceTintColor: Colors.transparent,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: dark ? Colors.black : Colors.white,
      elevation: 6,
    ),
    filledButtonTheme: _neutralButtons(dark: dark),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? Colors.white : const Color(0xFF1A1A1A),
        side: BorderSide(
          color: dark ? const Color(0xFF8A8A8A) : const Color(0xFF1A1A1A),
        ),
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
  final seeded = ColorScheme.fromSeed(
    seedColor: dark ? const Color(0xFF9E9E9E) : palette.primary,
    brightness: brightness,
  );
  final scheme = seeded.copyWith(
    primary: palette.primary,
    onPrimary: dark ? Colors.black : Colors.white,
    surface: Colors.transparent,
    surfaceTint: Colors.transparent,
    surfaceDim: dark ? Colors.black : seeded.surfaceDim,
    surfaceBright: dark ? const Color(0xFF1A1A1A) : seeded.surfaceBright,
    surfaceContainerLowest: dark ? Colors.black : seeded.surfaceContainerLowest,
    surfaceContainerLow: dark
        ? const Color(0xFF0A0A0A)
        : seeded.surfaceContainerLow,
    surfaceContainer: dark ? const Color(0xFF121212) : palette.tint,
    surfaceContainerHigh: dark
        ? const Color(0xFF141414)
        : const Color(0xFFF4F6FA),
    surfaceContainerHighest: dark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFFF4F6FA),
    onSurface: palette.onSurface,
    onSurfaceVariant: palette.onSurfaceVariant,
    outline: dark ? const Color(0xFF8A8A8A) : seeded.outline,
    outlineVariant: dark ? const Color(0xFF3A3A3A) : seeded.outlineVariant,
    secondary: dark ? const Color(0xFFC8C8C8) : seeded.secondary,
    onSecondary: dark ? Colors.black : seeded.onSecondary,
    secondaryContainer: dark
        ? const Color(0xFF242424)
        : seeded.secondaryContainer,
    onSecondaryContainer: dark ? Colors.white : seeded.onSecondaryContainer,
    tertiary: dark ? const Color(0xFFC8C8C8) : seeded.tertiary,
    onTertiary: dark ? Colors.black : seeded.onTertiary,
    tertiaryContainer: dark
        ? const Color(0xFF242424)
        : seeded.tertiaryContainer,
    onTertiaryContainer: dark ? Colors.white : seeded.onTertiaryContainer,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    fontFamily: 'KeyvaultSans',
    appBarTheme: AppBarTheme(
      backgroundColor: palette.appBar,
      foregroundColor: palette.onSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: keyvaultStatusBar(brightness),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    extensions: [VaultChrome(glass: true, reduced: reduced)],
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.primary,
      foregroundColor: dark ? Colors.black : Colors.white,
      elevation: 4,
    ),
    filledButtonTheme: _neutralButtons(dark: dark),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.onSurface,
        side: BorderSide(color: palette.onSurface.withValues(alpha: 0.45)),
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
    final fill = switch (score) {
      0 || 1 => scheme.error,
      2 => scheme.tertiary,
      _ => scheme.primary,
    };
    return Semantics(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Container(
                    height: 8,
                    margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 6),
                    decoration: BoxDecoration(
                      color: i < score ? fill : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label),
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
  return switch (token) {
    'wrong_password' => l10n.wrongPassword,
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
    _ => l10n.genericError,
  };
}
