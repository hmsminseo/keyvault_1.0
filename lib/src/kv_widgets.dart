import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_shader.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

/// Tactile press wrapper used on vault cards and primary actions.
class KvPressScale extends StatelessWidget {
  const KvPressScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PressScale(child: child);
  }
}

/// Full-width rows: state layer only, no scale.
class KvRowPress extends StatefulWidget {
  const KvRowPress({super.key, required this.child});

  final Widget child;

  @override
  State<KvRowPress> createState() => _KvRowPressState();
}

class _KvRowPressState extends State<KvRowPress> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      onPointerDown: (_) {
        if (mounted) setState(() => _down = true);
      },
      onPointerUp: (_) {
        if (mounted) setState(() => _down = false);
      },
      onPointerCancel: (_) {
        if (mounted) setState(() => _down = false);
      },
      child: AnimatedContainer(
        duration: _down ? Duration.zero : KvMotion.reducedPressFade,
        color: _down
            ? scheme.onSurface.withValues(alpha: 0.10)
            : scheme.onSurface.withValues(alpha: 0),
        child: widget.child,
      ),
    );
  }
}

/// Horizontal chip row with a gliding selected pill.
class KvGlidingChipRow extends StatefulWidget {
  const KvGlidingChipRow({
    super.key,
    required this.selectedId,
    required this.children,
    this.height = 48,
    this.padding = const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
  });

  final String selectedId;
  final List<Widget> children;
  final double height;
  final EdgeInsetsGeometry padding;

  @override
  State<KvGlidingChipRow> createState() => _KvGlidingChipRowState();
}

class _KvGlidingChipRowState extends State<KvGlidingChipRow> {
  final _stackKey = GlobalKey();
  Rect? _pill;

  @override
  void didUpdateWidget(covariant KvGlidingChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) {
      return;
    }
    final selected = _findSelected(context);
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (selected == null ||
        stack == null ||
        !selected.hasSize ||
        !stack.hasSize) {
      return;
    }
    final offset = selected.localToGlobal(Offset.zero, ancestor: stack);
    final next = offset & selected.size;
    if (_pill != next) {
      setState(() => _pill = next);
    }
  }

  RenderBox? _findSelected(BuildContext context) {
    RenderBox? found;
    void visit(Element element) {
      if (found != null) {
        return;
      }
      final widget = element.widget;
      if (widget is KeyedSubtree &&
          widget.key == ValueKey('kv-chip-${this.widget.selectedId}')) {
        found = element.renderObject as RenderBox?;
        return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: widget.height,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        children: [
          Stack(
            key: _stackKey,
            children: [
              if (_pill != null)
                KvSpringRect(
                  rect: _pill!,
                  reduceMotion: reduce,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              Row(children: widget.children),
            ],
          ),
        ],
      ),
    );
  }
}

/// Marks a chip so [KvGlidingChipRow] can follow the selected item.
class KvChipAnchor extends StatelessWidget {
  const KvChipAnchor({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: ValueKey('kv-chip-$id'), child: child);
  }
}

enum StatusTone { ok, warn, err, info, neutral }

/// Status pill used by sync, autofill, and sharing.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final glassHi = scheme.surfaceContainerHighest;
    final (Color bg, Color fg, Border? border) = switch (tone) {
      StatusTone.ok => (
        glassHi,
        status.success,
        Border.all(color: scheme.outlineVariant),
      ),
      StatusTone.info => (
        glassHi,
        status.info,
        Border.all(color: scheme.outlineVariant),
      ),
      StatusTone.warn => (
        status.warningContainer,
        status.onWarningContainer,
        null,
      ),
      StatusTone.err => (scheme.errorContainer, scheme.onErrorContainer, null),
      StatusTone.neutral => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        null,
      ),
    };
    return Semantics(
      label: label,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: border,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class KvSectionLabel extends StatelessWidget {
  const KvSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                letterSpacing: 0.6,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Subtle `?` that opens a short plain-language explanation.
class KvHelpButton extends StatelessWidget {
  const KvHelpButton({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.settingHelpTooltip(title),
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: Icon(
        Icons.help_outline_rounded,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onPressed: () => showSettingHelp(context, title: title, body: body),
    );
  }
}

Future<void> showSettingHelp(
  BuildContext context, {
  required String title,
  required String body,
}) {
  final l10n = AppLocalizations.of(context);
  return kvShowDialog<void>(
    context: context,
    builder: (context) {
      return GlassDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.gotIt),
          ),
        ],
      );
    },
  );
}

