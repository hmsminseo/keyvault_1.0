import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class BackupKitPage extends StatefulWidget {
  const BackupKitPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<BackupKitPage> createState() => _BackupKitPageState();
}

class _BackupKitPageState extends State<BackupKitPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.clear();
    _confirm.clear();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    return ListView(
      key: const Key('backup-kit'),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.backupKitTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            KvHelpButton(
              key: const Key('setting-help-backup-kit'),
              title: l10n.helpBackupKitTitle,
              body: l10n.helpBackupKitBody,
            ),
          ],
        ),
        const SizedBox(height: 12),
        KvBanner(
          text: l10n.kvbackupWarning,
          tone: StatusTone.warn,
          icon: Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 12),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.kvbackupExport,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(l10n.kvbackupExportHelp),
              const SizedBox(height: 12),
              TextField(
                key: const Key('kvbackup-password'),
                controller: _password,
                obscureText: _obscure,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.kvbackupPassword,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('kvbackup-confirm'),
                controller: _confirm,
                obscureText: _obscure,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.kvbackupConfirm),
              ),
              const SizedBox(height: 12),
              KvFilledButton(
                key: const Key('kvbackup-export'),
                label: l10n.kvbackupExport,
                onPressed: controller.busy ? null : _export,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.health_and_safety_outlined,
              title: l10n.emergencyKitTitle,
              subtitle: l10n.emergencyKitSubtitle,
              helpTitle: l10n.helpEmergencyKitTitle,
              helpBody: l10n.helpEmergencyKitBody,
              onTap: controller.openEmergencyKit,
            ),
          ],
        ),
        if (controller.errorToken != null) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: controller.errorToken!,
            tone: StatusTone.err,
            icon: Icons.error_outline,
          ),
        ],
      ],
    );
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    if (_password.text != _confirm.text ||
        _password.text.characters.length < widget.controller.core.minMasterLength) {
      widget.controller.errorToken = 'mismatch';
      widget.controller.refreshUi();
      return;
    }
    final tmp = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-export-${DateTime.now().microsecondsSinceEpoch}.kvbackup',
    );
    try {
      await widget.controller.exportKvbackupTo(tmp.path, _password.text);
      if (!tmp.existsSync()) {
        return;
      }
      final bytes = await tmp.readAsBytes();
      if (!mounted) {
        return;
      }
      await widget.controller.runWithAutoLockSuppressed(
        () => FilePicker.saveFile(
          dialogTitle: l10n.kvbackupExport,
          fileName: 'keyvault-backup.kvbackup',
          bytes: bytes,
        ),
      );
    } finally {
      if (tmp.existsSync()) {
        await tmp.delete();
      }
      _password.clear();
      _confirm.clear();
    }
  }
}

Future<void> sharePdfBytes(Uint8List bytes, String fileName) async {
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName',
  );
  await file.writeAsBytes(bytes, flush: true);
  try {
    await const MethodChannel('app.keyvault/share').invokeMethod<void>(
      'shareFile',
      {'path': file.path, 'mime': 'application/pdf'},
    );
  } catch (_) {
    await FilePicker.saveFile(
      dialogTitle: fileName,
      fileName: fileName,
      bytes: bytes,
    );
  }
}
