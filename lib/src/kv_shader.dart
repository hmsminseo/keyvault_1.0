import 'package:flutter_animate/flutter_animate.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Subtle Liquid Glass aurora / specular sheen. Zero-cost when glass is off.
class KvAuroraLayer extends StatefulWidget {
  const KvAuroraLayer({
    super.key,
    required this.child,
    this.size = 168,
    this.featured = false,
  });

  final Widget child;
  final double size;
  final bool featured;

  @override
  State<KvAuroraLayer> createState() => _KvAuroraLayerState();
}

class _KvAuroraLayerState extends State<KvAuroraLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: KvMotion.aura,
  );

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final live =
        vaultGlass(context) &&
        kvLoopingMotion(context) &&
        !kvReduceMotion(context);
    if (live) {
      if (!_loop.isAnimating) {
        _loop.repeat();
      }
    } else {
      _loop
        ..stop()
        ..value = 0.42;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Specular gleam used on regenerate and copy feedback.
class KvGleam extends StatefulWidget {
  const KvGleam({
    super.key,
    required this.child,
    required this.play,
    this.enabled = true,
  });

  final Widget child;
  final int play;
  final bool enabled;

  @override
  State<KvGleam> createState() => _KvGleamState();
}

class _KvGleamState extends State<KvGleam> with SingleTickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    duration: KvMotion.gleam,
  );

  @override
  void didUpdateWidget(covariant KvGleam oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play != oldWidget.play && widget.play > 0) {
      _start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.play > 0 && _play.value == 0 && !_play.isAnimating) {
      _start();
    }
  }

  void _start() {
    if (!widget.enabled ||
        kvReduceMotion(context) ||
        !kvLoopingMotion(context)) {
      _play.value = 1;
      return;
    }
    _play.forward(from: 0);
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled ||
        widget.play <= 0 ||
        kvReduceMotion(context) ||
        !kvLoopingMotion(context)) {
      return widget.child;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return widget.child
        .animate(
          key: ValueKey('kv-gleam-${widget.play}'),
          controller: _play,
          autoPlay: false,
        )
        .shimmer(
          duration: KvMotion.gleam.inMilliseconds.ms,
          color: dark ? const Color(0x66FFFFFF) : const Color(0x55FFFFFF),
          angle: 0.6,
        );
  }
}

/// Unlock burst: padlock shackle opens and a ring wave pulses outward.
class KvUnlockBurst extends StatefulWidget {
  const KvUnlockBurst({super.key, required this.play, this.onCompleted});

  final bool play;
  final VoidCallback? onCompleted;

  @override
  State<KvUnlockBurst> createState() => _KvUnlockBurstState();
}

class _KvUnlockBurstState extends State<KvUnlockBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: KvMotion.unlockBurst,
  );
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _burst.addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _finished) {
      return;
    }
    _finished = true;
    if (mounted) {
      setState(() {});
    }
    widget.onCompleted?.call();
  }

  @override
  void didUpdateWidget(covariant KvUnlockBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play && !oldWidget.play) {
      _finished = false;
      if (kvReduceMotion(context)) {
        _burst.value = 1;
        _onStatus(AnimationStatus.completed);
      } else {
        _burst.forward(from: 0);
      }
    } else if (!widget.play && oldWidget.play) {
      _burst.stop();
      _burst.value = 0;
      _finished = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.play && _burst.value == 0 && !_burst.isAnimating && !_finished) {
      if (kvReduceMotion(context)) {
        _burst.value = 1;
        _onStatus(AnimationStatus.completed);
      } else {
        _burst.forward();
      }
    }
  }

  @override
  void dispose() {
    _burst
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.play || _finished) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _burst,
        builder: (context, _) {
          final t = KvMotion.easeOutStrong.transform(_burst.value);
          if (t >= 1) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            key: const Key('kv-unlock-burst'),
            painter: _UnlockBurstPainter(
              t: t,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _UnlockBurstPainter extends CustomPainter {
  const _UnlockBurstPainter({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.28);
    final fade = (1 - t).clamp(0.0, 1.0);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4 * fade
      ..color = color.withValues(alpha: 0.28 * fade);
    canvas.drawCircle(center, 26 + 62 * t, ring);
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * fade
      ..color = color.withValues(alpha: 0.16 * fade);
    canvas.drawCircle(center, 18 + 78 * t, ripple);

    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center.translate(0, 10), width: 28, height: 22),
      const Radius.circular(5),
    );
    final fill = Paint()..color = color.withValues(alpha: 0.72 * fade);
    canvas.drawRRect(body, fill);

    final shackle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.9 * fade);
    final open = 10.0 * t;
    final path = Path()
      ..moveTo(center.dx - 8, center.dy + 2)
      ..arcToPoint(
        Offset(center.dx + 8, center.dy + 2 - open),
        radius: const Radius.circular(9),
        clockwise: true,
      );
    canvas.drawPath(path, shackle);
  }

  @override
  bool shouldRepaint(covariant _UnlockBurstPainter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.color != color;
  }
}