/// Title row with an optional help button that does not steal the parent tap.
class KvTitledHelp extends StatelessWidget {
  const KvTitledHelp({
    super.key,
    required this.title,
    required this.helpTitle,
    required this.helpBody,
    this.style,
  });

  final String title;
  final String helpTitle;
  final String helpBody;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: style)),
        KvHelpButton(title: helpTitle, body: helpBody),
      ],
    );
  }
}

class KvGroup extends StatelessWidget {
  const KvGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return VaultCard(
      radius: 22,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 56,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class KvSettingsRow extends StatelessWidget {
  const KvSettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.destructive = false,
    this.helpTitle,
    this.helpBody,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool destructive;
  final String? helpTitle;
  final String? helpBody;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = !enabled
        ? scheme.onSurfaceVariant
        : destructive
        ? scheme.error
        : scheme.onSurface;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: subtitle == null ? 48 : 56),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: color, size: 24),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: color),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
                if (helpTitle != null && helpBody != null)
                  KvHelpButton(title: helpTitle!, body: helpBody!),
                if (onTap != null && trailing == null)
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class KvRadioRow extends StatelessWidget {
  const KvRadioRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? scheme.primary : scheme.outline,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class KvPage extends StatelessWidget {
  const KvPage({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ListView(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            16,
            8,
            16,
            24 + media.padding.bottom + media.viewInsets.bottom,
          ),
      children: children,
    );
  }
}

class KvBanner extends StatelessWidget {
  const KvBanner({
    super.key,
    required this.text,
    this.tone = StatusTone.warn,
    this.icon,
  });

  final String text;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final bg = switch (tone) {
      StatusTone.err => scheme.errorContainer,
      StatusTone.warn => status.warningContainer,
      _ => scheme.surfaceContainerHighest,
    };
    final fg = switch (tone) {
      StatusTone.err => scheme.onErrorContainer,
      StatusTone.warn => status.onWarningContainer,
      _ => scheme.onSurface,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon ?? Icons.info_outline, color: fg, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class KvFilledButton extends StatelessWidget {
  const KvFilledButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return KvPressScale(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
          child: icon == null
              ? Text(label, textAlign: TextAlign.center)
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

IconData kvForward(BuildContext context) {
  return Directionality.of(context) == TextDirection.rtl
      ? Icons.chevron_left
      : Icons.chevron_right;
}

/// Breathing radial aura behind a lock or brand mark.
class KvBreathingAura extends StatefulWidget {
  const KvBreathingAura({super.key, required this.child});

  final Widget child;

  @override
  State<KvBreathingAura> createState() => _KvBreathingAuraState();
}

class _KvBreathingAuraState extends State<KvBreathingAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: KvMotion.aura,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kvLoopingMotion(context)) {
      if (!_loop.isAnimating) {
        _loop.repeat(reverse: true);
      }
    } else {
      _loop
        ..stop()
        ..value = 0.45;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final glass = vaultGlass(context);
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_loop.value);
        final aura = Stack(
          key: const Key('kv-unlock-aura'),
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: 0.18 + 0.22 * t,
              child: Transform.scale(
                scale: 0.92 + 0.16 * t,
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        scheme.primary.withValues(alpha: 0.42),
                        scheme.primary.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            child!,
          ],
        );
        if (!glass) {
          return aura;
        }
        return KvAuroraLayer(child: aura);
      },
      child: widget.child,
    );
  }
}

