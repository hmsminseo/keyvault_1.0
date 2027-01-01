import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/kv_segmented.dart';
import 'package:keyvault/src/kv_slider.dart';
import 'package:keyvault/src/kv_tokens.dart';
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
        KvSegmented<bool>(
          showCheck: true,
          segments: [
            KvSegment(value: false, label: l10n.passwordMode),
            KvSegment(value: true, label: l10n.passphraseMode),
          ],
          selected: settings.passphrase,
          onChanged: (value) {
            settings.passphrase = value;
            onEdited();
            onCommit();
          },
        ),
        const SizedBox(height: 12),
        if (settings.passphrase) ...[
          Text('${l10n.wordCount}: ${settings.words}'),
          KvSlider(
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
          Row(
            children: [
              Text(l10n.lengthLabel),
              const Spacer(),
              SizedBox(
                width: 36,
                child: Text(
                  '${settings.length}',
                  textAlign: TextAlign.end,
                  style: kvMono(context, size: 16, weight: FontWeight.w600)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
              const SizedBox(width: 6),
              Text(l10n.lengthCharactersSuffix),
            ],
          ),
          Row(
            children: [
              Text('8', style: Theme.of(context).textTheme.bodySmall),
              Expanded(
                child: KvSlider(
                  value: settings.length.toDouble(),
                  min: 8,
                  max: 64,
                  divisions: 56,
                  label: l10n.lengthCharacters(settings.length),
                  detents: KvSliderTokens.detents,
                  onChanged: (value) {
                    settings.length = value.round();
                    onEdited();
                  },
                  onChangeEnd: (_) => onCommit(),
                ),
              ),
              Text('64', style: Theme.of(context).textTheme.bodySmall),
            ],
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
