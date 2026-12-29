import 'dart:math' as math;

import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_shape.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Sigma that counts as 100% blur. At this strength, what sits behind the
/// glass is unrecognisable.
const double kGlassBlurSigmaFull = 30;

/// Normal glass blur, Reduce transparency off. 4/30 is about 13%, inside
/// the 10–15% band.
const double kGlassBlurPercentNormal = 4 / kGlassBlurSigmaFull;

/// Reduce transparency blur, as a share of [kGlassBlurSigmaFull].
const double kGlassBlurPercentReduced = 0.70;

/// Default Liquid Glass blur. [kGlassBlurPercentNormal] of
/// [kGlassBlurSigmaFull], which stays at sigma 4.
const double kGlassBlurSigma = kGlassBlurSigmaFull * kGlassBlurPercentNormal;

/// Reduce transparency blur. [kGlassBlurPercentReduced] of
/// [kGlassBlurSigmaFull], which is sigma 21.
const double kGlassBlurSigmaReduced =
    kGlassBlurSigmaFull * kGlassBlurPercentReduced;

/// Blur sigma for the current Reduce transparency state.
double glassBlurSigma({required bool reduced}) {
  return reduced ? kGlassBlurSigmaReduced : kGlassBlurSigma;
}

/// Faint tint used when Reduce transparency is off. Kept inside 5–15%.
const double kGlassTintOpacity = 0.10;

/// Dark-mode frost pigment. Neutral white, drawn at [kGlassTintOpacity]
/// over true black so the surface is graphite with no hue.
const Color kGlassTint = Color(0xFFFFFFFF);

/// Light-mode frost. Neutral white.
const Color kGlassTintLight = Color(0xFFFFFFFF);

/// Light-mode fill when Reduce transparency is off. High enough to read as
/// white glass. Dark mode stays on [kGlassTintOpacity].
const double kGlassLightTintOpacity = 0.65;

/// Dark glass card fill. Deeper than the old 10% white frost, still lifted
/// off the pure black page so a 1dp hairline can separate each card.
const Color kDarkGlassFill = Color(0xFF1A1A1A);

/// Subtle 1dp hairline on dark glass cards.
const Color kDarkGlassHairline = Color(0x33FFFFFF);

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
  backdrop: [Color(0xFF000000), Color(0xFF000000), Color(0xFF000000)],
  onSurface: Color(0xFFFFFFFF),
  onSurfaceVariant: Color(0xFFC8C8C8),
  // Neutral light fill. A blue primary reads as a tinted navy button.
  primary: Color(0xFFE8E8E8),
  rimLight: Color(0x42FFFFFF),
  rimShade: Color(0x1FFFFFFF),
  sheen: Color(0x1AFFFFFF),
  shadows: [
    BoxShadow(color: Color(0x59000000), blurRadius: 22, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2)),
  ],
  pressedShadows: [
    BoxShadow(color: Color(0x2E000000), blurRadius: 8, offset: Offset(0, 2)),
  ],
  appBar: Color(0xE6000000),
);

const GlassPalette kLightGlass = GlassPalette(
  tint: kGlassTintLight,
  backdrop: [Color(0xFFFFFFFF), Color(0xFFF7F8FB), Color(0xFFF4F6FA)],
  onSurface: Color(0xFF12141C),
  onSurfaceVariant: Color(0xFF44474F),
  // Neutral ink on white glass. Not navy, and not a green seed.
  primary: Color(0xFF1A1A1A),
  rimLight: Color(0xFFFFFFFF),
  rimShade: Color(0x1712141C),
  sheen: Color(0x18FFFFFF),
  shadows: [
    BoxShadow(color: Color(0x28000000), blurRadius: 18, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1)),
  ],
  pressedShadows: [
    BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 1)),
  ],
  appBar: Color(0xF7FFFFFF),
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
  // 1.0 polish is solid Direction C. Saved Liquid Glass values are ignored.
  return false;
}

/// Reduce-transparency toggle, or the platform high-contrast setting.
bool vaultReduced(BuildContext context) {
  final chrome = Theme.of(context).extension<VaultChrome>();
  return (chrome?.reduced ?? false) || MediaQuery.highContrastOf(context);
}

