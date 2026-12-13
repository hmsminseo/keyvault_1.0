import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/breach_prompt.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hero = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _AppMark(),
        const SizedBox(height: 28),
        Text(
          kAppName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(l10n.welcomeBody, textAlign: TextAlign.center),
        const SizedBox(height: 28),
        _FeatureLine(
          icon: Icons.phonelink_lock_outlined,
          label: l10n.welcomeLocal,
        ),
        const SizedBox(height: 10),
        _FeatureLine(
          icon: Icons.enhanced_encryption_outlined,
          label: l10n.welcomeEncrypt,
        ),
        const SizedBox(height: 10),
        _FeatureLine(
          icon: Icons.visibility_off_outlined,
          label: l10n.welcomePrivate,
        ),
      ],
    );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AccentPill(label: l10n.welcomeNew, onPressed: controller.beginCreate),
        const SizedBox(height: 12),
        _GlassPill(
          label: l10n.welcomeExisting,
          onPressed: controller.beginRestore,
        ),
        const SizedBox(height: 32),
        const Mh2Mark(height: 40),
      ],
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _LaunchFrame(
        child: _RiseIn(
          child: _SplitBody(hero: hero, actions: actions),
        ),
      ),
    );
  }
}

class RestoreScreen extends StatefulWidget {
  const RestoreScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    final picked = await FilePicker.pickFile(dialogTitle: l10n.restoreFile);
    if (picked == null || !mounted) {
      return;
    }
    var path = picked.path;
    if (path == null || path.isEmpty) {
      final temp = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-restore.keyvault',
      );
      await temp.writeAsBytes(await picked.readAsBytes());
      path = temp.path;
    }
    widget.controller.stageRestoreFile(path);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final ready = controller.pendingRestorePath != null;
    final min = controller.core.minMasterLength;
    final passwordBlock = ready
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _obscure,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.restorePassword,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (controller.errorToken != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(explainToken(l10n, controller.errorToken, min)),
                ),
              const SizedBox(height: 16),
              _AccentPill(
                label: controller.busy ? l10n.working : l10n.restoreButton,
                onPressed: controller.busy || _password.text.isEmpty
                    ? null
                    : () => controller.restoreFromBackup(_password.text),
              ),
            ],
          )
        : const SizedBox.shrink();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _LaunchFrame(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                tooltip: l10n.back,
                onPressed: () {
                  controller.handleBack();
                },
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            Expanded(
              child: _SplitBody(
                hero: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _AppMark(compact: true),
                    const SizedBox(height: 16),
                    Text(
                      l10n.restoreTitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    _RestoreCard(
                      icon: Icons.file_open_outlined,
                      title: l10n.restoreFile,
                      subtitle: l10n.restoreFileHelp,
                      onTap: _pick,
                      footer: passwordBlock,
                    ),
                    const SizedBox(height: 12),
                    _RestoreCard(
                      icon: Icons.cloud_outlined,
                      title: l10n.restoreDrive,
                      subtitle: l10n.comingSoon,
                      enabled: false,
                    ),
                    const SizedBox(height: 12),
                    _RestoreCard(
                      icon: Icons.wifi,
                      title: l10n.restoreWifi,
                      subtitle: l10n.comingSoon,
                      enabled: false,
                    ),
                  ],
                ),
                actions: const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LaunchFrame extends StatelessWidget {
  const _LaunchFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? const [Color(0xFF000000), Color(0xFF000000)]
                  : const [Color(0xFFF4F6FA), Color(0xFFF4F6FA)],
            ),
          ),
        ),
        if (dark)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.35),
                radius: 0.72,
                colors: [Color(0x18FFFFFF), Color(0x00000000)],
              ),
            ),
          ),
        SafeArea(child: PageFrame(child: child)),
      ],
    );
  }
}

class _SplitBody extends StatelessWidget {
  const _SplitBody({required this.hero, required this.actions});

