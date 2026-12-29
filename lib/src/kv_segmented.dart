import 'package:flutter/services.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

class KvSegment<T> {
  const KvSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Stadium segmented control from the 1.0 polish spec.
class KvSegmented<T> extends StatefulWidget {
  const KvSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.showCheck = false,
  });

  final List<KvSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool showCheck;

  @override
  State<KvSegmented<T>> createState() => _KvSegmentedState<T>();
}

class _KvSegmentedState<T> extends State<KvSegmented<T>> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  int get _index {
    final index = widget.segments.indexWhere(
      (segment) => segment.value == widget.selected,
    );
    return index < 0 ? 0 : index;
  }

  void _move(int delta) {
    final next = (_index + delta).clamp(0, widget.segments.length - 1);
    if (next != _index) {
      widget.onChanged(widget.segments[next].value);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _move(rtl ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _move(rtl ? 1 : -1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = kvReduceMotion(context);
    final count = widget.segments.length;
    final align = count <= 1 ? 0.0 : -1 + (2 * _index / (count - 1));
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: SizedBox(
        height: 48,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: scheme.outline)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(KvRadii.segmentInset),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: reduce ? Duration.zero : KvMotion.short,
                  curve: KvMotion.standard,
                  alignment: AlignmentDirectional(align, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.secondaryContainer,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(
                            KvRadii.segmentThumb,
                          ),
                          side: BorderSide(color: scheme.onSurface, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final segment in widget.segments)
                      Expanded(
                        child: _SegmentButton<T>(
                          segment: segment,
                          selected: segment.value == widget.selected,
                          showCheck: widget.showCheck,
                          onTap: () {
                            _focus.requestFocus();
                            widget.onChanged(segment.value);
                          },
                        ),
                      ),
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

class _SegmentButton<T> extends StatelessWidget {
  const _SegmentButton({
    required this.segment,
    required this.selected,
    required this.showCheck,
    required this.onTap,
  });

  final KvSegment<T> segment;
  final bool selected;
  final bool showCheck;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: segment.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected && showCheck) ...[
                Icon(Icons.check, size: 16, color: color),
                const SizedBox(width: 4),
              ] else if (segment.icon != null) ...[
                Icon(segment.icon, size: 16, color: color),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  segment.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
