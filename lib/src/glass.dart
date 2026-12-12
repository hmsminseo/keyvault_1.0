import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Opacity of the glass tint when Reduce transparency is on.
/// Change this one value (for example to 0.6) to retune every reduced surface.
const double kReducedTransparencyOpacity = 0.70;

/// Default Liquid Glass strength, about 10% of a heavy frost (sigma 40).
const double kGlassBlurSigma = 4;

/// Faint tint used when Reduce transparency is off. Kept inside 5–15%.
const double kGlassTintOpacity = 0.10;

/// Dark-mode navy tint. Light text stays above WCAG AA when this is blended
/// at [kGlassTintOpacity] or [kReducedTransparencyOpacity] over the dark gradient.
const Color kGlassTint = Color(0xFF1A2238);

/// Light-mode frost. White-ish, so the pastel gradient still reads through.
const Color kGlassTintLight = Color(0xFFF7F9FF);

/// Colours for one Liquid Glass brightness.
class GlassPalette {
  const GlassPalette({
    required this.tint,
    required this.backdrop,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.primary,
    required this.rimLight,
    required this.rimShade,
    required this.sheen,
    required this.shadows,
    required this.pressedShadows,
    required this.appBar,
  });

  final Color tint;
  final List<Color> backdrop;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color primary;
  final Color rimLight;
  final Color rimShade;
  final Color sheen;
  final List<BoxShadow> shadows;
  final List<BoxShadow> pressedShadows;
  final Color appBar;
}

const GlassPalette kDarkGlass = GlassPalette(
  tint: kGlassTint,
  backdrop: [Color(0xFF14102A), Color(0xFF1A3058), Color(0xFF2A1848)],
  onSurface: Color(0xFFF5F7FF),
  onSurfaceVariant: Color(0xFFD5DCEC),
  primary: Color(0xFFD6E4FF),
  rimLight: Color(0xD9FFFFFF),
  rimShade: Color(0x80201840),
  sheen: Color(0x1AFFFFFF),
  shadows: [
    BoxShadow(color: Color(0x59000000), blurRadius: 22, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
  ],
  pressedShadows: [
    BoxShadow(color: Color(0x2E000000), blurRadius: 8, offset: Offset(0, 2)),
  ],
  appBar: Color(0xCC14182A),
);

const GlassPalette kLightGlass = GlassPalette(
  tint: kGlassTintLight,
  backdrop: [Color(0xFFD7E3FF), Color(0xFFF6DDF3), Color(0xFFE5F3EA)],
  onSurface: Color(0xFF12141C),
  onSurfaceVariant: Color(0xFF2C3448),
  primary: Color(0xFF143270),
  rimLight: Color(0xFFFFFFFF),
  rimShade: Color(0x80909CB8),
  sheen: Color(0x33FFFFFF),
  shadows: [
    BoxShadow(color: Color(0x2E1A2744), blurRadius: 20, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x1A1A2744), blurRadius: 5, offset: Offset(0, 2)),
  ],
  pressedShadows: [
    BoxShadow(color: Color(0x1A1A2744), blurRadius: 6, offset: Offset(0, 1)),
  ],
  appBar: Color(0xD9F4F7FF),
);

GlassPalette glassPalette(Brightness brightness) {
  return brightness == Brightness.dark ? kDarkGlass : kLightGlass;
}

/// Marks a Liquid Glass theme and whether the tint is raised.
class VaultChrome extends ThemeExtension<VaultChrome> {
  const VaultChrome({required this.glass, required this.reduced});

  final bool glass;
  final bool reduced;

  @override
  VaultChrome copyWith({bool? glass, bool? reduced}) =>
      VaultChrome(glass: glass ?? this.glass, reduced: reduced ?? this.reduced);

  @override
  VaultChrome lerp(ThemeExtension<VaultChrome>? other, double t) => this;
}

bool vaultGlass(BuildContext context) {
  return Theme.of(context).extension<VaultChrome>()?.glass ?? false;
}

/// Reduce-transparency toggle, or the platform high-contrast setting.
bool vaultReduced(BuildContext context) {
  final chrome = Theme.of(context).extension<VaultChrome>();
  return (chrome?.reduced ?? false) || MediaQuery.highContrastOf(context);
}

Color glassSurfaceColor(Color tint, {required bool reduced}) {
  return tint.withValues(
    alpha: reduced ? kReducedTransparencyOpacity : kGlassTintOpacity,
  );
}

