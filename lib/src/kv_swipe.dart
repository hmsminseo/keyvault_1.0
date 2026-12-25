import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:material_ui/material_ui.dart';

/// Rubber-band swipe on a vault row. Right copies, left favorites.
/// Long-press and tap stay on the child.
class KvRubberSwipe extends StatefulWidget {
  const KvRubberSwipe({
    super.key,
    required this.child,
    required this.copyLabel,
    required this.favoriteLabel,
    required this.onCopy,
    required this.onFavorite,
    this.enabled = true,
  });

  final Widget child;
  final String copyLabel;
  final String favoriteLabel;
  final Future<void> Function() onCopy;
  final VoidCallback onFavorite;
  final bool enabled;

  @override
  State<KvRubberSwipe> createState() => _KvRubberSwipeState();
}

class _KvRubberSwipeState extends State<KvRubberSwipe>
    with SingleTickerProviderStateMixin {
  static const _limit = 92.0;
  static const _threshold = 56.0;

  late final AnimationController _drag = AnimationController.unbounded(
    vsync: this,
  );
  bool _armed = false;

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  double _rubber(double dx) {
    final sign = dx.sign;
    final mag = dx.abs();
    return sign * _limit * (1 - math.exp(-mag / _limit));
  }

  void _onUpdate(DragUpdateDetails details) {
    if (!widget.enabled) {
      return;
    }
    final next = _rubber(_drag.value + details.delta.dx * 1.15);
    _drag.value = next.clamp(-_limit, _limit);
    final crossed = _drag.value.abs() >= _threshold;
    if (crossed && !_armed) {
      _armed = true;
      HapticFeedback.selectionClick();
    } else if (!crossed) {
      _armed = false;
    }
  }

  Future<void> _onEnd(DragEndDetails details) async {
    if (!widget.enabled) {
      return;
    }
    final value = _drag.value;
    if (value >= _threshold) {
      await widget.onCopy();
    } else if (value <= -_threshold) {
      widget.onFavorite();
    }
    _armed = false;
    if (!mounted || kvReduceMotion(context)) {
      _drag.value = 0;
      return;
    }
    await kvSpringTo(
      _drag,
      0,
      spring: KvSprings.swipe,
      velocity: details.primaryVelocity ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onHorizontalDragUpdate: _onUpdate,
      onHorizontalDragEnd: _onEnd,
      onHorizontalDragCancel: () {
        _armed = false;
        if (kvReduceMotion(context)) {
          _drag.value = 0;
        } else {
          kvSpringTo(_drag, 0, spring: KvSprings.swipe);
        }
      },
      child: AnimatedBuilder(
        animation: _drag,
        builder: (context, child) {
          final dx = kvReduceMotion(context) ? 0.0 : _drag.value;
          final revealing = dx.abs() > 2;
          return ClipRect(
            child: Stack(
              children: [
                if (revealing)
                  Positioned.fill(
                    child: ColoredBox(
                      key: const Key('kv-swipe-backdrop'),
                      color: dark
                          ? const Color(0xFF101012)
                          : const Color(0xFFF4F6FA),
                      child: Align(
                        alignment: dx >= 0
                            ? AlignmentDirectional.centerStart
                            : AlignmentDirectional.centerEnd,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Opacity(
                            opacity: (dx.abs() / _threshold).clamp(0, 1),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                child: Text(
                                  dx >= 0
                                      ? widget.copyLabel
                                      : widget.favoriteLabel,
                                  style: TextStyle(color: scheme.onSurface),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(offset: Offset(dx, 0), child: child),
              ],
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}
