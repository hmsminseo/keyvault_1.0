import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:material_ui/material_ui.dart';

/// Shared generator controls. Calls [onCommit] after a choice is finished
/// so the caller can ask Rust for a new password.
class GeneratorControls extends StatelessWidget {
  const GeneratorControls({
    super.key,
    required this.settings,
    required this.onEdited,
    required this.onCommit,
  });

  final GeneratorSettings settings;
  final VoidCallback onEdited;
  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(l10n.passwordMode)),
            ButtonSegment(value: true, label: Text(l10n.passphraseMode)),
          ],
          selected: {settings.passphrase},
          onSelectionChanged: (value) {
            settings.passphrase = value.first;
            onEdited();
            onCommit();
          },
        ),
        const SizedBox(height: 12),
        if (settings.passphrase) ...[
          Text('${l10n.wordCount}: ${settings.words}'),
          Slider(
            value: settings.words.toDouble(),
            min: 4,
            max: 12,
            divisions: 8,
            label: '${settings.words}',
            onChanged: (value) {
              settings.words = value.round();
              onEdited();
            },
            onChangeEnd: (_) => onCommit(),
          ),
          TextFormField(
            initialValue: settings.separator,
            decoration: InputDecoration(labelText: l10n.separator),
            onChanged: (value) {
              settings.separator = value;
              onEdited();
            },
            onFieldSubmitted: (_) => onCommit(),
          ),
        ] else ...[
          Text('${l10n.lengthLabel}: ${settings.length}'),
          Slider(
            value: settings.length.toDouble(),
            min: 8,
            max: 64,
            divisions: 56,
            label: '${settings.length}',
            onChanged: (value) {
              settings.length = value.round();
              onEdited();
            },
            onChangeEnd: (_) => onCommit(),
          ),
          _set(
            l10n.lowercase,
            settings.lower,
            (value) => settings.lower = value,
          ),
          _set(
            l10n.uppercase,
            settings.upper,
            (value) => settings.upper = value,
          ),
          _set(
            l10n.digits,
            settings.digits,
            (value) => settings.digits = value,
          ),
          _set(
            l10n.symbols,
            settings.symbols,
            (value) => settings.symbols = value,
          ),
          _set(
            l10n.excludeAmbiguous,
            settings.excludeAmbiguous,
            (value) => settings.excludeAmbiguous = value,
          ),
        ],
      ],
    );
  }

  Widget _set(String label, bool value, void Function(bool) assign) {
    return CheckboxListTile(
      value: value,
      onChanged: (next) {
        assign(next ?? false);
        onEdited();
        onCommit();
      },
      title: Text(label),
      contentPadding: EdgeInsets.zero,
    );
  }
}