Color glassSurfaceColor(Color tint, {Brightness brightness = Brightness.dark}) {
  if (brightness == Brightness.light) {
    return const Color(0xFFFFFFFF);
  }
  return kDarkGlassFill;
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

/// Phone bar and the add button that floats above its centre.
const double kBarHeight = 64;
const double kAddButtonSize = 56;
const double kAddButtonTop = -10;
const double kNotchGap = 6;
const double kNotchRadius = kAddButtonSize / 2 + kNotchGap;
const double kNotchCenterY = kAddButtonTop + kAddButtonSize / 2;

/// How far the smooth notch shoulders reach from the bar's centre.
const double kNotchShoulder = kNotchRadius + 16;

/// Pill with a circular top notch. The notch circle is [kNotchGap] outside
/// the add button, and the corners of the scoop ease back into the top edge
/// the way [CircularNotchedRectangle] does.
class NotchedPillBorder extends ShapeBorder {
  const NotchedPillBorder({this.side = BorderSide.none});

  final BorderSide side;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return getOuterPath(rect, textDirection: textDirection);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return notchedPillPath(rect);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) {
      return;
    }
    final paint = side.toPaint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = side.width
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(getOuterPath(rect, textDirection: textDirection), paint);
  }

  @override
  ShapeBorder scale(double t) => NotchedPillBorder(side: side.scale(t));
}

Path notchedPillPath(Rect host) {
  final guest = Rect.fromCenter(
    center: Offset(host.center.dx, host.top + kNotchCenterY),
    width: kNotchRadius * 2,
    height: kNotchRadius * 2,
  );
  final points = _notchControlPoints(host, guest);
  final cap = host.height / 2;
  return Path()
    ..moveTo(host.left + cap, host.top)
    ..lineTo(points[0].dx, points[0].dy)
    ..quadraticBezierTo(points[1].dx, points[1].dy, points[2].dx, points[2].dy)
    ..arcToPoint(
      points[3],
      radius: const Radius.circular(kNotchRadius),
      clockwise: false,
    )
    ..quadraticBezierTo(points[4].dx, points[4].dy, points[5].dx, points[5].dy)
    ..lineTo(host.right - cap, host.top)
    ..arcToPoint(
      Offset(host.right - cap, host.bottom),
      radius: Radius.circular(cap),
    )
    ..lineTo(host.left + cap, host.bottom)
    ..arcToPoint(
      Offset(host.left + cap, host.top),
      radius: Radius.circular(cap),
    )
    ..close();
}

/// Control points for the smooth notch, in the same arrangement as
/// [CircularNotchedRectangle].
List<Offset> _notchControlPoints(Rect host, Rect guest) {
  final r = guest.width / 2;
  const s1 = 15.0;
  const s2 = 1.0;
  final a = -r - s2;
  final b = host.top - guest.center.dy;
  final n2 = math.sqrt(b * b * r * r * (a * a + b * b - r * r));
  final p2xA = ((a * r * r) - n2) / (a * a + b * b);
  final p2xB = ((a * r * r) + n2) / (a * a + b * b);
  final p2yA = math.sqrt(r * r - p2xA * p2xA);
  final p2yB = math.sqrt(r * r - p2xB * p2xB);
  final cmp = b < 0 ? -1.0 : 1.0;
  final p2 = cmp * p2yA > cmp * p2yB ? Offset(p2xA, p2yA) : Offset(p2xB, p2yB);
  final points = <Offset>[
    Offset(a - s1, b),
    Offset(a, b),
    p2,
    Offset(-p2.dx, p2.dy),
    Offset(-a, b),
    Offset(-(a - s1), b),
  ];
  return [for (final point in points) point + guest.center];
}

