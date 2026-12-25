import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';

bool kvReduceMotion(BuildContext context) {
  return MediaQuery.disableAnimationsOf(context);
}

Duration kvMotionDuration(
  BuildContext context,
  Duration normal, {
  Duration reduced = KvMotion.reducedFade,
}) {
  return kvReduceMotion(context) ? reduced : normal;
}

/// Fade plus a short slide. Reduced motion keeps only the fade.
Widget kvFadeSlide({
  required Animation<double> animation,
  required Widget child,
  required Offset begin,
  required bool reduceMotion,
}) {
  final fade = FadeTransition(opacity: animation, child: child);
  if (reduceMotion) {
    return fade;
  }
  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween<Offset>(begin: begin, end: Offset.zero).animate(animation),
      child: child,
    ),
  );
}

class KvPageTransitionsBuilder extends PageTransitionsBuilder {
  const KvPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = kvReduceMotion(context);
    final curved = CurvedAnimation(
      parent: animation,
      curve: KvMotion.easeOutStrong,
      reverseCurve: KvMotion.easeOutStrong,
    );
    return kvFadeSlide(
      animation: curved,
      begin: const Offset(KvMotion.pageSlide, 0),
      reduceMotion: reduce,
      child: child,
    );
  }
}

const PageTransitionsTheme kvPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: KvPageTransitionsBuilder(),
    TargetPlatform.iOS: KvPageTransitionsBuilder(),
    TargetPlatform.linux: KvPageTransitionsBuilder(),
    TargetPlatform.macOS: KvPageTransitionsBuilder(),
    TargetPlatform.windows: KvPageTransitionsBuilder(),
    TargetPlatform.fuchsia: KvPageTransitionsBuilder(),
  },
);

Future<T?> kvShowDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
}) {
  final reduce = kvReduceMotion(context);
  final label =
      barrierLabel ?? MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: label,
    barrierColor: barrierColor ?? Colors.black54,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    anchorPoint: anchorPoint,
    transitionDuration: KvMotion.reducedFade,
    pageBuilder: (context, animation, secondaryAnimation) {
      final child = builder(context);
      return useSafeArea ? SafeArea(child: child) : child;
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      if (reduce) {
        return FadeTransition(opacity: animation, child: child);
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: KvMotion.dialogScale,
            end: 1,
          ).animate(
            CurvedAnimation(parent: animation, curve: KvMotion.easeOutStrong),
          ),
          child: child,
        ),
      );
    },
  );
}

Future<T?> kvShowModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  double scrollControlDisabledMaxHeightRatio = 9.0 / 16.0,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
}) {
  final reduce = kvReduceMotion(context);
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    backgroundColor: backgroundColor,
    barrierLabel: barrierLabel,
    elevation: elevation,
    shape: shape,
    clipBehavior: clipBehavior,
    constraints: constraints,
    barrierColor: barrierColor,
    isScrollControlled: isScrollControlled,
    scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    showDragHandle: showDragHandle,
    useSafeArea: useSafeArea,
    routeSettings: routeSettings,
    transitionAnimationController: transitionAnimationController,
    anchorPoint: anchorPoint,
    sheetAnimationStyle: AnimationStyle(
      curve: reduce ? Curves.linear : KvMotion.sheetCurve,
      duration: reduce ? KvMotion.reducedFade : KvMotion.sheet,
      reverseCurve: reduce ? Curves.linear : KvMotion.sheetCurve,
      reverseDuration: reduce ? KvMotion.reducedFade : KvMotion.pageExit,
    ),
  );
}
