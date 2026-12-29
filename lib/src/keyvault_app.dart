import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/adaptive_layout.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/cover_screen.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/desktop_shortcuts.dart';
import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/screens.dart';
import 'package:keyvault/src/secure_screen.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:keyvault/src/copy_toast.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/list_index.dart';
import 'package:keyvault/src/vault_pages.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_shader.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:keyvault/src/vault_features.dart';
import 'package:material_ui/material_ui.dart';

class KeyvaultApp extends StatefulWidget {
  const KeyvaultApp({
    super.key,
    required this.core,
    required this.settings,
    required this.biometrics,
    required this.vaultPath,
    this.screenshot,
    this.lightOnly = false,
    this.trackIdle = true,
    this.textScale = 1,
    this.forcedDirection,
    this.motion = const Duration(milliseconds: 180),
    this.stagedRestore,
    this.clock,
  });

  final VaultCore core;
  final SettingsStore settings;
  final BiometricStore biometrics;
  final String vaultPath;
  final String? screenshot;
  final bool lightOnly;
  final bool trackIdle;
  final double textScale;
  final TextDirection? forcedDirection;
  final Duration motion;

  /// Test hook: open restore with this backup already chosen.
  final String? stagedRestore;

  /// Test clock for idle and biometric lifecycle. Production uses the wall clock.
  final DateTime Function()? clock;

  @override
  State<KeyvaultApp> createState() => _KeyvaultAppState();
}

