import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Material 3 Expressive spring tokens. Spatial springs move layout;
/// effects springs drive opacity and small feedback.
class KvSprings {
  const KvSprings._();

  static const spatial = SpringDescription(
    mass: 1,
    stiffness: 240,
    damping: 25.4,
  );

  static const effects = SpringDescription(
    mass: 1,
    stiffness: 340,
    damping: 30.2,
  );

  /// Provisional press-release spring. Stiffness 600 / damping 49.
  static const press = SpringDescription(mass: 1, stiffness: 600, damping: 49);

  static const sheet = SpringDescription(
    mass: 1,
    stiffness: 190,
    damping: 23.2,
  );

  static const swipe = SpringDescription(
    mass: 0.9,
    stiffness: 270,
    damping: 25.6,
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
  @override
  void initState() {
    super.initState();
    _left.addListener(_tick);
    _top.addListener(_tick);
    _width.addListener(_tick);
    _height.addListener(_tick);
  }

  void _tick() {
    if (mounted) {
      setState(() {});
    }
  }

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
    _left
      ..removeListener(_tick)
      ..dispose();
    _top
      ..removeListener(_tick)
      ..dispose();
    _width
      ..removeListener(_tick)
      ..dispose();
    _height
      ..removeListener(_tick)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stretch = widget.reduceMotion
        ? 0.0
        : (_left.velocity.abs() / 820).clamp(0.0, 0.12);
    return Positioned(
      left: _left.value,
      top: _top.value,
      width: _width.value,
      height: _height.value,
      child: Transform(
        alignment: _left.velocity >= 0
            ? Alignment.centerLeft
            : Alignment.centerRight,
        transform: Matrix4.diagonal3Values(1 + stretch, 1, 1),
        child: widget.child,
      ),
    );
  }
}
