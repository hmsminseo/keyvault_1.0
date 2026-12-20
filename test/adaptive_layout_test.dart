import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/adaptive_layout.dart';

void main() {
  test('layout classes follow size and folds, not device names', () {
    expect(
      resolveAdaptive(const Size(360, 340), const []).layoutClass,
      AdaptiveClass.miniCover,
    );
    expect(
      resolveAdaptive(const Size(412, 915), const []).layoutClass,
      AdaptiveClass.compact,
    );
    expect(
      resolveAdaptive(const Size(440, 956), const []).layoutClass,
      AdaptiveClass.largeSlab,
    );
    expect(
      resolveAdaptive(const Size(840, 904), const []).layoutClass,
      AdaptiveClass.dualPane,
    );
    expect(
      resolveAdaptive(const Size(1180, 880), const []).layoutClass,
      AdaptiveClass.triPane,
    );
    expect(
      resolveAdaptive(const Size(412, 915), const [
        DisplayFeature(
          bounds: Rect.fromLTWH(192, 0, 28, 915),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ]).layoutClass,
      AdaptiveClass.dualPane,
    );
  });

  test('flex mode needs a half-opened horizontal hinge', () {
    final spec = resolveAdaptive(const Size(412, 980), const [
      DisplayFeature(
        bounds: Rect.fromLTWH(0, 476, 412, 28),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ]);
    expect(spec.flexMode, isTrue);
    expect(hingeGutter(spec.flexFeature, kFlexHingeGutter), 28);
  });
}