/// Scales to [KvMotion.pressScale] over 90 ms, then springs back.
/// Reduce Motion skips the scale.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.report = false});

  final Widget child;

  /// Publishes the pressed flag so a glass surface can drop its shadow.
  final bool report;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );
  bool _down = false;

  void _set(bool value) {
    if (!mounted || _down == value) {
      return;
    }
    _down = value;
    if (widget.report) {
      setState(() {});
    }
    final reduce = kvReduceMotion(context);
    if (reduce) {
      _scale.value = 1;
      return;
    }
    if (value) {
      _scale.animateTo(
        KvMotion.pressScale,
        duration: KvMotion.press,
        curve: KvMotion.standardDecelerate,
      );
    } else {
      kvSpringTo(_scale, 1, spring: KvSprings.press);
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget child = AnimatedBuilder(
      animation: _scale,
      builder: (context, child) {
        return Transform.scale(
          key: const Key('kv-press-scale'),
          scale: _scale.value,
          child: child,
        );
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _down ? 1 : 0,
                duration: _down ? Duration.zero : KvMotion.reducedPressFade,
                child: ColoredBox(
                  color: scheme.onSurface.withValues(alpha: 0.10),
                ),
              ),
            ),
          ),
        ],
      ),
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
/// Reduce transparency raises that blur from [kGlassBlurSigma] to
/// [kGlassBlurSigmaReduced] and keeps the same tint as normal glass.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.blur = false,
    this.blurSigma,
    this.pressable = false,
    this.shape,
    this.fill,
    this.overlay = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;

  /// Backdrop blur for this panel only. Bars and cards leave this unset
  /// and stay on the normal 10–15% blur.
  final double? blurSigma;
  final bool pressable;

  /// Overrides the frost colour. Light dialogs use an almost-opaque white
  /// so the surface stays white over the dim barrier.
  final Color? fill;

  /// When set, the fill, blur, shadow, and rim follow this outline.
  final ShapeBorder? shape;

  /// Floating sheets and menus. When Liquid Glass is off, paint a 100%
  /// opaque card so the page behind cannot show through.
  final bool overlay;

  @override
  Widget build(BuildContext context) {
    if (!vaultGlass(context)) {
      if (overlay) {
        if (KvSurfaceScope.stacked(context)) {
          final plain = Padding(padding: padding, child: child);
          return pressable ? PressScale(child: plain) : plain;
        }
        final solid = KvSurfaceScope(
          child: _SolidOverlay(
            radius: radius,
            padding: padding,
            shape: shape,
            child: child,
          ),
        );
        return pressable ? PressScale(child: solid) : solid;
      }
      if (KvSurfaceScope.stacked(context)) {
        final plain = Padding(padding: padding, child: child);
        return pressable ? PressScale(child: plain) : plain;
      }
      final card = VaultCard(
        radius: KvRadii.card,
        pressable: pressable,
        child: Padding(padding: padding, child: child),
      );
      return card;
    }
    if (!overlay && KvSurfaceScope.stacked(context)) {
      final plain = Padding(padding: padding, child: child);
      return pressable ? PressScale(child: plain) : plain;
    }
    final surface = KvSurfaceScope(
      child: _GlassBody(
        radius: radius,
        padding: padding,
        blur: false,
        blurSigma: blurSigma,
        shape: shape,
        fill: fill,
        child: child,
      ),
    );
    if (!pressable) {
      return surface;
    }
    return PressScale(report: true, child: surface);
  }
}

/// Grouped vault card. Liquid Glass keeps the frost fill; Solid paints an
/// opaque `#101012` dark card or a white light card.
class VaultCard extends StatelessWidget {
  const VaultCard({
    super.key,
    required this.child,
    this.radius = KvRadii.card,
    this.pressable = false,
  });

  final Widget child;
  final double radius;
  final bool pressable;

