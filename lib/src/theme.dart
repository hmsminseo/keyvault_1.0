import 'package:keyvault/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

ThemeData keyvaultTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1B4332),
    brightness: brightness,
  );
  final surface = brightness == Brightness.light
      ? const Color(0xFFF4F1EA)
      : const Color(0xFF121614);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme.copyWith(surface: surface),
    scaffoldBackgroundColor: surface,
    fontFamily: 'KeyvaultSans',
    visualDensity: VisualDensity.standard,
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
    _ => l10n.genericError,
  };
}
