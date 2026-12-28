import 'package:flutter/services.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Material [Slider] with Direction C chrome.
///
/// The thumb follows the finger 1:1. The value locks on the same frame.
class KvSlider extends StatefulWidget {
  const KvSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.detents = const <int>[],
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final List<int> detents;

  @override
  State<KvSlider> createState() => _KvSliderState();
}

class _KvSliderState extends State<KvSlider> {
  int? _lastRounded;

  void _changed(double next) {
    final rounded = next.round();
    final previous = _lastRounded ?? widget.value.round();
    if (rounded != previous && widget.detents.contains(rounded)) {
      HapticFeedback.selectionClick();
    }
    _lastRounded = rounded;
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = kvReduceMotion(context);
    return SizedBox(
      height: KvSliderTokens.touchHeight,
      child: SliderTheme(
        data: kvSliderTheme(
          scheme,
          surface: scheme.surface,
          track: KvStatus.of(context).track,
          halo: !reduce,
          detents: widget.detents,
          min: widget.min,
          max: widget.max,
        ),
        child: Slider(
          value: widget.value,
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          label: widget.label,
          onChanged: widget.onChanged == null ? null : _changed,
          onChangeEnd: widget.onChangeEnd,
        ),
      ),
    );
  }
}

/// Shared slider theme.
SliderThemeData kvSliderTheme(
  ColorScheme scheme, {
  Color? surface,
  Color? track,
  bool halo = true,
  List<int> detents = const <int>[],
  double min = 0,
  double max = 1,
}) {
  return SliderThemeData(
    trackHeight: KvSliderTokens.trackHeight,
    activeTrackColor: scheme.primary,
    inactiveTrackColor: track ?? scheme.outline,
    thumbColor: scheme.primary,
    overlayColor: scheme.primary.withValues(alpha: KvSliderTokens.haloOpacity),
    valueIndicatorColor: scheme.inverseSurface,
    valueIndicatorTextStyle: TextStyle(color: scheme.onInverseSurface),
    trackShape: KvSliderTrackShape(detents: detents, min: min, max: max),
    thumbShape: KvSliderThumbShape(gapColor: surface ?? scheme.surface),
    overlayShape: RoundSliderOverlayShape(
      overlayRadius: halo ? KvSliderTokens.overlayRadius : 0,
    ),
    tickMarkShape: SliderTickMarkShape.noTickMark,
    showValueIndicator: ShowValueIndicator.never,
  );
}

/// Round track with optional detent dots.
class KvSliderTrackShape extends RoundedRectSliderTrackShape {
  const KvSliderTrackShape({
    this.detents = const <int>[],
    this.min = 0,
    this.max = 1,
  });

  final List<int> detents;
  final double min;
  final double max;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) {
    super.paint(
      context,
      offset,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      enableAnimation: enableAnimation,
      textDirection: textDirection,
      thumbCenter: thumbCenter,
      secondaryOffset: secondaryOffset,
      isDiscrete: isDiscrete,
      isEnabled: isEnabled,
      additionalActiveTrackHeight: additionalActiveTrackHeight,
    );
    if (detents.isEmpty || max <= min) {
      return;
    }
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    for (final detent in detents) {
      final t = ((detent - min) / (max - min)).clamp(0.0, 1.0);
      final dx = textDirection == TextDirection.rtl
          ? rect.right - rect.width * t
          : rect.left + rect.width * t;
      final active = textDirection == TextDirection.rtl
          ? dx >= thumbCenter.dx
          : dx <= thumbCenter.dx;
      final color = active
          ? (sliderTheme.activeTrackColor ?? const Color(0xFF000000))
          : (sliderTheme.inactiveTrackColor ?? const Color(0xFF000000));
      final ink = active
          ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                ? const Color(0xFFFFFFFF)
                : const Color(0xFF000000))
          : (sliderTheme.thumbColor ?? const Color(0xFF000000));
      context.canvas.drawCircle(
        Offset(dx, rect.center.dy),
        KvSliderTokens.detentDot / 2,
        Paint()..color = ink,
      );
    }
  }
}

/// Round thumb with a surface-coloured gap ring.
class KvSliderThumbShape extends SliderComponentShape {
  const KvSliderThumbShape({required this.gapColor});

  final Color gapColor;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) {
    return const Size.fromRadius(
      KvSliderTokens.thumbRadius + KvSliderTokens.thumbGapRing,
    );
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas.drawCircle(
      center,
      KvSliderTokens.thumbRadius + KvSliderTokens.thumbGapRing,
      Paint()..color = gapColor,
    );
    final paint = Paint()
      ..color = Color.lerp(
        sliderTheme.disabledThumbColor,
        sliderTheme.thumbColor,
        enableAnimation.value,
      )!;
    context.canvas.drawCircle(center, KvSliderTokens.thumbRadius, paint);
  }
}
