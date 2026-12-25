import 'dart:async';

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
      position: Tween<Offset>(
        begin: begin,
        end: Offset.zero,
      ).animate(animation),
      child: child,
    ),
  );
}

/// Fade plus a pixel slide. Used for tab and filter switches.
Widget kvFadeSlidePx({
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
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = 1 - animation.value;
        return Transform.translate(
          offset: Offset(begin.dx * t, begin.dy * t),
          child: child,
        );
      },
      child: child,
    ),
  );
}

class KvPageTransitionsBuilder extends PageTransitionsBuilder {
  const KvPageTransitionsBuilder();

  @override
  Duration get transitionDuration => KvMotion.pageEnter;

  @override
  Duration get reverseTransitionDuration => KvMotion.pageExit;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduce = kvReduceMotion(context);
    if (reduce) {
      return FadeTransition(opacity: animation, child: child);
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    final incoming = CurvedAnimation(
      parent: animation,
      curve: KvMotion.easeOutStrong,
      reverseCurve: KvMotion.easeOutSnappy,
    );
    final outgoing = CurvedAnimation(
      parent: secondaryAnimation,
      curve: KvMotion.easeOutStrong,
      reverseCurve: KvMotion.easeOutSnappy,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-KvMotion.pageParallax * sign, 0),
      ).animate(outgoing),
      child: ScaleTransition(
        scale: Tween<double>(
          begin: 1,
          end: KvMotion.pageScaleBack,
        ).animate(outgoing),
        child: kvFadeSlide(
          animation: incoming,
          begin: Offset(KvMotion.pageSlide * sign, 0),
          reduceMotion: false,
          child: child,
        ),
      ),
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

class KvDialogRoute<T> extends RawDialogRoute<T> {
  KvDialogRoute({
    required super.pageBuilder,
    super.barrierDismissible,
    super.barrierLabel,
    super.barrierColor,
    required super.transitionDuration,
    required this.reverseDuration,
    required super.transitionBuilder,
    super.settings,
    super.anchorPoint,
    super.traversalEdgeBehavior,
  });

  final Duration reverseDuration;

  @override
  Duration get reverseTransitionDuration => reverseDuration;
}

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
      barrierLabel ??
      MaterialLocalizations.of(context).modalBarrierDismissLabel;
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    KvDialogRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierLabel: label,
      barrierColor: barrierColor ?? Colors.black54,
      settings: routeSettings,
      anchorPoint: anchorPoint,
      traversalEdgeBehavior: traversalEdgeBehavior,
      transitionDuration: reduce ? KvMotion.reducedFade : KvMotion.dialog,
      reverseDuration: reduce ? KvMotion.reducedFade : KvMotion.dialogExit,
      pageBuilder: (context, animation, secondaryAnimation) {
        final child = builder(context);
        return useSafeArea ? SafeArea(child: child) : child;
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        if (reduce) {
          return FadeTransition(opacity: animation, child: child);
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: KvMotion.easeOutStrong,
          reverseCurve: KvMotion.easeOutSnappy,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(
              begin: KvMotion.dialogScale,
              end: 1,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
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
      reverseDuration: reduce ? KvMotion.reducedFade : KvMotion.sheetExit,
    ),
  );
}

/// Staggered fade and 14px rise for the first vault rows after unlock.
class KvListEntrance extends StatefulWidget {
  const KvListEntrance({
    super.key,
    required this.index,
    required this.epoch,
    required this.child,
  });

  final int index;
  final int epoch;
  final Widget child;

  @override
  State<KvListEntrance> createState() => _KvListEntranceState();
}

class _KvListEntranceState extends State<KvListEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: KvMotion.listEnter,
  );
  Timer? _delay;
  int _playedEpoch = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void didUpdateWidget(covariant KvListEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epoch != widget.epoch) {
      _play();
    }
  }

  void _play() {
    final reduce = kvReduceMotion(context);
    final stagger =
        widget.index >= 0 && widget.index < KvMotion.listStaggerCount;
    if (reduce || !stagger) {
      _controller.value = 1;
      _playedEpoch = widget.epoch;
      return;
    }
    if (_playedEpoch == widget.epoch && _controller.value == 1) {
      return;
    }
    _playedEpoch = widget.epoch;
    _controller.value = 0;
    _delay?.cancel();
    final delay = KvMotion.listStagger * widget.index;
    _delay = Timer(delay, () {
      if (!mounted || _playedEpoch != widget.epoch) {
        return;
      }
      _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kvReduceMotion(context) ||
        widget.index < 0 ||
        widget.index >= KvMotion.listStaggerCount) {
      return widget.child;
    }
    final curved = CurvedAnimation(
      parent: _controller,
      curve: KvMotion.easeOutStrong,
    );
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, KvMotion.listSlidePx * (1 - curved.value)),
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Unlock / cover to vault: fade, scale from 0.94, and a short upward lift.
Widget kvUnlockTransition({
  required Animation<double> animation,
  required Widget child,
  required bool reduceMotion,
}) {
  final fade = FadeTransition(opacity: animation, child: child);
  if (reduceMotion) {
    return fade;
  }
  return FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween<double>(
        begin: KvMotion.unlockScale,
        end: 1,
      ).animate(animation),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, KvMotion.unlockLiftPx * (1 - animation.value)),
            child: child,
          );
        },
        child: child,
      ),
    ),
  );
}

String kvItemHeroTag(String id, {required bool favoriteSection}) {
  return favoriteSection ? 'kv-item-icon-fav-$id' : 'kv-item-icon-$id';
}

/// Lets looping motion pause in widget tests that set app motion to zero.
class KvAppMotion extends InheritedWidget {
  const KvAppMotion({super.key, required this.looping, required super.child});

  final bool looping;

  static bool loopingOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<KvAppMotion>()?.looping ??
        true;
  }

  @override
  bool updateShouldNotify(KvAppMotion oldWidget) =>
      looping != oldWidget.looping;
}

bool kvLoopingMotion(BuildContext context) {
  return !kvReduceMotion(context) && KvAppMotion.loopingOf(context);
}
