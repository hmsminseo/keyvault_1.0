import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/breach_prompt.dart';
import 'package:keyvault/src/device_status.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/security_pages.dart';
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
        const SizedBox(height: 24),
        Text(
          kAppName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.welcomeBody,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.phone_android_outlined,
              title: l10n.welcomeLocal,
            ),
            KvSettingsRow(
              icon: Icons.shield_outlined,
              title: l10n.welcomeEncrypt,
            ),
            KvSettingsRow(
              icon: Icons.visibility_off_outlined,
              title: l10n.welcomePrivate,
            ),
          ],
        ),
      ],
    );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KvFilledButton(
          label: l10n.welcomeNew,
          onPressed: controller.beginCreate,
        ),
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
  final _backupPassword = TextEditingController();
  bool _obscure = true;
  bool _fromFolder = false;

  @override
  void dispose() {
    _password.dispose();
    _backupPassword.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    final picked = await widget.controller.runWithAutoLockSuppressed(
      () => FilePicker.pickFile(dialogTitle: l10n.restoreFile),
    );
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
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 24),
                children: [
                  Text(
                    l10n.restoreTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  KvGroup(
                    children: [
                      KvRadioRow(
                        label: l10n.restoreFile,
                        selected: !_fromFolder,
                        onTap: () => setState(() => _fromFolder = false),
                      ),
                      KvRadioRow(
                        label: l10n.restoreFolder,
                        selected: _fromFolder,
                        onTap: () => setState(() => _fromFolder = true),
                      ),
                      KvSettingsRow(
                        icon: Icons.cloud_outlined,
                        title: l10n.restoreDrive,
                        subtitle: l10n.comingSoon,
                        enabled: false,
                        trailing: StatusPill(
                          label: l10n.comingSoon,
                          tone: StatusTone.neutral,
                        ),
                      ),
                      KvSettingsRow(
                        icon: Icons.wifi,
                        title: l10n.restoreWifi,
                        subtitle: l10n.comingSoon,
                        enabled: false,
                        trailing: StatusPill(
                          label: l10n.comingSoon,
                          tone: StatusTone.neutral,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  KvFilledButton(
                    label: _fromFolder ? l10n.restoreFolder : l10n.restoreFile,
                    onPressed: _pick,
                    icon: Icons.file_open_outlined,
                  ),
                  if (ready) ...[
                    const SizedBox(height: 16),
                    GlassPanel(
                      radius: 22,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            controller.pendingRestorePath!
                                .split(Platform.pathSeparator)
                                .last,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            l10n.encryptedLabel,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          if (controller.pendingRestoreKvbackup) ...[
                            Text(l10n.kvbackupRestoreHelp),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _backupPassword,
                              obscureText: _obscure,
                              enableIMEPersonalizedLearning: false,
                              enableSuggestions: false,
                              autocorrect: false,
                              decoration: InputDecoration(
                                labelText: l10n.kvbackupPassword,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 8),
                          ],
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
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (controller.errorToken != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: 8),
                              child: Text(
                                explainToken(l10n, controller.errorToken, min),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          KvBanner(
                            text: l10n.restoreReplaceWarning,
                            tone: StatusTone.warn,
                            icon: Icons.warning_amber_rounded,
                          ),
                          const SizedBox(height: 16),
                          KvFilledButton(
                            label: controller.busy
                                ? l10n.working
                                : l10n.restoreButton,
                            onPressed:
                                controller.busy ||
                                    _password.text.isEmpty ||
                                    (controller.pendingRestoreKvbackup &&
                                        _backupPassword.text.isEmpty)
                                ? null
                                : () => controller.restoreFromBackupSecrets(
                                    controller.pendingRestoreKvbackup
                                        ? _backupPassword.text
                                        : _password.text,
                                    _password.text,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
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
            color: dark ? const Color(0xFF000000) : const Color(0xFFF4F6FA),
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
    duration: KvMotion.medium,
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
    final size = compact ? 72.0 : 88.0;
    return Semantics(
      label: kAppName,
      child: ExcludeSemantics(
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            Theme.of(context).brightness == Brightness.light
                ? Theme.of(context).colorScheme.onSurface
                : Colors.white,
            BlendMode.srcIn,
          ),
          child: Image.asset(
            'assets/brand/c3_key_shield.png',
            width: size,
            height: size,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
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
      height: 52,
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
      return KvPressScale(
        child: GlassPanel(blur: true, radius: 28, child: child),
      );
    }
    return KvPressScale(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: dark ? const Color(0xFF1A1A1A) : Colors.white,
          border: Border.all(
            color: dark ? const Color(0x33FFFFFF) : const Color(0xFFE3E6EC),
          ),
        ),
        child: child,
      ),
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
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: PageFrame(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: l10n.back,
                    onPressed: () {
                      controller.handleBack();
                    },
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const Spacer(),
                  Text(
                    l10n.stepOf(1, 2),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              Text(kAppName, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                l10n.createVaultTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.createVaultBody,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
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
                decoration: InputDecoration(
                  labelText: l10n.confirmPassword,
                  suffixIcon: matches && _confirm.text.isNotEmpty
                      ? Icon(
                          Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (matches && _confirm.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Text(
                    l10n.passwordsMatch,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              if (!matches && _confirm.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.passwordsDoNotMatch,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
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
              KvFilledButton(
                label: controller.busy ? l10n.working : l10n.createVaultButton,
                onPressed:
                    controller.busy ||
                        !longEnough ||
                        !matches ||
                        repeatedPassword(_password.text) ||
                        score < 3
                    ? null
                    : () => _create(context),
              ),
              const SizedBox(height: 16),
              KvBanner(text: l10n.noRecovery, tone: StatusTone.warn),
            ],
          ),
        ),
      ),
    );
  }
}

class BiometricOptInScreen extends StatelessWidget {
  const BiometricOptInScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: PageFrame(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.back,
                      onPressed: () {
                        controller.handleBack();
                      },
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const Spacer(),
                    Text(
                      l10n.stepOf(2, 2),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                  ),
                  child: const Icon(Icons.fingerprint, size: 48),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.biometricStepTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.biometricStepBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                KvGroup(
                  children: [
                    KvSettingsRow(
                      icon: Icons.shield_outlined,
                      title: l10n.biometricStayInAndroid,
                    ),
                    KvSettingsRow(
                      icon: Icons.lock_outline,
                      title: l10n.biometricAfterRestart,
                    ),
                    KvSettingsRow(
                      icon: Icons.settings_outlined,
                      title: l10n.biometricChangeLater,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const KeystoreLine(),
                const Spacer(),
                KvFilledButton(
                  label: l10n.turnOnFingerprint,
                  icon: Icons.fingerprint,
                  onPressed: () {
                    controller.finishBiometricStep(
                      enable: true,
                      title: kAppName,
                      reason: l10n.biometricReason(kAppName),
                      cancel: l10n.cancel,
                    );
                  },
                ),
                TextButton(
                  onPressed: () {
                    controller.finishBiometricStep(enable: false);
                  },
                  child: Text(l10n.notNow),
                ),
              ],
            ),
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
  int _shakeGen = 0;
  String? _lastError;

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
    final token = widget.controller.errorToken;
    if (token == 'wrong_password' && _lastError != token) {
      _shakeGen++;
    }
    _lastError = token;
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
    final lockedOut = controller.errorToken?.startsWith('locked_out:') ?? false;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: PageFrame(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 48, 24, 24),
                  children: [
                    const Center(
                      child: KvBreathingAura(child: _AppMark(compact: true)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      kAppName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: StatusPill(
                        label: l10n.locked,
                        tone: StatusTone.neutral,
                        icon: Icons.lock_outline,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (lockedOut) ...[
                      Text(
                        l10n.tooManyTries,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(l10n.tooManyTriesBody, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                    ],
                    if (controller.recoveryPane)
                      UnlockRecoveryPane(controller: controller)
                    else if (controller.hardwarePane)
                      _HardwareUnlockPane(controller: controller)
                    else ...[
                      KvShake(
                        generation: _shakeGen,
                        child: TextField(
                          controller: _password,
                          focusNode: _focus,
                          obscureText: _obscure,
                          enabled: !lockedOut,
                          enableIMEPersonalizedLearning: false,
                          enableSuggestions: false,
                          autocorrect: false,
                          keyboardType: TextInputType.visiblePassword,
                          autofocus: !promptFirst,
                          decoration: InputDecoration(
                            labelText: l10n.masterPassword,
                            errorText: controller.errorToken == 'wrong_password'
                                ? l10n.wrongPasswordHint
                                : null,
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
                                            reason: l10n.biometricReason(
                                              kAppName,
                                            ),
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
                      ),
                      if (controller.errorToken != null &&
                          controller.errorToken != 'wrong_password')
                        Padding(
                          padding: const EdgeInsetsDirectional.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              explainToken(
                                l10n,
                                controller.errorToken,
                                controller.core.minMasterLength,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (controller.busy)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: LinearProgressIndicator(),
                        ),
                      KvFilledButton(
                        label: controller.busy
                            ? l10n.working
                            : l10n.unlockButton,
                        onPressed: controller.busy || lockedOut
                            ? null
                            : () => controller.unlock(_password.text),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: controller.busy || lockedOut
                            ? null
                            : () => controller.beginRecoveryUnlock(),
                        child: Text(l10n.useRecoveryKey),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.locksAgain(l10n.minute1),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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

class _HardwareUnlockPane extends StatefulWidget {
  const _HardwareUnlockPane({required this.controller});

  final VaultController controller;

  @override
  State<_HardwareUnlockPane> createState() => _HardwareUnlockPaneState();
}

class _HardwareUnlockPaneState extends State<_HardwareUnlockPane> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.hardwareTapPrompt, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        TextField(
          controller: _pin,
          obscureText: true,
          enabled: !_busy,
          decoration: InputDecoration(labelText: l10n.hardwarePin),
        ),
        if (_busy) ...[
          const SizedBox(height: 12),
          Text(l10n.hardwareWaiting, textAlign: TextAlign.center),
          const LinearProgressIndicator(),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            key: const Key('hardware-unlock-error'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        KvFilledButton(
          label: l10n.hardwareTransportNfc,
          onPressed: _busy ? null : () => _unlock('nfc'),
        ),
        const SizedBox(height: 8),
        KvFilledButton(
          label: l10n.hardwareTransportUsb,
          onPressed: _busy ? null : () => _unlock('usb'),
        ),
        TextButton(
          onPressed: _busy ? null : widget.controller.cancelHardwareUnlock,
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () {
                  widget.controller.cancelHardwareUnlock();
                  widget.controller.beginRecoveryUnlock();
                },
          child: Text(l10n.useRecoveryKeyFallback),
        ),
      ],
    );
  }

  Future<void> _unlock(String transport) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    await widget.controller.unlockWithHardware(
      transport: transport,
      pin: _pin.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _error = widget.controller.errorToken == null
          ? null
          : explainToken(
              l10n,
              widget.controller.errorToken,
              widget.controller.core.minMasterLength,
            );
    });
  }
}
