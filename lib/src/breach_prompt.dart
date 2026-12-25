import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

/// `true` means check, `false` means continue without a network call,
/// `null` means the dialog was dismissed.
Future<bool?> offerBreachCheck(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return kvShowDialog<bool>(
    context: context,
    builder: (context) => GlassDialog(
      title: Text(l10n.breachOfferTitle),
      content: Text(l10n.breachOfferBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.breachNotNow),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.breachCheck),
        ),
      ],
    ),
  );
}