  final Widget hero;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final scroll =
            scale >= 1.4 ||
            constraints.maxHeight < 620 ||
            constraints.maxWidth > constraints.maxHeight + 80;
        final paddedHero = Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 24, 12),
          child: hero,
        );
        final paddedActions = Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 20),
          child: actions,
        );
        if (scroll) {
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              children: [
                const SizedBox(height: 24),
                paddedHero,
                const SizedBox(height: 28),
                paddedActions,
              ],
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            children: [
              Expanded(
                child: Center(child: SingleChildScrollView(child: paddedHero)),
              ),
              paddedActions,
            ],
          ),
        );
      },
    );
  }
}

class _RiseIn extends StatefulWidget {
  const _RiseIn({required this.child});

  final Widget child;

  @override
  State<_RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<_RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.value == 0 && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: motion,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(motion),
        child: widget.child,
      ),
    );
  }
}

class _AppMark extends StatelessWidget {
  const _AppMark({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 72.0 : 104.0;
    return Semantics(
      label: kAppName,
      child: ExcludeSemantics(
        child: Image.asset(
          'assets/brand/c3_key_shield.png',
          width: size,
          height: size,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _AccentPill extends StatelessWidget {
  const _AccentPill({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PressScale(
      child: SizedBox(
        height: 56,
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            disabledBackgroundColor: scheme.primary.withValues(alpha: 0.38),
            shape: const StadiumBorder(),
          ),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final child = SizedBox(
      height: 56,
      width: double.infinity,
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          shape: const StadiumBorder(),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
    if (vaultGlass(context)) {
      return PressScale(
        child: GlassPanel(blur: true, radius: 28, child: child),
      );
    }
    return PressScale(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: dark ? const Color(0xFF1A1A1A) : Colors.white,
          border: Border.all(
            color: dark ? const Color(0x66FFFFFF) : const Color(0xFFE3E6EC),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _RestoreCard extends StatelessWidget {
  const _RestoreCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.enabled = true,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool enabled;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final body = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: enabled ? onTap : null,
              child: Row(
                children: [
                  Icon(
                    icon,
                    color: enabled ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ?footer,
          ],
        ),
      ),
    );
    final card = vaultGlass(context)
        ? GlassPanel(blur: enabled, radius: 22, child: body)
        : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: dark ? const Color(0xFF141414) : Colors.white,
              border: Border.all(
                color: dark ? const Color(0x33FFFFFF) : const Color(0xFFE3E6EC),
              ),
            ),
            child: body,
          );
    return Semantics(
      enabled: enabled,
      button: enabled && onTap != null,
      label: enabled ? null : '$title, $subtitle',
      child: card,
    );
  }
}

class CreateVaultScreen extends StatefulWidget {
  const CreateVaultScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<CreateVaultScreen> createState() => _CreateVaultScreenState();
}

class _CreateVaultScreenState extends State<CreateVaultScreen> {
  late final TextEditingController _password;
  late final TextEditingController _confirm;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final prefill = widget.controller.prefillPassword ?? '';
    _password = TextEditingController(text: prefill);
    _confirm = TextEditingController(text: prefill);
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _create(BuildContext context) async {
    final controller = widget.controller;
    final password = _password.text;
    final score = controller.strength(password);
    final acceptable =
        password.characters.length >= controller.core.minMasterLength &&
        !repeatedPassword(password) &&
        score >= 3;
    if (acceptable) {
      final choice = await offerBreachCheck(context);
      if (!context.mounted || choice == null) {
        return;
      }
      if (choice) {
        try {
          final count = await controller.core.breachCount(password);
          if (count > 0) {
            controller.showError('breached_password');
            return;
          }
        } catch (_) {
          controller.showError('breach_unavailable');
          return;
        }
      }
    }
    await controller.createVault(password, _confirm.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final score = _password.text.isEmpty
        ? 0
        : controller.strength(_password.text);
    final min = controller.core.minMasterLength;
    final longEnough = _password.text.characters.length >= min;
    final matches = _password.text == _confirm.text;
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconButton(
                  tooltip: l10n.back,
                  onPressed: () {
                    controller.handleBack();
                  },
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
              Text(kAppName, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                l10n.createVaultTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.createVaultBody),
              const SizedBox(height: 24),
              TextField(
                controller: _password,
                obscureText: _obscure,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                autofocus: controller.prefillPassword == null,
                decoration: InputDecoration(
                  labelText: l10n.masterPassword,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              StrengthMeter(
                score: score,
                label: strengthLabel(l10n, _password.text, score),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                decoration: InputDecoration(labelText: l10n.confirmPassword),
                onChanged: (_) => setState(() {}),
              ),
              if (!matches && _confirm.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(l10n.passwordsDoNotMatch),
                ),
              if (controller.errorToken != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(explainToken(l10n, controller.errorToken, min)),
                )
              else if (passwordFeedback(l10n, _password.text, score) != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(passwordFeedback(l10n, _password.text, score)!),
                ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                ),
                onPressed:
                    controller.busy ||
                        !longEnough ||
                        !matches ||
                        repeatedPassword(_password.text) ||
                        score < 3
                    ? null
                    : () => _create(context),
                child: Text(
                  controller.busy ? l10n.working : l10n.createVaultButton,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _password = TextEditingController();
  final _focus = FocusNode();
  bool _obscure = true;
  bool _focusedFallback = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoPrompt();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    _password.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onController() {
    if (!mounted) {
      return;
    }
    setState(() {});
    _focusFallback();
    _autoPrompt();
  }

  void _focusFallback() {
    final controller = widget.controller;
    final showPassword =
        !controller.settings.biometricEnabled ||
        controller.biometricNeedsPassword;
    if (!showPassword || _focusedFallback) {
      return;
    }
    if (controller.settings.biometricEnabled &&
        !controller.biometricNeedsPassword) {
      return;
    }
    _focusedFallback = true;
    _focus.requestFocus();
  }

  Future<void> _autoPrompt() async {
    final controller = widget.controller;
    if (!controller.claimAutoBiometricPrompt() || !mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    await controller.unlockWithBiometrics(
      title: kAppName,
      reason: l10n.biometricReason(kAppName),
      cancel: l10n.cancel,
    );
    if (mounted) {
      _focusFallback();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final biometricOn = controller.settings.biometricEnabled;
    final fallback = controller.biometricNeedsPassword;
    final promptFirst = biometricOn && !fallback;
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 48, 24, 24),
                  children: [
                    Text(
                      kAppName,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.unlockTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(l10n.unlockBody),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _password,
                      focusNode: _focus,
                      obscureText: _obscure,
                      enableIMEPersonalizedLearning: false,
                      enableSuggestions: false,
                      autocorrect: false,
                      keyboardType: TextInputType.visiblePassword,
                      autofocus: !promptFirst,
                      decoration: InputDecoration(
                        labelText: l10n.masterPassword,
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (biometricOn && fallback)
                              IconButton(
                                tooltip: l10n.retryBiometric,
                                onPressed: controller.busy
                                    ? null
                                    : () => controller.unlockWithBiometrics(
                                        title: kAppName,
                                        reason: l10n.biometricReason(kAppName),
                                        cancel: l10n.cancel,
                                      ),
                                icon: const Icon(Icons.fingerprint),
                              ),
                            IconButton(
                              tooltip: _obscure
                                  ? l10n.showPassword
                                  : l10n.hidePassword,
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ],
                        ),
                      ),
                      onSubmitted: (_) => controller.unlock(_password.text),
                    ),
                    if (controller.errorToken != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 12),
                        child: Text(
                          explainToken(
                            l10n,
                            controller.errorToken,
                            controller.core.minMasterLength,
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    if (controller.busy)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: LinearProgressIndicator(),
                      ),
                    FilledButton(
                      onPressed: controller.busy
                          ? null
                          : () => controller.unlock(_password.text),
                      child: Text(
                        controller.busy ? l10n.working : l10n.unlockButton,
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: Mh2Mark(height: 40),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
