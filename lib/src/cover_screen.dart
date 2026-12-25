import 'dart:async';

import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/list_index.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Privacy-safe Flip cover. Passwords never appear here.
class CoverScreen extends StatelessWidget {
  const CoverScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final unlocked =
        controller.phase == VaultPhase.ready &&
        controller.settings.coverTwoFactorGlance;
    if (unlocked) {
      return CoverGlance(controller: controller);
    }
    return CoverLocked(controller: controller);
  }
}

class CoverLocked extends StatelessWidget {
  const CoverLocked({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  kAppName,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const Spacer(),
              KvBreathingAura(
                child: Image.asset(
                  'assets/brand/c3_key_shield.png',
                  width: 96,
                  height: 96,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.coverLockedTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.coverPasswordsHidden,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const Spacer(),
              KvFilledButton(
                label: l10n.coverTouchFor2fa,
                icon: Icons.fingerprint,
                onPressed: () {
                  controller.unlockWithBiometrics(
                    title: kAppName,
                    reason: l10n.biometricReason(kAppName),
                    cancel: l10n.cancel,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CoverGlance extends StatefulWidget {
  const CoverGlance({super.key, required this.controller});

  final VaultController controller;

  @override
  State<CoverGlance> createState() => _CoverGlanceState();
}

class _CoverGlanceState extends State<CoverGlance> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = widget.controller.coverTotpRows();
    final primary = rows.isEmpty ? null : rows.first;
    final favorites = rows.skip(1).take(2).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.coverQuickCopy,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (primary != null)
                GlassPanel(
                  radius: 18,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              primary.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              l10n.coverOneTimeCode,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              formatTotpCode(primary.code),
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ],
                        ),
                      ),
                      TotpCountdownRing(
                        remaining: primary.secondsRemaining,
                        period: primary.period,
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: () => widget.controller.copy(
                            primary.code,
                            kind: CopyKind.otp,
                          ),
                          icon: const Icon(Icons.copy, size: 18),
                          label: Text(l10n.coverCopy),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Text(l10n.coverNoCodes),
              const SizedBox(height: 8),
              Expanded(
                child: Row(
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: i < favorites.length
                            ? GlassPanel(
                                radius: 18,
                                padding: const EdgeInsets.all(12),
                                child: InkWell(
                                  onTap: () => widget.controller.copy(
                                    favorites[i].code,
                                    kind: CopyKind.otp,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(favorites[i].title),
                                      const SizedBox(height: 8),
                                      Text(
                                        formatTotpCode(favorites[i].code),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(child: Text(l10n.coverPasswordsHidden)),
                  TextButton.icon(
                    onPressed: widget.controller.lock,
                    icon: const Icon(Icons.lock_outline, size: 18),
                    label: Text(l10n.lockNowShort),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CoverTotpRow {
  const CoverTotpRow({
    required this.title,
    required this.code,
    required this.period,
    required this.secondsRemaining,
  });

  final String title;
  final String code;
  final int period;
  final int secondsRemaining;
}

class TotpCountdownRing extends StatefulWidget {
  const TotpCountdownRing({
    super.key,
    required this.remaining,
    required this.period,
  });

  final int remaining;
  final int period;

  @override
  State<TotpCountdownRing> createState() => _TotpCountdownRingState();
}

class _TotpCountdownRingState extends State<TotpCountdownRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(covariant TotpCountdownRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.remaining != oldWidget.remaining &&
        widget.remaining <= 5 &&
        !kvReduceMotion(context)) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.period <= 0 ? 30 : widget.period;
    final remaining = widget.remaining.clamp(0, total);
    final reduce = kvReduceMotion(context);
    final urgent = remaining <= 5;
    final scheme = Theme.of(context).colorScheme;
    final status = KvStatus.of(context);
    final color = urgent ? scheme.error : status.success;
    final end = remaining / total;
    final begin = ((remaining + 1).clamp(0, total)) / total;
    return SizedBox(
      width: 36,
      height: 36,
      child: TweenAnimationBuilder<double>(
        key: ValueKey('totp-ring-$remaining-$total'),
        tween: Tween<double>(begin: reduce ? end : begin, end: end),
        duration: reduce ? Duration.zero : KvMotion.totpSweep,
        curve: Curves.linear,
        builder: (context, value, _) {
          return AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final pulse = reduce || !urgent
                  ? 1.0
                  : 1 + 0.06 * (1 - (_pulse.value - 0.5).abs() * 2);
              return Transform.scale(
                scale: pulse,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: value,
                      strokeWidth: 3,
                      color: color,
                    ),
                    Text(
                      '$remaining',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: urgent ? color : null),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

TotpView? coverTotp(VaultController controller, String secret) {
  if (secret.isEmpty) {
    return null;
  }
  try {
    return controller.totp(secret);
  } catch (_) {
    return null;
  }
}
