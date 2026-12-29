import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Superellipse outline for fields nested in a sheet.
class KvSuperellipseInputBorder extends InputBorder {
  const KvSuperellipseInputBorder({
    super.borderSide = const BorderSide(),
    this.radius = KvRadii.sheetNested,
  });

  final double radius;

  @override
  bool get isOutline => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  KvSuperellipseInputBorder copyWith({BorderSide? borderSide, double? radius}) {
    return KvSuperellipseInputBorder(
      borderSide: borderSide ?? this.borderSide,
      radius: radius ?? this.radius,
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        rect.deflate(borderSide.width),
        Radius.circular(radius),
      ),
    );
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRSuperellipse(
      RSuperellipse.fromRectAndRadius(rect, Radius.circular(radius)),
    );
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final paint = borderSide.toPaint();
    canvas.drawPath(getOuterPath(rect), paint);
  }

  @override
  ShapeBorder scale(double t) {
    return KvSuperellipseInputBorder(
      borderSide: borderSide.scale(t),
      radius: radius * t,
    );
  }
}

InputDecorationTheme kvSheetInputTheme(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final border = KvSuperellipseInputBorder(
    borderSide: BorderSide(color: scheme.outline),
  );
  return InputDecorationTheme(
    filled: true,
    fillColor: scheme.surfaceContainerHigh,
    border: border,
    enabledBorder: border,
    focusedBorder: KvSuperellipseInputBorder(
      borderSide: BorderSide(color: scheme.primary, width: 1.5),
    ),
  );
}