/// Damped horizontal shake used after a wrong master password.
class KvShake extends StatefulWidget {
  const KvShake({super.key, required this.generation, required this.child});

  final int generation;
  final Widget child;

  @override
  State<KvShake> createState() => _KvShakeState();
}

class _KvShakeState extends State<KvShake> with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: KvMotion.shake,
  );

  @override
  void didUpdateWidget(covariant KvShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.generation != oldWidget.generation && widget.generation > 0) {
      if (kvReduceMotion(context)) {
        _shake.value = 0;
      } else {
        _shake.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      key: const Key('kv-unlock-shake'),
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = kvReduceMotion(context) || t == 0 || t == 1
            ? 0.0
            : KvMotion.shakePx *
                  (1 - t) *
                  ((t * 6).floor().isEven ? 1.0 : -1.0);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Pushes item detail on the root navigator so list Heroes can fly.
class KvHeroDetailHost extends StatefulWidget {
  const KvHeroDetailHost({
    super.key,
    required this.open,
    required this.detail,
    required this.onClosed,
    required this.child,
  });

  final bool open;
  final Widget detail;
  final VoidCallback onClosed;
  final Widget child;

  @override
  State<KvHeroDetailHost> createState() => _KvHeroDetailHostState();
}

class _KvHeroDetailHostState extends State<KvHeroDetailHost> {
  bool _pushed = false;

  @override
  void didUpdateWidget(covariant KvHeroDetailHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (widget.open && !_pushed) {
        _pushed = true;
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => widget.detail))
            .then((_) {
              _pushed = false;
              if (mounted && widget.open) {
                widget.onClosed();
              }
            });
      } else if (!widget.open && _pushed) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return HeroMode(enabled: !kvReduceMotion(context), child: widget.child);
  }
}

/// Favorite star with a springy pop and a short expanding ring.
class KvFavoriteStar extends StatefulWidget {
  const KvFavoriteStar({
    super.key,
    required this.favorite,
    this.color,
    this.size = 24,
  });

  final bool favorite;
  final Color? color;
  final double size;

  @override
  State<KvFavoriteStar> createState() => _KvFavoriteStarState();
}

class _KvFavoriteStarState extends State<KvFavoriteStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: KvMotion.favoritePop,
  );

  @override
  void didUpdateWidget(covariant KvFavoriteStar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.favorite && !oldWidget.favorite) {
      if (kvReduceMotion(context)) {
        _pop.value = 1;
      } else {
        _pop.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? KvStatus.of(context).warning;
    if (!widget.favorite) {
      return Icon(Icons.star_border, color: color, size: widget.size);
    }
    return AnimatedBuilder(
      key: const Key('kv-favorite-star'),
      animation: _pop,
      builder: (context, child) {
        final t = kvReduceMotion(context) ? 1.0 : _pop.value;
        final scale = t == 0 || t == 1
            ? 1.0
            : (t < 0.55
                  ? 0.7 + (1.22 - 0.7) * Curves.easeOutBack.transform(t / 0.55)
                  : 1.22 + (1.0 - 1.22) * ((t - 0.55) / 0.45));
        return SizedBox(
          width: widget.size + 16,
          height: widget.size + 16,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (t > 0 && t < 1)
                Opacity(
                  opacity: (1 - t) * 0.55,
                  child: Transform.scale(
                    scale: 0.6 + 1.1 * t,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 2),
                      ),
                    ),
                  ),
                ),
              Transform.scale(scale: scale, child: child),
            ],
          ),
        );
      },
      child: Icon(Icons.star, color: color, size: widget.size),
    );
  }
}

/// Fade and 6px slide when a secret morphs between masked and plain text.
class KvSecretText extends StatelessWidget {
  const KvSecretText({
    super.key,
    required this.text,
    required this.revealed,
    this.style,
  });

