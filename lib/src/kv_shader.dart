import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the aurora fragment program once. Headless tests fall back to a
/// [CustomPainter] when [ui.FragmentProgram] cannot compile the asset.
class KvAuroraProgram {
  KvAuroraProgram._();

  static ui.FragmentProgram? program;
  static bool failed = false;
  static Future<void>? _pending;

  static Future<void> ensureLoaded() {
    if (program != null || failed) {
      return Future<void>.value();
    }
    return _pending ??= () async {
      try {
        program = await ui.FragmentProgram.fromAsset('shaders/kv_aurora.frag');
      } catch (_) {
        failed = true;
      }
    }();
  }
}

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
    KvAuroraProgram.ensureLoaded().then((_) {
      if (mounted) {
        setState(() {});
      }
    });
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
    if (!vaultGlass(context)) {
      return widget.child;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        final paint = IgnorePointer(
          child: CustomPaint(
            painter: KvAuroraPainter(
              time: _loop.value,
              dark: dark,
              program: KvAuroraProgram.program,
            ),
          ),
        );
        if (widget.featured) {
          return ClipRRect(
            key: const Key('kv-glass-sheen'),
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned.fill(child: paint),
                child!,
              ],
            ),
          );
        }
        return SizedBox(
          key: const Key('kv-unlock-shader'),
          width: widget.size,
          height: widget.size,
          child: ClipOval(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(child: paint),
                child!,
              ],
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class KvAuroraPainter extends CustomPainter {
  const KvAuroraPainter({
    required this.time,
    required this.dark,
    required this.program,
  });

  final double time;
  final bool dark;
  final ui.FragmentProgram? program;

  @override
  void paint(Canvas canvas, Size size) {
    final shaderProgram = program;
    if (shaderProgram != null) {
      final shader = shaderProgram.fragmentShader()
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, time)
        ..setFloat(3, dark ? 1 : 0);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
      return;
    }
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.48;
    final pulse = 0.86 + 0.14 * math.sin(time * math.pi * 2);
    final glow = Paint()
      ..shader = ui.Gradient.radial(
        center,
        radius * pulse,
        [
          (dark ? const Color(0x66B8C4E0) : const Color(0x55FFFFFF)),
          (dark ? const Color(0x228A7A62) : const Color(0x22C8B89A)),
          const Color(0x00000000),
        ],
        const [0, 0.46, 1],
      );
    canvas.drawCircle(center, radius * pulse, glow);
    final sheen = Paint()
      ..shader = ui.Gradient.linear(
        Offset(size.width * (time - 0.2), 0),
        Offset(size.width * (time + 0.25), size.height),
        [
          const Color(0x00FFFFFF),
          dark ? const Color(0x22FFFFFF) : const Color(0x18FFFFFF),
          const Color(0x00FFFFFF),
        ],
        const [0.0, 0.5, 1.0],
      );
    canvas.drawCircle(center, radius * pulse, sheen);
  }

  @override
  bool shouldRepaint(covariant KvAuroraPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.dark != dark ||
        oldDelegate.program != program;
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
