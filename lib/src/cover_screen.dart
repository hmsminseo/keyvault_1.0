import 'dart:async';

import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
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
              Image.asset(
                'assets/brand/c3_key_shield.png',
                width: 96,
                height: 96,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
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

class TotpCountdownRing extends StatelessWidget {
  const TotpCountdownRing({
    super.key,
    required this.remaining,
    required this.period,
  });

  final int remaining;
  final int period;

  @override
  Widget build(BuildContext context) {
    final total = period <= 0 ? 30 : period;
    return SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(value: remaining / total, strokeWidth: 3),
          Text('$remaining', style: Theme.of(context).textTheme.labelSmall),
        ],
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
