import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Five adaptive layout classes. Never branch on a device model name.
enum AdaptiveClass { miniCover, compact, largeSlab, dualPane, triPane }

const double kMiniCoverMaxWidth = 380;
const double kMiniCoverMaxHeight = 500;
const double kCompactMaxWidth = 430;
const double kDualPaneMinWidth = 600;
const double kTriPaneMinWidth = 1060;
const double kDesktopShellMinWidth = 840;
const double kDualHingeGutter = 28;
const double kTriHingeGutter = 24;
const double kFlexHingeGutter = 28;
const double kFlexPaneInset = 14;
const Duration kFoldMotion = Duration(milliseconds: 220);
const Duration kFlexMotion = Duration(milliseconds: 240);
const Duration kReducedMotion = Duration(milliseconds: 100);

class AdaptiveSpec {
  const AdaptiveSpec({
    required this.layoutClass,
    required this.size,
    required this.verticalFolds,
    required this.flexFeature,
  });

  final AdaptiveClass layoutClass;
  final Size size;
  final List<DisplayFeature> verticalFolds;
  final DisplayFeature? flexFeature;

  bool get isMiniCover => layoutClass == AdaptiveClass.miniCover;
  bool get isCompact => layoutClass == AdaptiveClass.compact;
  bool get isLargeSlab => layoutClass == AdaptiveClass.largeSlab;
  bool get isDualPane => layoutClass == AdaptiveClass.dualPane;
  bool get isTriPane => layoutClass == AdaptiveClass.triPane;
  bool get usesPhoneBar => isCompact || isLargeSlab;
  bool get flexMode => flexFeature != null && (isCompact || isLargeSlab);
}

List<DisplayFeature> verticalFoldFeatures(List<DisplayFeature> features) {
  return [
    for (final feature in features)
      if ((feature.type == DisplayFeatureType.hinge ||
              feature.type == DisplayFeatureType.fold) &&
          feature.bounds.height >= feature.bounds.width)
        feature,
  ]..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
}

DisplayFeature? horizontalFlexFeature(List<DisplayFeature> features) {
  for (final feature in features) {
    final fold =
        feature.type == DisplayFeatureType.hinge ||
        feature.type == DisplayFeatureType.fold;
    if (fold &&
        feature.state == DisplayFeatureState.postureHalfOpened &&
        feature.bounds.width > feature.bounds.height) {
      return feature;
    }
  }
  return null;
}

AdaptiveSpec resolveAdaptive(Size size, List<DisplayFeature> features) {
  final vertical = verticalFoldFeatures(features);
  final flex = horizontalFlexFeature(features);
  final AdaptiveClass layoutClass;
  if (size.width < kMiniCoverMaxWidth && size.height < kMiniCoverMaxHeight) {
    layoutClass = AdaptiveClass.miniCover;
  } else if (size.width >= kTriPaneMinWidth || vertical.length >= 2) {
    layoutClass = AdaptiveClass.triPane;
  } else if (size.width >= kDualPaneMinWidth || vertical.length == 1) {
    layoutClass = AdaptiveClass.dualPane;
  } else if (size.width >= kCompactMaxWidth) {
    layoutClass = AdaptiveClass.largeSlab;
  } else {
    layoutClass = AdaptiveClass.compact;
  }
  return AdaptiveSpec(
    layoutClass: layoutClass,
    size: size,
    verticalFolds: vertical,
    flexFeature: flex,
  );
}

double hingeGutter(DisplayFeature? feature, double minimum) {
  if (feature == null) {
    return minimum;
  }
  final thickness = feature.bounds.width < feature.bounds.height
      ? feature.bounds.width
      : feature.bounds.height;
  return thickness > minimum ? thickness : minimum;
}

Duration adaptiveMotion(BuildContext context, {required bool flex}) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return kReducedMotion;
  }
  return flex ? kFlexMotion : kFoldMotion;
}
