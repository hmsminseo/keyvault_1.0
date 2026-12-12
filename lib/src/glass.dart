import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Opacity of the glass tint when Reduce transparency is on.
/// Change this one value (for example to 0.6) to retune every reduced surface.
const double kReducedTransparencyOpacity = 0.70;

/// Default Liquid Glass strength, about 10% of a heavy frost (sigma 40).
const double kGlassBlurSigma = 4;

/// Faint tint used when Reduce transparency is off. Kept inside 5–15%.
const double kGlassTintOpacity = 0.10;

/// Shared navy tint. Dark enough that light text stays above WCAG AA
/// when blended at [kGlassTintOpacity] or [kReducedTransparencyOpacity]
/// over the glass gradient.
const Color kGlassTint = Color(0xFF1A2238);

/// Marks a Liquid Glass theme and whether blur is turned down.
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

Color glassSurfaceColor({required bool reduced}) {
  return kGlassTint.withValues(
    alpha: reduced ? kReducedTransparencyOpacity : kGlassTintOpacity,
  );
}

/// Frosted or tinted surface.
///
/// [blur] is only honored for the bar, add button, search, tiles, and dialogs.
/// List rows pass `blur: false` so scrolling does not run a filter per row.
/// Reduce transparency keeps that same light blur on those few surfaces so
/// text behind the bar does not punch through the 70% tint, and uses
/// [kReducedTransparencyOpacity] for the fill.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
    this.blur = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    if (!vaultGlass(context)) {
      return Padding(padding: padding, child: child);
    }
    final reduced = vaultReduced(context);
    final shape = BorderRadius.circular(radius);
    final fill = DecoratedBox(
      decoration: BoxDecoration(
        color: glassSurfaceColor(reduced: reduced),
        borderRadius: shape,
        border: Border.all(color: const Color(0x66FFFFFF)),
      ),
      child: Padding(padding: padding, child: child),
    );
    final clipped = blur
        ? ClipRRect(
            borderRadius: shape,
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: kGlassBlurSigma,
                sigmaY: kGlassBlurSigma,
              ),
              child: fill,
            ),
          )
        : ClipRRect(borderRadius: shape, child: fill);
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: clipped,
      ),
    );
  }
}

class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF14102A), Color(0xFF1A3058), Color(0xFF2A1848)],
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          key: Key('vault-glass'),
          decoration: BoxDecoration(gradient: gradient),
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
