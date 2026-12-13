import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:material_ui/material_ui.dart';

/// Preview of Settings with the autofill service still off.
class AutofillSettingsPreview extends StatelessWidget {
  const AutofillSettingsPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.settingsAutofill)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          Text(l10n.autofillOnboardingBody),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 20,
            fill: Theme.of(context).brightness == Brightness.light
                ? const Color(0xF7FFFFFF)
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  title: Text(l10n.autofillSetService),
                  subtitle: Text(l10n.autofillSetServiceHelp),
                  value: false,
                  onChanged: (_) {},
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      l10n.autofillStatusOff,
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: false,
            title: Text(l10n.autofillAccessibility),
            subtitle: Text(l10n.autofillAccessibilityHelp),
            trailing: Text(l10n.comingSoon),
          ),
        ],
      ),
    );
  }
}

/// Sheet that explains how to turn the system service on.
class AutofillOnboardingPreview extends StatelessWidget {
  const AutofillOnboardingPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.bottomCenter,
        child: GlassPanel(
          radius: 28,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.autofillOnboardingTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.autofillOnboardingBody),
              const SizedBox(height: 16),
              Text(
                l10n.autofillOnboardingStep,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {},
                child: Text(l10n.autofillSetService),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Authentication screen shown before any secret is placed in a dataset.
class AutofillUnlockPreview extends StatelessWidget {
  const AutofillUnlockPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.autofillUnlockTitle)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            GlassPanel(
              radius: 28,
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Icon(Icons.fingerprint, size: 72),
                  const SizedBox(height: 16),
                  Text(
                    l10n.autofillUseFingerprint,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.autofillUnlockBody, textAlign: TextAlign.center),
                ],
              ),
            ),
            const Spacer(),
            TextButton(onPressed: () {}, child: Text(l10n.autofillUsePassword)),
          ],
        ),
      ),
    );
  }
}

class AutofillPickPreview extends StatelessWidget {
  const AutofillPickPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.autofillPickTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          _LoginCard(title: 'Example Bank', user: 'ada@example.com'),
          const SizedBox(height: 12),
          _LoginCard(title: 'Example Bank', user: 'work@example.com'),
        ],
      ),
    );
  }
}

class AutofillSavePreview extends StatelessWidget {
  const AutofillSavePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.autofillSaveTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.autofillSaveBody),
                const SizedBox(height: 12),
                Text(l10n.autofillSaveFor('Example Bank')),
                Text(
                  'ada@example.com',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    TextButton(onPressed: () {}, child: Text(l10n.cancel)),
                    TextButton(onPressed: () {}, child: Text(l10n.save)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AutofillSignerPreview extends StatelessWidget {
  const AutofillSignerPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.autofillSignerTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.autofillSignerBody),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {},
                  child: Text(l10n.autofillDontFill),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A stand-in for the inline suggestion Android draws above the keyboard.
class AutofillChipPreview extends StatelessWidget {
  const AutofillChipPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFFF4F6FA) : const Color(0xFFF7F8FB),
      body: Column(
        children: [
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(
                labelText: l10n.password,
                filled: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Material(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.key, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        l10n.autofillSuggestion,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 220,
            color: const Color(0xFFE8EAEE),
            alignment: Alignment.center,
            child: Text(
              'ABC',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: const Color(0xFF1A1A1A)),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({required this.title, required this.user});

  final String title;
  final String user;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                Text(user),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
