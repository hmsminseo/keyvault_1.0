import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:keyvault/src/svg_path.dart';
import 'package:material_ui/material_ui.dart';

/// Harris's clean redraw of the maker's mark. View box is 405.5 by 468.
/// One filled polygon. The traced outline in `assets/brand/mh2_mark.svg` is
/// kept as a reference and is not painted.
const String kMh2MarkSvgPath =
    'M132.00,427.00 L132.00,386.50 L202.50,427.50 L267.50,387.00 L267.50,343.50 L278.00,324.00 L370.50,227.00 L370.50,137.00 L202.50,40.50 L35.00,137.00 L35.00,326.50 L68.00,343.50 L68.00,140.50 L140.50,221.00 L218.50,132.00 L218.50,217.00 L280.00,217.00 L280.50,112.00 L344.00,154.50 L344.00,187.50 L313.00,167.50 L313.00,240.50 L280.50,285.00 L279.50,251.50 L218.50,251.00 L218.50,390.50 L203.50,400.50 L181.50,386.50 L181.50,226.50 L141.00,274.50 L104.50,232.50 L104.50,404.00 L0.00,351.00 L0.00,117.00 L202.50,0.00 L405.50,117.00 L405.50,224.50 L312.50,337.00 L310.00,341.00 L304.00,357.50 L304.00,365.50 L370.50,326.50 L370.50,308.00 L405.50,280.00 L405.50,351.00 L202.50,468.00 Z';

const double kMh2ViewWidth = 405.5;
const double kMh2ViewHeight = 468;

const Duration kMh2MarkDuration = Duration(milliseconds: 1200);

final ui.Path kMh2MarkPath = parseSvgPathData(kMh2MarkSvgPath);

final List<ui.PathMetric> kMh2MarkMetrics = kMh2MarkPath
    .computeMetrics()
    .toList();

/// How far the outline has been traced, from 0 to 1.
double mh2StrokeDraw(double progress) => (progress / 0.48).clamp(0.0, 1.0);

/// Outline opacity. Zero before the animation ends so the stroke cannot
/// widen the settled mark.
double mh2StrokeOpacity(double progress) {
  if (progress <= 0.48) {
    return progress <= 0 ? 0 : 1;
  }
  if (progress >= 0.70) {
    return 0;
  }
  return 1 - ((progress - 0.48) / 0.22);
}

/// Solid fill. Fully opaque well before the last frame.
double mh2FillOpacity(double progress) {
  if (progress <= 0.40) {
    return 0;
  }
  if (progress >= 0.68) {
    return 1;
  }
  return (progress - 0.40) / 0.28;
}

/// One sheen, gone before the end so the last frame has no tint.
double mh2SheenOpacity(double progress) {
  const start = 0.66;
  const end = 0.90;
  if (progress <= start || progress >= end) {
    return 0;
  }
  final u = (progress - start) / (end - start);
  return math.sin(u * math.pi) * 0.34;
}

/// Small animated maker's mark. Decorative only: it never blocks unlock.
class Mh2Mark extends StatefulWidget {
  const Mh2Mark({super.key, this.height = 40, this.freezeAt, this.color});

  final double height;

  /// Optional paint colour. Unlock uses a subtle grey.
  final Color? color;

  /// When set, the draw stays at this progress. Screenshots use it.
  final double? freezeAt;

  @override
  State<Mh2Mark> createState() => Mh2MarkState();
}