  final String text;
  final bool revealed;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? KvMotion.reducedFade : KvMotion.reveal,
      switchInCurve: KvMotion.easeOutStrong,
      switchOutCurve: KvMotion.easeOutSnappy,
      transitionBuilder: (child, animation) {
        return kvFadeSlidePx(
          animation: animation,
          begin: const Offset(0, 6),
          reduceMotion: reduce,
          child: child,
        );
      },
      child: Text(text, key: ValueKey('$revealed-$text'), style: style),
    );
  }
}

class KvRevealIcon extends StatelessWidget {
  const KvRevealIcon({super.key, required this.revealed});

  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    return AnimatedRotation(
      turns: revealed ? 0.5 : 0,
      duration: reduce ? Duration.zero : KvMotion.reveal,
      curve: KvMotion.easeOutStrong,
      child: Icon(revealed ? Icons.visibility_off : Icons.visibility),
    );
  }
}

/// Continuous sync spin that morphs into a checkmark when idle success.
class KvSyncStatusIcon extends StatefulWidget {
  const KvSyncStatusIcon({
    super.key,
    required this.syncing,
    required this.success,
    this.icon = Icons.sync,
  });

  final bool syncing;
  final bool success;
  final IconData icon;

  @override
  State<KvSyncStatusIcon> createState() => _KvSyncStatusIconState();
}

class _KvSyncStatusIconState extends State<KvSyncStatusIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: KvMotion.syncSpin,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant KvSyncStatusIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.syncing && kvLoopingMotion(context)) {
      if (!_spin.isAnimating) {
        _spin.repeat();
      }
    } else {
      _spin
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? KvMotion.reducedFade : KvMotion.shortLong,
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) {
        return ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: widget.syncing
          ? RotationTransition(
              key: const Key('kv-sync-spin'),
              turns: _spin,
              child: Icon(widget.icon),
            )
          : Icon(
              widget.success ? Icons.check_circle_outline : widget.icon,
              key: ValueKey(widget.success),
            ),
    );
  }
}

/// Gentle vertical float for empty-state icons.
class KvEmptyFloat extends StatefulWidget {
  const KvEmptyFloat({super.key, required this.child});

  final Widget child;

  @override
  State<KvEmptyFloat> createState() => _KvEmptyFloatState();
}

class _KvEmptyFloatState extends State<KvEmptyFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: KvMotion.emptyFloat,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kvLoopingMotion(context)) {
      if (!_loop.isAnimating) {
        _loop.repeat(reverse: true);
      }
    } else {
      _loop
        ..stop()
        ..value = 0.5;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_loop.value);
        final dy = kvLoopingMotion(context)
            ? (t - 0.5) * 2 * KvMotion.emptyFloatPx
            : 0.0;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: widget.child,
    );
  }
}

/// Audit health ring that sweeps from 0 and rolls the integer score.
class KvAuditScoreRing extends StatelessWidget {
  const KvAuditScoreRing({
    super.key,
    required this.score,
    required this.caption,
  });

  final int score;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    final status = KvStatus.of(context);
    final target = score.clamp(0, 100);
    return TweenAnimationBuilder<double>(
      key: const Key('kv-audit-ring'),
      tween: Tween<double>(
        begin: reduce ? target.toDouble() : 0,
        end: target.toDouble(),
      ),
      duration: reduce ? Duration.zero : KvMotion.auditRing,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: CircularProgressIndicator(
                  value: value / 100,
                  strokeWidth: 8,
                  color: status.success,
                  backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${value.round()}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      caption,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Character scramble used when regenerating a password.
class KvScrambleText extends StatelessWidget {
  const KvScrambleText({super.key, required this.value, required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final reduce = kvReduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? KvMotion.reducedFade : KvMotion.scramble,
      switchInCurve: KvMotion.easeOutStrong,
      switchOutCurve: KvMotion.easeOutSnappy,
      transitionBuilder: (child, animation) {
        return kvFadeSlidePx(
          animation: animation,
          begin: const Offset(10, 0),
          reduceMotion: reduce,
          child: child,
        );
      },
      child: Text(value, key: ValueKey(value), style: style),
    );
  }
}
