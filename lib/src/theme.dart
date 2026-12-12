import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:material_ui/material_ui.dart';

ThemeData keyvaultTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2F6FED),
    brightness: brightness,
  );
  final surface = dark ? const Color(0xFF0C0D10) : const Color(0xFFF5F7FB);
  final primary = dark ? const Color(0xFF4C8DFF) : const Color(0xFF1D5BDB);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme.copyWith(
      primary: primary,
      surface: surface,
      surfaceContainer: dark
          ? const Color(0xFF16181D)
          : const Color(0xFFFFFFFF),
    ),
    scaffoldBackgroundColor: surface,
    fontFamily: 'KeyvaultSans',
    visualDensity: VisualDensity.standard,
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: dark ? const Color(0xFF04101F) : Colors.white,
      elevation: 6,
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
  final scheme =
      ColorScheme.fromSeed(
        seedColor: dark ? const Color(0xFF8EB4FF) : palette.primary,
        brightness: brightness,
      ).copyWith(
        primary: palette.primary,
        onPrimary: dark ? const Color(0xFF0C1224) : Colors.white,
        surface: Colors.transparent,
        surfaceTint: Colors.transparent,
        surfaceContainer: palette.tint,
        surfaceContainerLow: palette.tint,
        surfaceContainerHigh: dark ? palette.tint : const Color(0xFFF4F6FA),
        surfaceContainerHighest: dark
            ? const Color(0xFF24304A)
            : const Color(0xFFF4F6FA),
        onSurface: palette.onSurface,
        onSurfaceVariant: palette.onSurfaceVariant,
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
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
    extensions: [VaultChrome(glass: true, reduced: reduced)],
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.primary,
      foregroundColor: dark ? const Color(0xFF0C1224) : Colors.white,
      elevation: 4,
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
    'weak_password' => l10n.passwordTooShort(minLength),
    'mismatch' => l10n.passwordsDoNotMatch,
    'totp_invalid' => l10n.totpInvalid,
    'title_required' => l10n.titleRequired,
    'biometric_unavailable' => l10n.biometricUnavailable,
    'biometric_lockout' => l10n.biometricLockout,
    'biometric_invalidated' => l10n.biometricInvalidated,
    _ => l10n.genericError,
  };
}