class Mh2MarkState extends State<Mh2Mark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: kMh2MarkDuration,
  );

  double get progress => _progress;

  double _progress = 0;

  @override
  void initState() {
    super.initState();
    final frozen = widget.freezeAt ?? _envFreeze();
    if (frozen != null) {
      _progress = frozen.clamp(0, 1);
      _controller.value = _progress;
      return;
    }
    _controller.addListener(() {
      setState(() => _progress = _controller.value);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.freezeAt != null || _envFreeze() != null) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      _progress = 1;
      return;
    }
    if (_controller.value == 0 && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color =
        widget.color ?? (dark ? Colors.white : const Color(0xFF111111));
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final heightPx = math.max(1, (widget.height * dpr).round());
    final widthPx = math.max(
      1,
      (heightPx * kMh2ViewWidth / kMh2ViewHeight).round(),
    );
    return Semantics(
      label: 'MH_2',
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size(widthPx / dpr, heightPx / dpr),
          painter: _Mh2MarkPainter(
            progress: _progress,
            color: color,
            devicePixelRatio: dpr,
          ),
        ),
      ),
    );
  }
}

double? _envFreeze() {
  final raw = Platform.environment['KEYVAULT_MARK_T'];
  if (raw == null || raw.isEmpty) {
    return null;
  }
  return double.tryParse(raw);
}

class _Mh2MarkPainter extends CustomPainter {
  const _Mh2MarkPainter({
    required this.progress,
    required this.color,
    required this.devicePixelRatio,
  });

  final double progress;
  final Color color;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final matrix = canvas.getTransform();
    final originX = matrix[12];
    final originY = matrix[13];
    final dpr = devicePixelRatio <= 0 ? 1.0 : devicePixelRatio;
    final heightPx = math.max(1, (size.height * dpr).round());
    final widthPx = math.max(
      1,
      (heightPx * kMh2ViewWidth / kMh2ViewHeight).round(),
    );
    final drawW = widthPx / dpr;
    final drawH = heightPx / dpr;
    final left = (size.width - drawW) / 2;
    final top = (size.height - drawH) / 2;
    final snappedLeft = ((originX + left) * dpr).round() / dpr - originX;
    final snappedTop = ((originY + top) * dpr).round() / dpr - originY;
    canvas.save();
    canvas.translate(snappedLeft, snappedTop);
    canvas.scale(drawW / kMh2ViewWidth, drawH / kMh2ViewHeight);
    final scale = drawH / kMh2ViewHeight;

    final settled = progress >= 1;
    if (!settled) {
      final strokeOpacity = mh2StrokeOpacity(progress);
      if (strokeOpacity > 0) {
        final total = kMh2MarkMetrics.fold<double>(
          0,
          (sum, metric) => sum + metric.length,
        );
        var budget = total * mh2StrokeDraw(progress);
        final stroke = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: strokeOpacity);
        for (final metric in kMh2MarkMetrics) {
          final take = budget.clamp(0.0, metric.length);
          if (take > 0) {
            canvas.drawPath(metric.extractPath(0, take), stroke);
          }
          budget -= metric.length;
        }
      }
    }

    final fillOpacity = settled ? 1.0 : mh2FillOpacity(progress);
    if (fillOpacity > 0) {
      canvas.drawPath(
        kMh2MarkPath,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.fill
          ..color = settled ? color : color.withValues(alpha: fillOpacity),
      );
    }

    final sheenOpacity = settled ? 0.0 : mh2SheenOpacity(progress);
    if (sheenOpacity > 0) {
      canvas.save();
      canvas.clipPath(kMh2MarkPath);
      final travel = kMh2ViewWidth + 90;
      final x = -45 + travel * ((progress - 0.66) / 0.24).clamp(0.0, 1.0);
      final sheen = Paint()
        ..isAntiAlias = true
        ..blendMode = BlendMode.srcATop
        ..shader = LinearGradient(
          colors: [
            const Color(0x00FFFFFF),
            Colors.white.withValues(alpha: sheenOpacity),
            const Color(0x00FFFFFF),
          ],
        ).createShader(Rect.fromLTWH(x, 0, 56, kMh2ViewHeight));
      canvas.drawRect(Rect.fromLTWH(x, 0, 56, kMh2ViewHeight), sheen);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Mh2MarkPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.devicePixelRatio != devicePixelRatio;
  }
}
