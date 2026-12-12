import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

/// Harris's maker's mark. View box is 382 by 468. The path is even-odd.
const String kMh2MarkSvgPath =
    'M189.4,467.1L188.5,466.2L159.5,447.4L130.5,428.7L120.8,422.6L111.0,416.5L111.0,395.3L111.0,374.0L121.2,380.7L131.5,387.3L145.0,396.0L158.5,404.7L174.8,415.3L191.1,426.0L191.8,426.0L192.5,425.9L217.5,409.6L242.5,393.3L243.0,364.9L243.5,336.5L245.2,332.2L246.8,328.0L250.1,322.4L253.5,316.8L283.0,283.2L312.4,249.5L329.7,230.0L347.0,210.5L347.0,172.9L347.0,135.3L331.8,126.0L316.5,116.7L291.5,101.5L266.5,86.3L257.0,80.5L247.5,74.7L219.6,57.8L191.8,41.0L191.3,41.0L190.8,41.0L172.1,52.3L153.5,63.7L120.0,84.0L86.5,104.2L73.0,112.5L59.5,120.7L47.3,128.1L35.0,135.5L35.0,231.0L35.0,326.5L45.8,333.2L56.5,339.8L57.0,240.2L57.5,140.6L93.3,180.8L129.1,221.0L137.8,210.6L146.5,200.3L154.4,190.9L162.3,181.5L181.4,159.1L200.5,136.8L202.3,134.4L204.2,132.0L205.1,132.0L206.0,132.0L206.0,174.5L206.0,217.0L235.0,217.0L264.0,217.0L264.2,164.6L264.5,112.2L288.0,126.4L311.5,140.5L315.2,143.3L318.9,146.2L320.9,150.3L322.9,154.5L323.6,171.0L324.3,187.4L321.8,185.8L319.3,184.2L309.5,177.1L299.8,170.0L299.1,170.0L298.5,170.0L298.8,207.4L299.0,244.9L292.7,251.9L286.3,259.0L275.4,271.9L264.5,284.8L263.9,284.9L263.3,285.0L263.4,268.2L263.5,251.5L234.8,251.2L206.0,251.0L206.0,320.8L206.0,390.7L198.8,395.5L191.6,400.3L190.4,399.4L189.1,398.5L180.1,392.5L171.0,386.5L171.0,306.5L171.0,226.5L168.1,229.5L165.2,232.5L147.5,253.5L129.8,274.5L129.0,274.5L128.2,274.5L115.8,259.9L103.5,245.3L97.8,238.9L92.1,232.5L92.0,318.3L92.0,404.2L91.2,403.8L90.5,403.5L80.0,396.7L69.5,389.8L40.8,371.7L12.1,353.5L6.1,349.8L0.2,346.1L0.3,230.9L0.5,115.7L26.5,99.8L52.5,83.8L81.5,66.2L110.5,48.7L150.9,24.4L191.3,0.1L192.9,1.0L194.5,1.8L248.0,34.0L301.5,66.2L341.7,90.8L382.0,115.5L381.9,170.0L381.9,224.5L356.3,252.5L330.7,280.5L308.4,305.1L286.2,329.8L283.6,333.9L281.0,338.0L279.5,344.2L278.0,350.5L278.0,360.4L278.0,370.2L279.5,369.7L280.9,369.1L314.0,347.8L347.0,326.6L347.0,317.4L347.0,308.2L363.2,294.8L379.4,281.5L380.7,280.7L382.0,279.9L382.0,313.2L381.9,346.5L335.7,376.0L289.5,405.4L243.5,434.8L197.5,464.3L194.8,466.1L192.2,468.0L191.3,468.0L190.4,468.0L189.4,467.1Z';

const double kMh2ViewWidth = 382;
const double kMh2ViewHeight = 468;

final ui.Path kMh2MarkPath = parseSvgPathData(kMh2MarkSvgPath)
  ..fillType = ui.PathFillType.evenOdd;

final List<ui.PathMetric> kMh2MarkMetrics = kMh2MarkPath
    .computeMetrics()
    .toList();

/// Small animated maker's mark. Decorative only: it never blocks unlock.
class Mh2Mark extends StatefulWidget {
  const Mh2Mark({
    super.key,
    this.height = 32,
    this.freezeAt,
    this.caption,
  });

  /// Localized caption, such as "by MH_2".
  final String? caption;

  final double height;

  /// When set, the draw stays at this progress. Screenshots use it.
  final double? freezeAt;

  @override
  State<Mh2Mark> createState() => Mh2MarkState();
}

class Mh2MarkState extends State<Mh2Mark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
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
    final color = dark ? Colors.white : const Color(0xFF111111);
    final width = widget.height * kMh2ViewWidth / kMh2ViewHeight;
    return Semantics(
      label: 'MH_2',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: Size(width, widget.height),
              painter: _Mh2MarkPainter(progress: _progress, color: color),
            ),
            if (widget.caption != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.caption!,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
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
  const _Mh2MarkPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / kMh2ViewHeight;
    final dx = (size.width - kMh2ViewWidth * scale) / 2;
    canvas.save();
    canvas.translate(dx, 0);
    canvas.scale(scale);

    final strokeT = (progress / 0.5).clamp(0.0, 1.0);
    final total = kMh2MarkMetrics.fold<double>(
      0,
      (sum, metric) => sum + metric.length,
    );
    var budget = total * strokeT;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    for (final metric in kMh2MarkMetrics) {
      final take = budget.clamp(0.0, metric.length);
      if (take > 0) {
        canvas.drawPath(metric.extractPath(0, take), stroke);
      }
      budget -= metric.length;
    }

    final fillT = ((progress - 0.45) / 0.28).clamp(0.0, 1.0);
    if (fillT > 0) {
      canvas.drawPath(
        kMh2MarkPath,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color.withValues(alpha: fillT),
      );
    }

    final sheenT = ((progress - 0.75) / 0.25).clamp(0.0, 1.0);
    if (sheenT > 0 && sheenT < 1) {
      canvas.save();
      canvas.clipPath(kMh2MarkPath);
      final x = -40 + (kMh2ViewWidth + 80) * sheenT;
      final sheen = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0x00FFFFFF),
            color.withValues(alpha: 0.45),
            const Color(0x00FFFFFF),
          ],
        ).createShader(Rect.fromLTWH(x, 0, 70, kMh2ViewHeight));
      canvas.drawRect(Rect.fromLTWH(x, 0, 70, kMh2ViewHeight), sheen);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Mh2MarkPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
