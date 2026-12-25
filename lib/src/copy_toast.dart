import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_shader.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Top-of-screen capsule used for copy and cache confirmations.
class CopyToastBanner extends StatefulWidget {
  const CopyToastBanner({super.key, required this.message});

  final String message;

  @override
  State<CopyToastBanner> createState() => _CopyToastBannerState();
}

class _CopyToastBannerState extends State<CopyToastBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: KvMotion.checkPop,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kvReduceMotion(context)) {
      _pop.value = 1;
    } else if (_pop.value == 0 && !_pop.isAnimating) {
      _pop.forward();
    }
  }

  @override
  void didUpdateWidget(covariant CopyToastBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) {
      if (kvReduceMotion(context)) {
        _pop.value = 1;
      } else {
        _pop.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? const Color(0xF2161616) : const Color(0xF7FFFFFF);
    final border = dark ? const Color(0x33FFFFFF) : const Color(0x1F000000);
    final text = dark ? Colors.white : const Color(0xFF12141C);
    final reduce = kvReduceMotion(context);
    final curved = CurvedAnimation(parent: _pop, curve: KvMotion.easeOutSnappy);
    return KvGleam(
      play: widget.message.hashCode,
      child: Semantics(
        liveRegion: true,
        label: widget.message,
        child: Material(
          color: Colors.transparent,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: dark
                      ? const Color(0x66000000)
                      : const Color(0x1A000000),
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
                  ScaleTransition(
                    scale: reduce
                        ? const AlwaysStoppedAnimation(1)
                        : Tween<double>(begin: 0.92, end: 1).animate(curved),
                    child: FadeTransition(
                      opacity: curved,
                      child: Icon(
                        Icons.check_rounded,
                        key: const Key('copy-toast-check'),
                        size: 18,
                        color: KvStatus.of(context).success,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      widget.message,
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
      ),
    );
  }
}