/// WCAG contrast ratio. Both colours are treated as opaque.
double contrastRatio(Color foreground, Color background) {
  final a = _luminance(foreground);
  final b = _luminance(background);
  final hi = math.max(a, b);
  final lo = math.min(a, b);
  return (hi + 0.05) / (lo + 0.05);
}

double _luminance(Color color) {
  double channel(double value) {
    return value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// Scales to 0.97 while pressed, unless the platform asks to reduce motion.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.report = false});

  final Widget child;

  /// Publishes the pressed flag so a glass surface can drop its shadow.
  final bool report;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool value) {
    if (_down == value) {
      return;
    }
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final scale = _down && !reduceMotion ? 0.97 : 1.0;
    Widget child = AnimatedScale(
      scale: scale,
      alignment: Alignment.center,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      child: widget.child,
    );
    if (widget.report) {
      child = _PressMark(pressed: _down, child: child);
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: child,
    );
  }
}

class _PressMark extends InheritedWidget {
  const _PressMark({required this.pressed, required super.child});

  final bool pressed;

  static bool read(BuildContext context) {
    final mark = context.dependOnInheritedWidgetOfExactType<_PressMark>();
    return mark?.pressed ?? false;
  }

  @override
  bool updateShouldNotify(_PressMark oldWidget) => pressed != oldWidget.pressed;
}

/// Frosted or tinted surface.
///
/// [blur] is only honored for the bar, add button, search, tiles, and dialogs.
/// List rows pass `blur: false` so scrolling does not run a filter per row.
/// Reduce transparency keeps that same light blur on those few surfaces so
/// text behind the bar does not punch through the 70% tint.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.blur = false,
    this.pressable = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;
  final bool pressable;

  @override
  Widget build(BuildContext context) {
    if (!vaultGlass(context)) {
      final plain = Padding(padding: padding, child: child);
      return pressable ? PressScale(child: plain) : plain;
    }
    final surface = _GlassBody(
      radius: radius,
      padding: padding,
      blur: blur,
      child: child,
    );
    if (!pressable) {
      return surface;
    }
    return PressScale(report: true, child: surface);
  }
}

class _GlassBody extends StatelessWidget {
  const _GlassBody({
    required this.child,
    required this.radius,
    required this.padding,
    required this.blur,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final palette = glassPalette(Theme.of(context).brightness);
    final reduced = vaultReduced(context);
    final pressed = _PressMark.read(context);
    final shape = BorderRadius.circular(radius);
    final fill = glassSurfaceColor(palette.tint, reduced: reduced);
    Widget body = DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: shape),
      child: Padding(padding: padding, child: child),
    );
    body = CustomPaint(
      foregroundPainter: _SheenPainter(palette.sheen, radius),
      child: body,
    );
    body = ClipRRect(
      borderRadius: shape,
      child: blur
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: kGlassBlurSigma,
                sigmaY: kGlassBlurSigma,
              ),
              child: body,
            )
          : body,
    );
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: pressed ? palette.pressedShadows : palette.shadows,
        ),
        child: CustomPaint(
          foregroundPainter: _RimPainter(
            radius,
            palette.rimLight,
            palette.rimShade,
          ),
          child: body,
        ),
      ),
    );
  }
}

/// Corner gloss that stays about 64dp wide, so a tall list does not get a slash.
class _SheenPainter extends CustomPainter {
  const _SheenPainter(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color, const Color(0x00FFFFFF)],
      ).createShader(const Rect.fromLTWH(0, 0, 64, 64));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SheenPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// Thin specular edge: lighter at the top-left, darker at the bottom-right.
class _RimPainter extends CustomPainter {
  const _RimPainter(this.radius, this.light, this.shade);

  final double radius;
  final Color light;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = 1.15;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(stroke / 2),
      Radius.circular(math.max(0, radius - stroke / 2)),
    );
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, shade],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_RimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.light != light ||
        oldDelegate.shade != shade;
  }
}

class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = glassPalette(Theme.of(context).brightness);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          key: const Key('vault-glass'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palette.backdrop,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Dialog shell. Liquid Glass blurs this one surface; other themes stay standard.
class GlassDialog extends StatelessWidget {
  const GlassDialog({super.key, this.title, this.content, this.actions});

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    if (!vaultGlass(context)) {
      return AlertDialog(title: title, content: content, actions: actions);
    }
    final text = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: GlassPanel(
        blur: true,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              DefaultTextStyle(style: text.titleLarge!, child: title!),
            if (content != null) ...[const SizedBox(height: 12), content!],
            if (actions != null)
              OverflowBar(
                spacing: 8,
                alignment: MainAxisAlignment.end,
                children: actions!,
              ),
          ],
        ),
      ),
    );
  }
}