  @override
  Widget build(BuildContext context) {
    if (KvSurfaceScope.stacked(context)) {
      return pressable ? PressScale(child: child) : child;
    }
    if (vaultGlass(context)) {
      return GlassPanel(
        blur: false,
        radius: radius,
        pressable: pressable,
        child: child,
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? KvColors.darkSurfaceHigh : KvColors.lightSurfaceHigh;
    final shape = kvSuperellipse(radius: radius, side: kvCardSide(context));
    final card = KvSurfaceScope(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: shape,
          shadows: kvCardShadows(context),
        ),
        child: Material(
          key: const Key('vault-solid-card'),
          color: fill,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
    return pressable ? PressScale(child: card) : card;
  }
}

/// Opaque overlay card used when Liquid Glass is off.
class _SolidOverlay extends StatelessWidget {
  const _SolidOverlay({
    required this.child,
    required this.radius,
    required this.padding,
    this.shape,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final fill = dark ? KvColors.darkSurfaceHigh : KvColors.lightSurfaceHigh;
    final border = dark ? const Color(0x33FFFFFF) : scheme.outlineVariant;
    final outline =
        shape ??
        kvSuperellipse(
          radius: radius,
          side: BorderSide(color: border, width: 1),
        );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: outline,
        shadows: [
          BoxShadow(
            color: Color(dark ? 0x59000000 : 0x28000000),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        key: const Key('solid-overlay'),
        color: fill,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: outline,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _GlassBody extends StatelessWidget {
  const _GlassBody({
    required this.child,
    required this.radius,
    required this.padding,
    required this.blur,
    this.blurSigma,
    this.shape,
    this.fill,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;
  final double? blurSigma;
  final ShapeBorder? shape;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = glassPalette(brightness);
    final reduced = vaultReduced(context);
    final pressed = _PressMark.read(context);
    final sigma = blurSigma ?? glassBlurSigma(reduced: reduced);
    assert(!blur || sigma >= 0);
    var fillColor =
        fill ?? glassSurfaceColor(palette.tint, brightness: brightness);
    if (reduced) {
      fillColor = fillColor.withValues(alpha: 1);
    }
    if (shape != null) {
      return _ShapedGlass(
        shape: shape!,
        fill: fillColor,
        blur: false,
        sigma: sigma,
        padding: padding,
        sheen: palette.sheen,
        shadows: pressed ? palette.pressedShadows : palette.shadows,
        rimLight: palette.rimLight,
        rimShade: palette.rimShade,
        child: child,
      );
    }
    Widget body = Material(
      color: fillColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: kvSuperellipse(radius: radius),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
    body = CustomPaint(
      foregroundPainter: _SheenPainter(palette.sheen, radius),
      child: body,
    );
    body = ClipRSuperellipse(
      borderRadius: kvSuperellipseRadius(radius),
      child: body,
    );
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: brightness == Brightness.dark
              ? Border.all(color: kDarkGlassHairline, width: 1)
              : null,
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

class _ShapedGlass extends StatelessWidget {
  const _ShapedGlass({
    required this.shape,
    required this.fill,
    required this.blur,
    required this.sigma,
    required this.padding,
    required this.sheen,
    required this.shadows,
    required this.rimLight,
    required this.rimShade,
    required this.child,
  });

  final ShapeBorder shape;
  final Color fill;
  final bool blur;
  final double sigma;
  final EdgeInsetsGeometry padding;
  final Color sheen;
  final List<BoxShadow> shadows;
  final Color rimLight;
  final Color rimShade;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Blur is intentionally unused: this pass draws no BackdropFilter.
    assert(!blur || sigma >= 0);
    Widget body = Material(
      color: fill,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
    body = CustomPaint(foregroundPainter: _SheenPainter(sheen, 0), child: body);
    body = ClipPath(clipper: _ShapeClipper(shape), child: body);
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ShapeShadowPainter(shape, shadows),
        foregroundPainter: _ShapeRimPainter(shape, rimLight, rimShade),
        child: body,
      ),
    );
  }
}

class _ShapeClipper extends CustomClipper<Path> {
  const _ShapeClipper(this.shape);

  final ShapeBorder shape;

  @override
  Path getClip(Size size) => shape.getOuterPath(Offset.zero & size);

  @override
  bool shouldReclip(_ShapeClipper oldClipper) => oldClipper.shape != shape;
}

class _ShapeShadowPainter extends CustomPainter {
  const _ShapeShadowPainter(this.shape, this.shadows);

  final ShapeBorder shape;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final path = shape.getOuterPath(Offset.zero & size);
    for (final shadow in shadows) {
      final paint = Paint()
        ..color = shadow.color
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          _shadowSigma(shadow.blurRadius),
        );
      canvas.save();
      canvas.translate(shadow.offset.dx, shadow.offset.dy);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ShapeShadowPainter oldDelegate) {
    return oldDelegate.shape != shape || oldDelegate.shadows != shadows;
  }
}

double _shadowSigma(double radius) {
  return radius > 0 ? radius * 0.57735 + 0.5 : 0;
}

class _ShapeRimPainter extends CustomPainter {
  const _ShapeRimPainter(this.shape, this.light, this.shade);

  final ShapeBorder shape;
  final Color light;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = shape.getOuterPath(rect.deflate(0.6));
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, shade],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ShapeRimPainter oldDelegate) {
    return oldDelegate.shape != shape ||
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
    final light = Theme.of(context).brightness == Brightness.light;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: GlassPanel(
        blur: true,
        radius: 24,
        fill: light
            ? (vaultReduced(context)
                  ? const Color(0xFFFFFFFF)
                  : const Color(0xF7FFFFFF))
            : null,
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
