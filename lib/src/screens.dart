import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final mark = kAppName.isEmpty ? '?' : kAppName.characters.first;
    return Scaffold(
      body: SafeArea(
        child: PageFrame(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 48, 24, 24),
            children: [
              Center(
                child: Semantics(
                  label: kAppName,
                  child: ExcludeSemantics(
                    child: Container(
                      width: 88,
                      height: 88,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        mark,
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(color: scheme.onPrimary),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                kAppName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(l10n.welcomeBody, textAlign: TextAlign.center),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: controller.beginCreate,
                child: Text(l10n.welcomeNew),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: controller.beginRestore,
                child: Text(l10n.welcomeExisting),
              ),
            ],
          ),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.restoreTitle),
        leading: IconButton(
          tooltip: l10n.back,
          onPressed: controller.showWelcome,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: PageFrame(
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
          children: [
            ListTile(
              leading: const Icon(Icons.file_open),
              title: Text(l10n.restoreFile),
              subtitle: Text(l10n.restoreFileHelp),
              onTap: _pick,
            ),
            if (ready) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _password,
                obscureText: _obscure,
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
              FilledButton(
                onPressed: controller.busy || _password.text.isEmpty
                    ? null
                    : () => controller.restoreFromBackup(_password.text),
                child: Text(
                  controller.busy ? l10n.working : l10n.restoreButton,
                ),
              ),
            ],
            const SizedBox(height: 8),
            ListTile(
              enabled: false,
              leading: const Icon(Icons.cloud_outlined),
              title: Text(l10n.restoreDrive),
              subtitle: Text(l10n.comingSoon),
            ),
            ListTile(
              enabled: false,
              leading: const Icon(Icons.wifi),
              title: Text(l10n.restoreWifi),
              subtitle: Text(l10n.comingSoon),
            ),
          ],
        ),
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
                  onPressed: controller.showWelcome,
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
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: controller.busy || !longEnough || !matches
                    ? null
                    : () =>
                          controller.createVault(_password.text, _confirm.text),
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
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 48, 24, 24),
            children: [
              Text(kAppName, style: Theme.of(context).textTheme.headlineMedium),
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
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure ? Icons.visibility : Icons.visibility_off,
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
                child: Text(controller.busy ? l10n.working : l10n.unlockButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
