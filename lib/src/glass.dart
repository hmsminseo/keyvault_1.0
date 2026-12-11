import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Marks a theme whose panels use frosted glass.
class VaultChrome extends ThemeExtension<VaultChrome> {
  const VaultChrome({required this.glass});

  final bool glass;

  @override
  VaultChrome copyWith({bool? glass}) =>
      VaultChrome(glass: glass ?? this.glass);

  @override
  VaultChrome lerp(ThemeExtension<VaultChrome>? other, double t) => this;
}

bool vaultGlass(BuildContext context) {
  final chrome = Theme.of(context).extension<VaultChrome>();
  if (chrome == null || !chrome.glass) {
    return false;
  }
  return !MediaQuery.highContrastOf(context);
}

/// One frosted surface. Solid themes and reduced transparency get [child] unchanged.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (!vaultGlass(context)) {
      return Padding(padding: padding, child: child);
    }
    final shape = BorderRadius.circular(radius);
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
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xB31A2238),
                borderRadius: shape,
                border: Border.all(color: const Color(0x66FFFFFF)),
              ),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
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