class _KeyvaultAppState extends State<KeyvaultApp> with WidgetsBindingObserver {
  late final VaultController _controller;
  late final AppLifecycleListener _lifecycle;
  final _navigatorKey = GlobalKey<NavigatorState>();
  Size? _lastSize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = VaultController(
      core: widget.core,
      settings: widget.settings,
      biometrics: widget.biometrics,
      vaultPath: widget.vaultPath,
      trackIdle: widget.trackIdle,
      now: widget.clock,
    );
    _lifecycle = AppLifecycleListener(
      onHide: () => _controller.handleAppBackgrounded(),
      onPause: () => _controller.handleAppBackgrounded(),
      onResume: () {
        _controller.settleLeaveOnResume();
        _controller.onAppResumed();
      },
    );
    _controller.addListener(() {
      if (!mounted) {
        return;
      }
      if (_controller.phase != VaultPhase.ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navigator = _navigatorKey.currentState;
          if (navigator != null && navigator.canPop()) {
            navigator.popUntil((route) => route.isFirst);
          }
        });
      }
      setState(() {});
    });
    SecureWindow.listenLifecycle(
      onPaused: _controller.handleAppBackgrounded,
      onResumed: () {
        _controller.settleLeaveOnResume();
        _controller.onAppResumed();
      },
    );
    SecureWindow.setSecure(!widget.settings.allowScreenshots);
    configureDesktopWindow();
    setCloseToTrayNative(widget.settings.closeToTray);
    _controller.start(screenshot: widget.screenshot).then((_) {
      final staged = widget.stagedRestore;
      if (!mounted || staged == null) {
        return;
      }
      _controller.beginRestore();
      _controller.stageRestoreFile(staged);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    final navigator = _navigatorKey.currentState;
    // A dialog, menu, sheet, or pushed page sits above the shell. Close that
    // first. PopScope on the shell would otherwise swallow the gesture.
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return true;
    }
    if (_controller.handleBack()) {
      return true;
    }
    return false;
  }

  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    final previous = _lastSize;
    _lastSize = size;
    if (previous == null) {
      return;
    }
    final wasCover =
        previous.width < kMiniCoverMaxWidth &&
        previous.height < kMiniCoverMaxHeight;
    final isCover =
        size.width < kMiniCoverMaxWidth && size.height < kMiniCoverMaxHeight;
    if (!wasCover &&
        isCover &&
        _controller.phase == VaultPhase.ready &&
        !_controller.settings.coverTwoFactorGlance) {
      _controller.lock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.settleLeaveOnResume();
      _controller.onAppResumed();
      return;
    }
    if (_controller.finishPendingLeave()) {
      return;
    }
    final background =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (background) {
      _controller.handleAppBackgrounded();
      return;
    }
    if (state == AppLifecycleState.inactive) {
      _controller.setForeground(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = _controller.settings.languageCode;
    final settings = _controller.settings;
    final mode = widget.lightOnly
        ? ThemeMode.light
        : switch (settings.theme) {
            AppThemeChoice.light => ThemeMode.light,
            AppThemeChoice.system => ThemeMode.system,
            AppThemeChoice.dark => ThemeMode.dark,
          };
    final home = _Home(controller: _controller, motion: widget.motion);
    return Listener(
      onPointerDown: (_) => _controller.bumpActivity(),
      child: MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: keyvaultTheme(Brightness.light),
        darkTheme: keyvaultTheme(Brightness.dark),
        themeMode: mode,
        locale: language == null ? null : Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorKey: _navigatorKey,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            key: const Key('keyvault-system-bars'),
            value: keyvaultStatusBar(Theme.of(context).brightness),
            child: MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(widget.textScale),
              ),
              child: Directionality(
                textDirection:
                    widget.forcedDirection ?? Directionality.of(context),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
        home: KvAppMotion(
          looping: widget.motion != Duration.zero,
          child: DesktopShortcuts(controller: _controller, child: home),
        ),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({required this.controller, required this.motion});

  final VaultController controller;
  final Duration motion;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  VaultPhase? _lastPhase;
  bool _unlockBurst = false;
  Timer? _burstHide;

  VaultController get controller => widget.controller;
  Duration get motion => widget.motion;

  @override
  void initState() {
    super.initState();
    _lastPhase = controller.phase;
    controller.addListener(_onPhase);
  }

  @override
  void didUpdateWidget(covariant _Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_onPhase);
      controller.addListener(_onPhase);
    }
  }

  void _onPhase() {
    if (!mounted) {
      return;
    }
    final phase = controller.phase;
    if (_lastPhase == VaultPhase.unlock &&
        phase == VaultPhase.ready &&
        motion != Duration.zero &&
        !kvReduceMotion(context)) {
      _burstHide?.cancel();
      setState(() => _unlockBurst = true);
      _burstHide = Timer(KvMotion.unlockBurst, _hideUnlockBurst);
    } else if (phase != VaultPhase.ready && _unlockBurst) {
      _hideUnlockBurst();
    }
    _lastPhase = phase;
  }

  void _hideUnlockBurst() {
    _burstHide?.cancel();
    _burstHide = null;
    if (mounted && _unlockBurst) {
      setState(() => _unlockBurst = false);
    } else {
      _unlockBurst = false;
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onPhase);
    _burstHide?.cancel();
    _unlockBurst = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Pages are controller state, not routes. Take the gesture so Android does
    // not finish the activity. Routes above this shell are closed in
    // didPopRoute. At the root, the activity moves the task to the background.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        // Reached only when didPopRoute left the shell in place, which is the
        // root screen. Background the task instead of finishing the activity.
        if (!controller.handleBack()) {
          SystemNavigator.pop();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final spec = resolveAdaptive(
            Size(constraints.maxWidth, constraints.maxHeight),
            MediaQuery.displayFeaturesOf(context),
          );
          final cover =
              spec.isMiniCover &&
              (controller.phase == VaultPhase.unlock ||
                  controller.phase == VaultPhase.ready);
          final reduce = kvReduceMotion(context);
          final instant = motion == Duration.zero;
          final phaseChild = cover
              ? CoverScreen(controller: controller)
              : switch (controller.phase) {
                  VaultPhase.loading => Scaffold(
                    body: Center(child: Text(l10n.working)),
                  ),
                  VaultPhase.welcome => WelcomeScreen(controller: controller),
                  VaultPhase.create => CreateVaultScreen(
                    controller: controller,
                  ),
                  VaultPhase.restore => RestoreScreen(controller: controller),
                  VaultPhase.unlock => UnlockScreen(controller: controller),
                  VaultPhase.biometric => BiometricOptInScreen(
                    controller: controller,
                  ),
                  VaultPhase.ready => _VaultShell(
                    controller: controller,
                    motion: motion,
                    spec: spec,
                  ),
                };
          return _CopyToast(
            controller: controller,
            child: Stack(
              children: [
                AnimatedSwitcher(
                  duration: instant
                      ? Duration.zero
                      : reduce
                      ? KvMotion.reducedFade
                      : KvMotion.unlock,
                  reverseDuration: instant
                      ? Duration.zero
                      : reduce
                      ? KvMotion.reducedFade
                      : KvMotion.pageExit,
                  switchInCurve: KvMotion.easeOutStrong,
                  switchOutCurve: KvMotion.easeOutSnappy,
                  transitionBuilder: (child, animation) {
                    return kvUnlockTransition(
                      animation: animation,
                      reduceMotion: reduce || instant,
                      child: child,
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(
                      cover
                          ? 'cover-${controller.phase.name}'
                          : controller.phase.name,
                    ),
                    child: phaseChild,
                  ),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: TamperBanner(),
                ),
                if (_unlockBurst)
                  Positioned.fill(
                    child: KvUnlockBurst(
                      play: true,
                      onCompleted: _hideUnlockBurst,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VaultShell extends StatefulWidget {
  const _VaultShell({
    required this.controller,
    required this.motion,
    required this.spec,
  });

  final VaultController controller;
  final Duration motion;
  final AdaptiveSpec spec;

  @override
  State<_VaultShell> createState() => _VaultShellState();
}

class _VaultShellState extends State<_VaultShell> {
  VaultSection? _lastSection;
  bool _lastCanBack = false;
  bool _tabSwitch = true;
  bool _goingBack = false;

  VaultController get controller => widget.controller;
  AdaptiveSpec get spec => widget.spec;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final desktopShell = isDesktopOs && spec.size.width >= kDesktopMinWidth;
    final phone = spec.usesPhoneBar && !desktopShell;
    final split = spec.isDualPane || spec.isTriPane || desktopShell;
    final phoneChrome = phone && !controller.canBack;
    final reduce = kvReduceMotion(context);
    final sectionChanged =
        _lastSection != null && _lastSection != controller.section;
    final depthChanged = _lastCanBack != controller.canBack;
    if (sectionChanged && !controller.canBack && !_lastCanBack) {
      _tabSwitch = true;
      _goingBack = false;
    } else if (depthChanged || controller.canBack || _lastCanBack) {
      _tabSwitch = false;
      _goingBack = _lastCanBack && !controller.canBack;
    }
    _lastSection = controller.section;
    _lastCanBack = controller.canBack;
    final instant = widget.motion == Duration.zero;
    final duration = instant
        ? Duration.zero
        : reduce
        ? KvMotion.reducedFade
        : _tabSwitch
        ? KvMotion.tabSwitch
        : KvMotion.pageEnter;
    if (spec.flexMode &&
        (controller.openItemId != null || controller.showingGenerator)) {
      return _FlexShell(controller: controller, spec: spec);
    }
    return Scaffold(
      resizeToAvoidBottomInset: true,
      extendBody: false,
      appBar: split
          ? null
          : AppBar(
              title: Text(vaultTitle(l10n, controller)),
              leading: controller.backStaysInApp
                  ? IconButton(
                      tooltip: l10n.back,
                      onPressed: () {
                        controller.handleBack();
                      },
                      style: IconButton.styleFrom(shape: const CircleBorder()),
                      icon: const Icon(Icons.arrow_back),
                    )
                  : null,
            ),
      body: SafeArea(
        top: split,
        bottom: false,
        child: PageTransitionSwitcher(
          duration: duration,
          reverse: _goingBack && !_tabSwitch,
          transitionBuilder: (child, primary, secondary) {
            if (reduce || instant) {
              return FadeTransition(opacity: primary, child: child);
            }
            if (_tabSwitch) {
              return FadeThroughTransition(
                animation: primary,
                secondaryAnimation: secondary,
                fillColor: Colors.transparent,
                child: child,
              );
            }
            return SharedAxisTransition(
              animation: primary,
              secondaryAnimation: secondary,
              transitionType: SharedAxisTransitionType.horizontal,
              fillColor: Colors.transparent,
              child: child,
            );
          },
          child: KeyedSubtree(
            key: ValueKey(
              '${controller.section.name}-${controller.canBack}-'
              '${controller.openItemId}-${controller.adding}-'
              '${controller.settingsPage}-${controller.sharingPane.name}-'
              '${controller.importPane.name}-'
              '${controller.auditKind}-${controller.showingGenerator}',
            ),
            child: phone
                ? VaultBody(
                    controller: controller,
                    slot: VaultSlot.compact,
                    desktop: false,
                    hideSearch: spec.isLargeSlab,
                    hostBulkBar: true,
                  )
                : _PaneRow(
                    controller: controller,
                    spec: spec,
                    desktopShell: desktopShell,
                  ),
          ),
        ),
      ),
      bottomNavigationBar: phoneChrome
          ? AnimatedSwitcher(
              duration: instant
                  ? Duration.zero
                  : reduce
                  ? KvMotion.reducedFade
                  : KvMotion.barEnter,
              reverseDuration: instant
                  ? Duration.zero
                  : reduce
                  ? KvMotion.reducedFade
                  : KvMotion.barExit,
              switchInCurve: KvMotion.easeOutStrong,
              switchOutCurve: KvMotion.easeOutStrong,
              transitionBuilder: (child, animation) {
                if (reduce) {
                  return FadeTransition(opacity: animation, child: child);
                }
                return kvFadeSlide(
                  animation: animation,
                  begin: const Offset(0, KvMotion.barSlide),
                  reduceMotion: false,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: KvMotion.selectEnterScale,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: controller.selecting
                  ? KeyedSubtree(
                      key: const ValueKey('bulk-host'),
                      child: BulkActionBar(controller: controller),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('phone-bar-host'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (spec.isLargeSlab &&
                              controller.section == VaultSection.items &&
                              !controller.canBack)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: ItemSearchField(
                                controller: controller,
                                showSort: true,
                                hint: l10n.searchItems(controller.items.length),
                              ),
                            ),
                          _PhoneBar(controller: controller),
                        ],
                      ),
                    ),
            )
          : null,
    );
  }
}

String _flexCopyCodeLabel(AppLocalizations l10n, VaultController controller) {
  final item = controller.readOpenItem(includeSecrets: true);
  if (item == null) {
    return l10n.copyCode;
  }
  final secret = fieldValue(item, 'totp');
  if (secret.isEmpty) {
    return l10n.copyCode;
  }
  try {
    return '${l10n.copyCode}  ${formatTotpCode(controller.totp(secret).code)}';
  } catch (_) {
    return l10n.copyCode;
  }
}

class _SlimRail extends StatelessWidget {
  const _SlimRail({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget dest(VaultSection section, IconData icon, String label) {
      final selected = controller.section == section;
      return IconButton(
        tooltip: label,
        onPressed: () => controller.showSection(section),
        style: IconButton.styleFrom(
          backgroundColor: selected
              ? scheme.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          shape: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
        ),
        icon: Icon(
          icon,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        ),
      );
    }

    return Column(
      children: [
        const SizedBox(height: 8),
        _AddOpenContainer(
          controller: controller,
          closed: IconButton(
            tooltip: l10n.addItem,
            onPressed: () {},
            style: IconButton.styleFrom(shape: const CircleBorder()),
            icon: const Icon(Icons.add),
          ),
        ),
        dest(VaultSection.items, Icons.list_alt, l10n.allItems),
        dest(VaultSection.browse, Icons.grid_view, l10n.browse),
        dest(VaultSection.audit, Icons.health_and_safety_outlined, l10n.audit),
        dest(VaultSection.settings, Icons.settings, l10n.settings),
      ],
    );
  }
}

class _PaneRow extends StatelessWidget {
  const _PaneRow({
    required this.controller,
    required this.spec,
    this.desktopShell = false,
  });

  final VaultController controller;
  final AdaptiveSpec spec;
  final bool desktopShell;

  @override
  Widget build(BuildContext context) {
    if (spec.isTriPane || desktopShell) {
      final folds = spec.verticalFolds;
      final leftGutter = hingeGutter(
        folds.isEmpty ? null : folds.first,
        kTriHingeGutter,
      );
      final rightGutter = hingeGutter(
        folds.length > 1 ? folds[1] : null,
        kTriHingeGutter,
      );
      return Row(
        children: [
          SizedBox(width: 360, child: _Rail(controller: controller)),
          SizedBox(width: leftGutter),
          SizedBox(
            width: 400,
            child: VaultBody(
              controller: controller,
              slot: VaultSlot.primary,
              desktop: true,
            ),
          ),
          SizedBox(width: rightGutter),
          Expanded(
            child: VaultBody(
              controller: controller,
              slot: VaultSlot.secondary,
              desktop: true,
            ),
          ),
        ],
      );
    }
    final fold = spec.verticalFolds.isEmpty ? null : spec.verticalFolds.first;
    final gutter = hingeGutter(fold, kDualHingeGutter);
    final leftWidth = fold == null
        ? (spec.size.width - gutter) / 2
        : fold.bounds.left;
    return Row(
      children: [
        SizedBox(
          width: leftWidth,
          child: Row(
            children: [
              SizedBox(width: 72, child: _SlimRail(controller: controller)),
              Expanded(
                child: VaultBody(
                  controller: controller,
                  slot: VaultSlot.primary,
                  desktop: false,
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: gutter),
        Expanded(
          child: VaultBody(
            controller: controller,
            slot: VaultSlot.secondary,
            desktop: false,
          ),
        ),
      ],
    );
  }
}

class _FlexShell extends StatelessWidget {
  const _FlexShell({required this.controller, required this.spec});

  final VaultController controller;
  final AdaptiveSpec spec;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final feature = spec.flexFeature!;
    final topHeight = (feature.bounds.top - kFlexPaneInset).clamp(
      80.0,
      spec.size.height,
    );
    final bottomTop = feature.bounds.bottom + kFlexPaneInset;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          SizedBox(
            height: topHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.flexReadOnly,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ClipRect(
                      child: controller.showingGenerator
                          ? GeneratorPage(controller: controller)
                          : ItemDetailPage(
                              controller: controller,
                              readOnly: true,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: (bottomTop - topHeight).clamp(kFlexHingeGutter, 80)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (controller.openItemId != null) ...[
                    KvFilledButton(
                      label: _flexCopyCodeLabel(l10n, controller),
                      icon: Icons.copy,
                      onPressed: () {
                        final item = controller.readOpenItem(
                          includeSecrets: true,
                        );
                        if (item == null) {
                          return;
                        }
                        final secret = fieldValue(item, 'totp');
                        if (secret.isEmpty) {
                          return;
                        }
                        try {
                          controller.copy(
                            controller.totp(secret).code,
                            kind: CopyKind.otp,
                          );
                        } catch (_) {}
                      },
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        final id = controller.openItemId;
                        if (id == null) {
                          return;
                        }
                        final secret = controller.readSecret(id, 'password');
                        if (secret != null) {
                          controller.copy(
                            secret,
                            kind: CopyKind.password,
                            itemId: id,
                          );
                        }
                      },
                      child: Text(l10n.copyPassword),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              final item = controller.readOpenItem();
                              if (item == null) {
                                return;
                              }
                              controller.copy(
                                fieldValue(item, 'username'),
                                kind: CopyKind.username,
                              );
                            },
                            child: Text(l10n.copyUsername),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              controller.revealPassword =
                                  !controller.revealPassword;
                              controller.refreshVisible();
                            },
                            child: Text(l10n.revealAction),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: controller.handleBack,
                          child: Text(l10n.allItems),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: controller.lock,
                          child: Text(l10n.lockNow),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneBar extends StatefulWidget {
  const _PhoneBar({required this.controller});

  final VaultController controller;

  @override
  State<_PhoneBar> createState() => _PhoneBarState();
}

class _PhoneBarState extends State<_PhoneBar> {
  final _trackKey = GlobalKey();
  final _tabKeys = <VaultSection, GlobalKey>{
    for (final section in VaultSection.values) section: GlobalKey(),
  };
  Rect? _pill;

  VaultController get controller => widget.controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(covariant _PhoneBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) {
      return;
    }
    final selected =
        _tabKeys[controller.section]?.currentContext?.findRenderObject()
            as RenderBox?;
    final track = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (selected == null ||
        track == null ||
        !selected.hasSize ||
        !track.hasSize) {
      return;
    }
    final offset = selected.localToGlobal(Offset.zero, ancestor: track);
    const pillHeight = 46.0;
    final width = selected.size.width < 72 ? 72.0 : selected.size.width - 8;
    final left = offset.dx + (selected.size.width - width) / 2;
    final top = (track.size.height - pillHeight) / 2;
    final next = Rect.fromLTWH(left, top, width, pillHeight);
    if (_pill != next) {
      setState(() => _pill = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final showLabels = MediaQuery.textScalerOf(context).scale(1) < 1.7;
    final barColor = dark ? KvColors.darkBar : KvColors.lightBar;
    final glass = vaultGlass(context);
    final reduce = kvReduceMotion(context);
    // The circle stays 56dp, centred, and 10dp above the 64dp bar.
    // One pill has a circular notch so the circle does not sit on the fill.
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Stack(
        key: _trackKey,
        children: [
          if (_pill != null)
            KvSpringRect(
              rect: _pill!,
              reduceMotion: reduce,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const Key('vault-nav-pill'),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              _item(
                context,
                VaultSection.items,
                Icons.list_alt,
                l10n.allItems,
                showLabels,
              ),
              _item(
                context,
                VaultSection.browse,
                Icons.grid_view,
                l10n.browse,
                showLabels,
              ),
              const SizedBox(width: kNotchShoulder * 2),
              _item(
                context,
                VaultSection.audit,
                Icons.health_and_safety_outlined,
                l10n.audit,
                showLabels,
              ),
              _item(
                context,
                VaultSection.settings,
                Icons.settings,
                l10n.settings,
                showLabels,
              ),
            ],
          ),
        ],
      ),
    );
    final barChild = ClipPath(
      key: const Key('vault-bar-clip'),
      clipper: const _NotchedBarClipper(),
      child: SizedBox(height: kBarHeight, child: row),
    );
    final bar = glass
        ? GlassPanel(
            key: const Key('vault-bar'),
            blur: true,
            radius: kBarHeight / 2,
            shape: const NotchedPillBorder(),
            child: barChild,
          )
        : DecoratedBox(
            decoration: ShapeDecoration(
              shape: NotchedPillBorder(
                side: BorderSide(
                  color: dark ? KvColors.darkBarEdge : KvColors.lightBarEdge,
                  width: 1,
                ),
              ),
              shadows: dark ? const <BoxShadow>[] : KvShadows.barLight,
            ),
            child: Material(
              key: const Key('vault-bar'),
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              color: barColor,
              shape: NotchedPillBorder(
                side: BorderSide(
                  color: dark ? KvColors.darkBarEdge : KvColors.lightBarEdge,
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: barChild,
            ),
          );
    final addButton = _AddOpenContainer(
      controller: controller,
      closed: glass
          ? GlassPanel(
              blur: true,
              radius: kAddButtonSize / 2,
              pressable: true,
              child: ClipOval(
                clipBehavior: Clip.antiAlias,
                child: Material(
                  key: const Key('vault-add-material'),
                  type: MaterialType.transparency,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    width: kAddButtonSize,
                    height: kAddButtonSize,
                    child: IconButton(
                      tooltip: l10n.addItem,
                      onPressed: () {},
                      style: IconButton.styleFrom(shape: const CircleBorder()),
                      icon: Icon(
                        Icons.add,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            )
          : FloatingActionButton(
              tooltip: l10n.addItem,
              onPressed: () {},
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              backgroundColor: barColor,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              shape: CircleBorder(
                side: BorderSide(
                  color: dark ? KvColors.darkBarEdge : KvColors.lightBarEdge,
                  width: 1,
                ),
              ),
              child: const Icon(Icons.add),
            ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + safeBottom),
      child: SizedBox(
        height: kBarHeight,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            bar,
            Positioned(top: kAddButtonTop, child: addButton),
          ],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    VaultSection section,
    IconData icon,
    String label,
    bool showLabel,
  ) {
    return Expanded(
      child: KeyedSubtree(
        key: _tabKeys[section],
        child: _MenuTab(
          controller: controller,
          section: section,
          label: label,
          showLabel: showLabel,
        ),
      ),
    );
  }
}

class _NotchedBarClipper extends CustomClipper<Path> {
  const _NotchedBarClipper();

  @override
  Path getClip(Size size) => notchedPillPath(Offset.zero & size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _MenuTab extends StatefulWidget {
  const _MenuTab({
    required this.controller,
    required this.section,
    required this.label,
    required this.showLabel,
  });

  final VaultController controller;
  final VaultSection section;
  final String label;
  final bool showLabel;

  @override
  State<_MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<_MenuTab>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  void _setPressed(bool value) {
    if (_pressed == value) {
      return;
    }
    setState(() => _pressed = value);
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
    final selected = widget.controller.section == widget.section;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = selected
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final filled = switch (widget.section) {
      VaultSection.items => Icons.list_alt,
      VaultSection.browse => Icons.grid_view,
      VaultSection.audit => Icons.health_and_safety,
      VaultSection.settings => Icons.settings,
    };
    final outlined = switch (widget.section) {
      VaultSection.items => Icons.list_alt_outlined,
      VaultSection.browse => Icons.grid_view_outlined,
      VaultSection.audit => Icons.health_and_safety_outlined,
      VaultSection.settings => Icons.settings_outlined,
    };
    final pressFill = dark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);
    final fill = _pressed ? pressFill : Colors.transparent;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: widget.label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: GestureDetector(
          key: Key('vault-tab-${widget.section.name}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: () => widget.controller.showSection(widget.section),
          child: AnimatedBuilder(
            animation: _scale,
            builder: (context, child) {
              return Transform.scale(scale: _scale.value, child: child);
            },
            child: AnimatedContainer(
              key: Key('vault-tab-pill-${widget.section.name}'),
              duration: reduceMotion ? Duration.zero : KvMotion.short,
              curve: KvMotion.easeOutStrong,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Semantics(
                button: true,
                selected: selected,
                label: widget.label,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      selected ? filled : outlined,
                      color: color,
                      applyTextScaling: false,
                    ),
                    if (widget.showLabel) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final extended = size.width >= 1100;
    final short = size.height < 480;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final barColor = dark ? KvColors.darkBar : KvColors.lightBar;
    final rail = NavigationRail(
      backgroundColor: Colors.transparent,
      extended: extended,
      selectedIndex: controller.section.index,
      onDestinationSelected: (index) =>
          controller.showSection(VaultSection.values[index]),
      labelType: extended || short
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      selectedIconTheme: IconThemeData(color: scheme.primary),
      unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      indicatorColor: scheme.primary.withValues(alpha: 0.16),
      indicatorShape: const StadiumBorder(),
      leading: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _AddOpenContainer(
          controller: controller,
          closed: FloatingActionButton(
            tooltip: l10n.addItem,
            onPressed: () {},
            elevation: 4,
            shape: const CircleBorder(),
            child: const Icon(Icons.add),
          ),
        ),
      ),
      destinations: [
        NavigationRailDestination(
          icon: const Icon(Icons.list_alt),
          label: Text(l10n.allItems),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.grid_view),
          label: Text(l10n.browse),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.health_and_safety_outlined),
          label: Text(l10n.audit),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.settings),
          label: Text(l10n.settings),
        ),
      ],
    );
    final quietRail = Theme(
      data: Theme.of(context).copyWith(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
      ),
      child: rail,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, short ? 8 : 12, 0, short ? 8 : 12),
      child: vaultGlass(context)
          ? GlassPanel(blur: true, radius: 28, child: quietRail)
          : Material(
              elevation: 6,
              shadowColor: Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
              color: barColor,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: quietRail,
            ),
    );
  }
}

Color kvContainerFill(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (!dark) {
    return Colors.white;
  }
  return vaultGlass(context)
      ? const Color(0xFF1A1A1A)
      : const Color(0xFF000000);
}

class _AddOpenContainer extends StatelessWidget {
  const _AddOpenContainer({required this.controller, required this.closed});

  final VaultController controller;
  final Widget closed;

  @override
  Widget build(BuildContext context) {
    final fill = kvContainerFill(context);
    final reduce = kvReduceMotion(context);
    return OpenContainer<void>(
      tappable: true,
      closedColor: fill,
      openColor: fill,
      middleColor: fill,
      closedElevation: 0,
      openElevation: 0,
      closedShape: const CircleBorder(),
      openShape: const RoundedRectangleBorder(),
      transitionDuration: reduce ? KvMotion.reducedFade : KvMotion.pageEnter,
      closedBuilder: (context, open) {
        return Stack(
          alignment: Alignment.center,
          children: [
            IgnorePointer(child: closed),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: open,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        );
      },
      openBuilder: (context, _) {
        return Scaffold(
          backgroundColor: fill,
          body: SafeArea(child: AddItemSheet(controller: controller)),
        );
      },
    );
  }
}

class _CopyToast extends StatefulWidget {
  const _CopyToast({required this.controller, required this.child});

  final VaultController controller;
  final Widget child;

  @override
  State<_CopyToast> createState() => _CopyToastState();
}

class _CopyToastState extends State<_CopyToast>
    with SingleTickerProviderStateMixin {
  late int _seen;
  late final AnimationController _motion;
  String? _message;
  int _token = 0;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _seen = widget.controller.copyNotice;
    _motion = AnimationController(
      vsync: this,
      duration: KvMotion.dialog,
      reverseDuration: KvMotion.dialogExit,
    );
    if (_seen > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _show();
        }
      });
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _CopyToast oldWidget) {
    super.didUpdateWidget(oldWidget);
    final notice = widget.controller.copyNotice;
    if (notice != _seen) {
      _seen = notice;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _show();
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncTotpSnack();
      }
    });
  }

  void _syncTotpSnack() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    if (!widget.controller.totpCopyPending) {
      messenger.hideCurrentSnackBar();
      return;
    }
    final l10n = AppLocalizations.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.passwordCopiedTotpSoon),
          duration:
              widget.controller.totpAutoCopyDelay + const Duration(seconds: 1),
          action: SnackBarAction(
            label: l10n.copyNow,
            onPressed: () {
              widget.controller.copyPendingTotpNow();
            },
          ),
        ),
      ).closed.then((reason) {
        if (!mounted) {
          return;
        }
        if (reason == SnackBarClosedReason.action) {
          return;
        }
        if (widget.controller.totpCopyPending) {
          widget.controller.cancelPendingTotpCopy();
          widget.controller.refreshVisible();
        }
      });
  }

  String _label(AppLocalizations l10n) {
    return switch (widget.controller.copyKind) {
      CopyKind.password => l10n.passwordCopied,
      CopyKind.username => l10n.usernameCopied,
      CopyKind.otp => l10n.otpCopied,
      CopyKind.cacheCleared => l10n.iconCacheCleared,
      CopyKind.passwordUpdated => l10n.masterPasswordUpdated,
      CopyKind.vaultErased => l10n.vaultErased,
      CopyKind.kdfUpgraded => l10n.kdfUpgraded,
      CopyKind.recoveryKeyReady => l10n.recoveryKeyUpdated,
      CopyKind.hardwareKeyAdded => l10n.hardwareKeyAdded,
      CopyKind.hardwareKeyRemoved => l10n.hardwareKeyRemoved,
      CopyKind.generic => l10n.copied,
    };
  }

  Future<void> _show() async {
    final token = ++_token;
    final reduce = MediaQuery.disableAnimationsOf(context);
    setState(() => _message = _label(AppLocalizations.of(context)));
    _motion.duration = reduce ? KvMotion.reducedFade : KvMotion.dialog;
    _motion.reverseDuration = reduce
        ? KvMotion.reducedFade
        : KvMotion.dialogExit;
    if (reduce) {
      await _motion.forward(from: 0);
    } else {
      await _motion.forward(from: 0);
    }
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 2), () async {
      if (!mounted || token != _token) {
        return;
      }
      if (reduce) {
        await _motion.reverse();
      } else {
        await _motion.reverse();
      }
      if (mounted && token == _token) {
        setState(() => _message = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final message = _message;
    return Stack(
      children: [
        widget.child,
        if (message != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _motion,
                child: kvReduceMotion(context)
                    ? Center(child: CopyToastBanner(message: message))
                    : SlideTransition(
                        position:
                            Tween<Offset>(
                              begin: const Offset(0, -0.18),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: _motion,
                                curve: KvMotion.easeOutStrong,
                              ),
                            ),
                        child: ScaleTransition(
                          scale:
                              Tween<double>(
                                begin: KvMotion.selectEnterScale,
                                end: 1,
                              ).animate(
                                CurvedAnimation(
                                  parent: _motion,
                                  curve: KvMotion.easeOutStrong,
                                ),
                              ),
                          child: Center(
                            child: CopyToastBanner(message: message),
                          ),
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
