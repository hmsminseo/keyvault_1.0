import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:material_ui/material_ui.dart';

/// One revealed swipe action. A null [onTrigger] disables that direction.
class KvSwipeAction {
  const KvSwipeAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTrigger,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Future<void> Function()? onTrigger;

  bool get enabled => onTrigger != null;
}

/// Rubber-band swipe on a vault row. Long-press and tap stay on the child.
class KvRubberSwipe extends StatefulWidget {
  const KvRubberSwipe({
    super.key,
    required this.child,
    required this.startAction,
    required this.endAction,
    this.enabled = true,
  });

  final Widget child;

  /// Revealed by swiping toward the end (right in LTR).
  final KvSwipeAction startAction;

  /// Revealed by swiping toward the start (left in LTR).
  final KvSwipeAction endAction;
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
  double _raw = 0;
  bool _armed = false;
  bool _busy = false;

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

  bool get _swipeRightEnabled => widget.startAction.enabled;
  bool get _swipeLeftEnabled => widget.endAction.enabled;

  void _onUpdate(DragUpdateDetails details) {
    if (!widget.enabled || _busy) {
      return;
    }
    _raw += details.delta.dx * 1.15;
    if (_raw > 0 && !_swipeRightEnabled) {
      _raw = 0;
    }
    if (_raw < 0 && !_swipeLeftEnabled) {
      _raw = 0;
    }
    _drag.value = _rubber(_raw).clamp(-_limit, _limit);
    final crossed = _drag.value.abs() >= _threshold;
    if (crossed && !_armed) {
      _armed = true;
      HapticFeedback.selectionClick();
    } else if (!crossed) {
      _armed = false;
    }
  }

  Future<void> _commit(KvSwipeAction action) async {
    final trigger = action.onTrigger;
    if (trigger == null || _busy) {
      return;
    }
    _busy = true;
    HapticFeedback.mediumImpact();
    try {
      await trigger();
    } finally {
      _busy = false;
    }
  }

  Future<void> _close({double velocity = 0}) async {
    _armed = false;
    _raw = 0;
    if (!mounted || kvReduceMotion(context)) {
      if (mounted) {
        _drag.value = 0;
      }
      return;
    }
    try {
      await kvSpringTo(_drag, 0, spring: KvSprings.swipe, velocity: velocity);
    } catch (_) {
      if (mounted) {
        _drag.value = 0;
      }
    }
  }

  Future<void> _onEnd(DragEndDetails details) async {
    if (!widget.enabled) {
      return;
    }
    final value = _drag.value;
    if (value >= _threshold && widget.startAction.enabled) {
      await _commit(widget.startAction);
    } else if (value <= -_threshold && widget.endAction.enabled) {
      await _commit(widget.endAction);
    }
    await _close(velocity: details.primaryVelocity ?? 0);
  }

  Future<void> _tapAction(KvSwipeAction action) async {
    if (_drag.value.abs() < 2) {
      return;
    }
    await _commit(action);
    await _close();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onHorizontalDragUpdate: _onUpdate,
      onHorizontalDragEnd: _onEnd,
      onHorizontalDragCancel: () {
        _close();
      },
      child: AnimatedBuilder(
        animation: _drag,
        builder: (context, child) {
          final dx = kvReduceMotion(context) ? 0.0 : _drag.value;
          final revealing = dx.abs() > 2;
          final action = dx >= 0 ? widget.startAction : widget.endAction;
          return ClipRect(
            child: Stack(
              children: [
                if (revealing && action.enabled)
                  Positioned.fill(
                    child: ColoredBox(
                      key: const Key('kv-swipe-backdrop'),
                      color: dark
                          ? const Color(0xFF101012)
                          : const Color(0xFFF4F6FA),
                      child: Align(
                        alignment: dx >= 0
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Opacity(
                            opacity: (dx.abs() / _threshold).clamp(0, 1),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                key: Key(
                                  dx >= 0
                                      ? 'kv-swipe-start-action'
                                      : 'kv-swipe-end-action',
                                ),
                                onTap: () => _tapAction(action),
                                borderRadius: BorderRadius.circular(999),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: action.color.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: action.color),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          action.icon,
                                          size: 18,
                                          color: action.color,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          action.label,
                                          style: TextStyle(color: action.color),
                                        ),
                                      ],
                                    ),
                                  ),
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
