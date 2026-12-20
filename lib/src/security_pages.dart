import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/sharing_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';

class EncryptionRecoverySection extends StatelessWidget {
  const EncryptionRecoverySection({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final security = controller.vaultSecurity;
    final formatLabel = security?.formatV2 == true
        ? l10n.vaultFormatV2
        : l10n.vaultFormatLegacy;
    final preset = security?.kdfPreset ?? 'standard';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KvSectionLabel(l10n.encryptionAndRecovery),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.vaultFormatLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(formatLabel, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              Text(
                l10n.kdfPresetLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.kdfPresetSummary(
                  _presetName(l10n, preset),
                  security?.kdfMKib ?? 65536,
                  security?.kdfT ?? 3,
                  security?.kdfP ?? 4,
                ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              KvFilledButton(
                label: l10n.benchmarkAndUpgradeKdf,
                onPressed: controller.busy
                    ? null
                    : () => showKdfUpgradeSheet(context, controller),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KvGroup(
          children: [
            ListTile(
              title: Text(l10n.emergencyRecoveryKey),
              subtitle: Text(
                security?.hasRecoveryKey == true
                    ? l10n.recoveryKeyReady
                    : l10n.recoveryKeyMissing,
              ),
              trailing: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left
                    : Icons.chevron_right,
              ),
              onTap: () => controller.openRecoveryKey(),
            ),
          ],
        ),
      ],
    );
  }
}

class RecoveryKeyScreen extends StatefulWidget {
  const RecoveryKeyScreen({super.key, required this.controller});

  final VaultController controller;

  @override
  State<RecoveryKeyScreen> createState() => _RecoveryKeyScreenState();
}

class _RecoveryKeyScreenState extends State<RecoveryKeyScreen> {
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    widget.controller.enforceSecureScreen();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reveal = widget.controller.recoveryReveal;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.emergencyRecoveryKey),
        leading: IconButton(
          tooltip: l10n.cancel,
          onPressed: _saved || reveal == null
              ? () => widget.controller.closeRecoveryKey()
              : null,
          icon: const Icon(Icons.close),
        ),
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 24),
        children: [
          Text(l10n.recoveryKeyHelp),
          const SizedBox(height: 12),
          if (reveal == null)
            KvFilledButton(
              label: widget.controller.vaultSecurity?.hasRecoveryKey == true
                  ? l10n.rotateRecoveryKey
                  : l10n.generateRecoveryKey,
              onPressed: widget.controller.busy
                  ? null
                  : () => widget.controller.generateRecoveryKey(),
            )
          else ...[
            GlassPanel(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  QrMark(size: reveal.qrSize, dark: reveal.qrDark),
                  const SizedBox(height: 12),
                  SelectableText(
                    reveal.grouped,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontFamily: 'KeyvaultMono',
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  KvFilledButton(
                    label: l10n.copyRecoveryKey,
                    icon: Icons.copy,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: reveal.grouped),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: _saved,
              onChanged: (value) => setState(() => _saved = value ?? false),
              title: Text(l10n.savedRecoveryKey),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            KvFilledButton(
              label: l10n.done,
              onPressed: _saved
                  ? () => widget.controller.closeRecoveryKey()
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class UnlockRecoveryPane extends StatefulWidget {
  const UnlockRecoveryPane({super.key, required this.controller});

  final VaultController controller;

  @override
  State<UnlockRecoveryPane> createState() => _UnlockRecoveryPaneState();
}

class _UnlockRecoveryPaneState extends State<UnlockRecoveryPane> {
  final _recovery = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller.enforceSecureScreen();
  }

  @override
  void dispose() {
    _recovery.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    if (controller.recoveryUnlocked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.recoverySetNewPasswordHelp, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.newMasterPassword),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirm,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.confirmPassword),
          ),
          const SizedBox(height: 16),
          KvFilledButton(
            label: l10n.setNewMasterPassword,
            onPressed: controller.busy
                ? null
                : () => controller.finishRecoveryUnlock(
                    newPassword: _password.text,
                    confirm: _confirm.text,
                  ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: controller.busy
                ? null
                : () => controller.finishRecoveryUnlock(),
            child: Text(l10n.skipNewPassword),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.recoveryUnlockHelp, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        TextField(
          controller: _recovery,
          enableIMEPersonalizedLearning: false,
          enableSuggestions: false,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: l10n.recoveryKeyField,
            errorText: controller.errorToken == 'wrong_password'
                ? l10n.wrongRecoveryKey
                : null,
          ),
        ),
        const SizedBox(height: 16),
        KvFilledButton(
          label: l10n.unlockWithRecoveryKey,
          onPressed: controller.busy
              ? null
              : () => controller.unlockWithRecovery(_recovery.text),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: controller.busy
              ? null
              : () => controller.cancelRecoveryUnlock(),
          child: Text(l10n.useMasterPassword),
        ),
      ],
    );
  }
}

Future<void> showKdfUpgradeSheet(
  BuildContext context,
  VaultController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _KdfSheet(controller: controller),
  );
}

class _KdfSheet extends StatefulWidget {
  const _KdfSheet({required this.controller});

  final VaultController controller;

  @override
  State<_KdfSheet> createState() => _KdfSheetState();
}

class _KdfSheetState extends State<_KdfSheet> {
  String _preset = 'standard';
  int? _millis;
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.benchmarkAndUpgradeKdf,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(l10n.kdfUpgradeHelp),
          const SizedBox(height: 12),
          for (final preset in const ['standard', 'strong', 'high'])
            KvRadioRow(
              label: _presetName(l10n, preset),
              selected: _preset == preset,
              onTap: () => setState(() => _preset = preset),
            ),
          const SizedBox(height: 8),
          KvFilledButton(
            label: l10n.benchmarkKdf,
            onPressed: widget.controller.busy
                ? null
                : () async {
                    final millis = await widget.controller.benchmarkKdf(
                      _preset,
                    );
                    if (mounted) {
                      setState(() => _millis = millis);
                    }
                  },
          ),
          if (_millis != null) ...[
            const SizedBox(height: 8),
            Text(l10n.kdfBenchmarkResult(_millis!)),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.masterPassword),
          ),
          const SizedBox(height: 12),
          KvFilledButton(
            label: l10n.upgradeKdf,
            onPressed: widget.controller.busy
                ? null
                : () async {
                    await widget.controller.upgradeKdf(
                      password: _password.text,
                      preset: _preset,
                    );
                    if (context.mounted &&
                        widget.controller.errorToken == null) {
                      Navigator.pop(context);
                    }
                  },
          ),
          if (widget.controller.errorToken != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                explainToken(
                  l10n,
                  widget.controller.errorToken,
                  widget.controller.core.minMasterLength,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _presetName(AppLocalizations l10n, String preset) {
  return switch (preset) {
    'strong' => l10n.kdfStrong,
    'high' => l10n.kdfHigh,
    'custom' => l10n.kdfCustom,
    _ => l10n.kdfStandard,
  };
}

/// Demo recovery material for widget previews. Real keys come from Rust.
VaultSecurityInfo previewSecurity({bool recovery = false}) {
  return VaultSecurityInfo(
    formatV2: true,
    kdfMKib: 65536,
    kdfT: 3,
    kdfP: 4,
    kdfPreset: 'standard',
    hasRecoveryKey: recovery,
  );
}
