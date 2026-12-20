import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Top-of-screen capsule used for copy and cache confirmations.
class CopyToastBanner extends StatelessWidget {
  const CopyToastBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? const Color(0xF2161616) : const Color(0xF7FFFFFF);
    final border = dark ? const Color(0x33FFFFFF) : const Color(0x1F000000);
    final text = dark ? Colors.white : const Color(0xFF12141C);
    return Semantics(
      liveRegion: true,
      label: message,
      child: Material(
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1),
            boxShadow: [
              BoxShadow(
                color: dark ? const Color(0x66000000) : const Color(0x1A000000),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: KvStatus.of(context).success,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: text),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
