import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/hardware_channel.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/sharing_pages.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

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
              KvTitledHelp(
                key: const Key('setting-help-vault-format'),
                title: l10n.vaultFormatLabel,
                helpTitle: l10n.helpVaultFormatTitle,
                helpBody: l10n.helpVaultFormatBody,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(formatLabel, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              KvTitledHelp(
                key: const Key('setting-help-kdf'),
                title: l10n.kdfPresetLabel,
                helpTitle: l10n.helpKdfTitle,
                helpBody: l10n.helpKdfBody,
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
        HardwareKeysSection(controller: controller),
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
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KvHelpButton(
                    key: const Key('setting-help-recovery'),
                    title: l10n.helpRecoveryKeyTitle,
                    body: l10n.helpRecoveryKeyBody,
                  ),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                  ),
                ],
              ),
              onTap: () => controller.openRecoveryKey(),
            ),
            ListTile(
              key: const Key('setting-emergency-kit'),
              title: Text(l10n.emergencyKitTitle),
              subtitle: Text(l10n.emergencyKitSubtitle),
              trailing: KvHelpButton(
                key: const Key('setting-help-emergency-kit-row'),
                title: l10n.helpEmergencyKitTitle,
                body: l10n.helpEmergencyKitBody,
              ),
              onTap: () => controller.openEmergencyKit(),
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
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.controller.enforceSecureScreen();
  }

  Future<void> _confirmAndGenerate(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final password = TextEditingController();
    String? dialogError;
    var dialogBusy = false;
    await kvShowDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return GlassDialog(
              title: Text(
                widget.controller.vaultSecurity?.hasRecoveryKey == true
                    ? l10n.rotateRecoveryKey
                    : l10n.generateRecoveryKey,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: password,
                    enabled: !dialogBusy,
                    obscureText: true,
                    enableIMEPersonalizedLearning: false,
                    enableSuggestions: false,
                    autocorrect: false,
                    keyboardType: TextInputType.visiblePassword,
                    decoration: InputDecoration(labelText: l10n.masterPassword),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        dialogError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  if (dialogBusy) ...[
                    const SizedBox(height: 12),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: dialogBusy ? null : () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: dialogBusy
                      ? null
                      : () async {
                          if (password.text.isEmpty) {
                            setDialogState(
                              () => dialogError = l10n.passwordRequired,
                            );
                            return;
                          }
                          setDialogState(() {
                            dialogBusy = true;
                            dialogError = null;
                          });
                          final ok = await widget.controller
                              .generateRecoveryKey(password.text);
                          if (!context.mounted) {
                            return;
                          }
                          if (ok) {
                            Navigator.pop(context, password.text);
                            return;
                          }
                          setDialogState(() {
                            dialogBusy = false;
                            dialogError = explainToken(
                              l10n,
                              widget.controller.errorToken,
                              widget.controller.core.minMasterLength,
                            );
                          });
                        },
                  child: Text(
                    dialogBusy ? l10n.working : l10n.generateRecoveryKey,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    password.dispose();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reveal = widget.controller.recoveryReveal;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 24),
      children: [
        Text(l10n.recoveryKeyHelp),
        const SizedBox(height: 12),
        if (reveal == null) ...[
          KvFilledButton(
            label: widget.controller.vaultSecurity?.hasRecoveryKey == true
                ? l10n.rotateRecoveryKey
                : l10n.generateRecoveryKey,
            onPressed: widget.controller.busy || _busy
                ? null
                : () => _confirmAndGenerate(context),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                key: const Key('recovery-key-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_busy || widget.controller.busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
        ] else ...[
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
  return kvShowModalBottomSheet<void>(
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
  String? _error;
  bool _busy = false;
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
            onPressed: widget.controller.busy || _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    final millis = await widget.controller.benchmarkKdf(
                      _preset,
                    );
                    if (mounted) {
                      setState(() {
                        _busy = false;
                        _millis = millis;
                        _error = widget.controller.errorToken == null
                            ? null
                            : explainToken(
                                l10n,
                                widget.controller.errorToken,
                                widget.controller.core.minMasterLength,
                              );
                      });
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
            label: _busy ? l10n.working : l10n.upgradeKdf,
            onPressed: widget.controller.busy || _busy
                ? null
                : () async {
                    if (_password.text.isEmpty) {
                      setState(() => _error = l10n.passwordRequired);
                      return;
                    }
                    setState(() {
                      _busy = true;
                      _error = null;
                    });
                    await widget.controller.upgradeKdf(
                      password: _password.text,
                      preset: _preset,
                    );
                    if (!mounted || !context.mounted) {
                      return;
                    }
                    if (widget.controller.errorToken == null) {
                      Navigator.pop(context);
                      return;
                    }
                    setState(() {
                      _busy = false;
                      _error = explainToken(
                        l10n,
                        widget.controller.errorToken,
                        widget.controller.core.minMasterLength,
                      );
                    });
                  },
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const Key('kdf-upgrade-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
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

class HardwareKeysSection extends StatelessWidget {
  const HardwareKeysSection({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final keys = controller.vaultSecurity?.hardwareKeys ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KvSectionLabel(
          l10n.hardwareKeys,
          trailing: KvHelpButton(
            key: const Key('setting-help-hardware'),
            title: l10n.helpHardwareKeysTitle,
            body: l10n.helpHardwareKeysBody,
          ),
        ),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.hardwareKeysHelp),
              const SizedBox(height: 12),
              for (final key in keys)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(key.nickname),
                  subtitle: Text(
                    '${key.transport == 'usb' ? l10n.hardwareTransportUsb : l10n.hardwareTransportNfc} · ${l10n.hardwareKeyAddedOn(_dateLabel(key.createdAt))}',
                  ),
                  trailing: TextButton(
                    onPressed: controller.busy
                        ? null
                        : () => _removeKey(context, key.id),
                    child: Text(l10n.removeHardwareKey),
                  ),
                ),
              KvFilledButton(
                label: l10n.addHardwareKey,
                onPressed: controller.busy ? null : () => _addKey(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _dateLabel(int millis) {
    final date = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _addKey(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final nickname = TextEditingController();
    final password = TextEditingController();
    final pin = TextEditingController();
    var transport = 'nfc';
    String? error;
    var busy = false;
    await kvShowDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return GlassDialog(
              title: Text(l10n.addHardwareKey),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nickname,
                    enabled: !busy,
                    decoration: InputDecoration(
                      labelText: l10n.hardwareKeyNickname,
                    ),
                  ),
                  TextField(
                    controller: password,
                    enabled: !busy,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.masterPassword),
                  ),
                  TextField(
                    controller: pin,
                    enabled: !busy,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.hardwarePin),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(l10n.hardwareTransportNfc),
                        selected: transport == 'nfc',
                        onSelected: busy
                            ? null
                            : (_) => setDialogState(() => transport = 'nfc'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(l10n.hardwareTransportUsb),
                        selected: transport == 'usb',
                        onSelected: busy
                            ? null
                            : (_) => setDialogState(() => transport = 'usb'),
                      ),
                    ],
                  ),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    Text(l10n.hardwareWaiting),
                    const LinearProgressIndicator(),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      key: const Key('hardware-key-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          cancelHardwareWait();
                          Navigator.pop(context);
                        },
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (nickname.text.trim().isEmpty ||
                              password.text.isEmpty) {
                            setDialogState(() => error = l10n.passwordRequired);
                            return;
                          }
                          setDialogState(() {
                            busy = true;
                            error = null;
                          });
                          await controller.enrollHardwareKey(
                            password: password.text,
                            nickname: nickname.text.trim(),
                            transport: transport,
                            pin: pin.text,
                          );
                          if (!context.mounted) {
                            return;
                          }
                          if (controller.errorToken == null) {
                            Navigator.pop(context);
                            return;
                          }
                          setDialogState(() {
                            busy = false;
                            error = explainToken(
                              l10n,
                              controller.errorToken,
                              controller.core.minMasterLength,
                            );
                          });
                        },
                  child: Text(busy ? l10n.working : l10n.addHardwareKey),
                ),
              ],
            );
          },
        );
      },
    );
    nickname.dispose();
    password.dispose();
    pin.dispose();
  }

  Future<void> _removeKey(BuildContext context, String slotId) async {
    final l10n = AppLocalizations.of(context);
    final password = TextEditingController();
    String? error;
    var busy = false;
    await kvShowDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return GlassDialog(
              title: Text(l10n.removeHardwareKey),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: password,
                    enabled: !busy,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.masterPassword),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          setDialogState(() {
                            busy = true;
                            error = null;
                          });
                          final ok = await controller.removeHardwareKey(
                            password: password.text,
                            slotId: slotId,
                          );
                          if (!context.mounted) {
                            return;
                          }
                          if (ok) {
                            Navigator.pop(context);
                            return;
                          }
                          setDialogState(() {
                            busy = false;
                            error = explainToken(
                              l10n,
                              controller.errorToken,
                              controller.core.minMasterLength,
                            );
                          });
                        },
                  child: Text(l10n.removeHardwareKey),
                ),
              ],
            );
          },
        );
      },
    );
    password.dispose();
  }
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
