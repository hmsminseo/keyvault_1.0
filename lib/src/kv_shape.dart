import 'dart:math' as math;

import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Inner radius for a nested rounded shape. Never goes below 0.
double concentricRadius(double outerRadius, double padding) =>
    math.max(0.0, outerRadius - padding);

/// Continuous-corner outline used on cards, menus, sheets, and dialogs.
RoundedSuperellipseBorder kvSuperellipse({
  required double radius,
  BorderSide side = BorderSide.none,
}) {
  return RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );
}

BorderRadius kvSuperellipseRadius(double radius) =>
    BorderRadius.circular(radius);

/// Marks a painted card so a nested card can drop its own fill.
class KvSurfaceScope extends InheritedWidget {
  const KvSurfaceScope({super.key, required super.child});

  static bool stacked(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<KvSurfaceScope>() != null;
  }

  @override
  bool updateShouldNotify(KvSurfaceScope oldWidget) => false;
}

/// Dark cards keep one hairline. Light cards have no edge.
BorderSide kvCardSide(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? const BorderSide(color: KvColors.darkCardEdge)
      : BorderSide.none;
}

List<BoxShadow> kvCardShadows(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? const <BoxShadow>[]
      : KvShadows.cardLight;
}
