import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Material 3 Expressive spring tokens. Spatial springs move layout;
/// effects springs drive opacity and small feedback.
class KvSprings {
  const KvSprings._();

  static const spatial = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 28,
  );

  static const effects = SpringDescription(
    mass: 1,
    stiffness: 520,
    damping: 34,
  );

  static const press = SpringDescription(
    mass: 0.7,
    stiffness: 640,
    damping: 28,
  );

  static const sheet = SpringDescription(mass: 1, stiffness: 280, damping: 30);

  static const swipe = SpringDescription(
    mass: 0.9,
    stiffness: 420,
    damping: 26,
  );
}

/// Drives [controller] toward [target] with a spring, keeping current velocity
/// so an interrupted tap or swipe stays continuous.
TickerFuture kvSpringTo(
  AnimationController controller,
  double target, {
  SpringDescription spring = KvSprings.spatial,
  double? velocity,
}) {
  return controller.animateWith(
    SpringSimulation(
      spring,
      controller.value,
      target,
      velocity ?? controller.velocity,
    ),
  );
}

/// Layout box whose left/top/width/height follow independent spatial springs.
class KvSpringRect extends StatefulWidget {
  const KvSpringRect({
    super.key,
    required this.rect,
    required this.child,
    this.reduceMotion = false,
  });

  final Rect rect;
  final Widget child;
  final bool reduceMotion;

  @override
  State<KvSpringRect> createState() => _KvSpringRectState();
}

class _KvSpringRectState extends State<KvSpringRect>
    with TickerProviderStateMixin {
  late final AnimationController _left = AnimationController.unbounded(
    vsync: this,
    value: widget.rect.left,
  );
  late final AnimationController _top = AnimationController.unbounded(
    vsync: this,
    value: widget.rect.top,
  );
  late final AnimationController _width = AnimationController.unbounded(
    vsync: this,
    value: widget.rect.width,
  );
  late final AnimationController _height = AnimationController.unbounded(
    vsync: this,
    value: widget.rect.height,
  );

  @override
  void didUpdateWidget(covariant KvSpringRect oldWidget) {
    super.didUpdateWidget(oldWidget);
    _go(_left, widget.rect.left);
    _go(_top, widget.rect.top);
    _go(_width, widget.rect.width);
    _go(_height, widget.rect.height);
  }

  void _go(AnimationController controller, double target) {
    if (widget.reduceMotion) {
      controller.value = target;
      return;
    }
    kvSpringTo(controller, target, spring: KvSprings.spatial);
  }

  @override
  void dispose() {
    _left.dispose();
    _top.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_left, _top, _width, _height]),
      builder: (context, child) {
        return Positioned(
          left: _left.value,
          top: _top.value,
          width: _width.value,
          height: _height.value,
          child: child!,
        );
      },
      child: widget.child,
    );
  }
}
