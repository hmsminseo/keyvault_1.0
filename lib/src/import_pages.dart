import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_features.dart';
import 'package:material_ui/material_ui.dart';

class ImportPage extends StatelessWidget {
  const ImportPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.importPane) {
      ImportPane.sources => _ImportSources(controller: controller),
      ImportPane.unlock => _ImportUnlock(controller: controller),
      ImportPane.preview => _ImportPreview(controller: controller),
      ImportPane.done => _ImportDone(controller: controller),
    };
  }
}

class _ImportSources extends StatelessWidget {
  const _ImportSources({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(
          l10n.importSourceBody,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        KvBanner(
          text: l10n.importPlaintextWarning,
          tone: StatusTone.warn,
          icon: Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 12),
        KvFilledButton(
          key: const Key('import-pick-file'),
          label: l10n.importPickFile,
          icon: Icons.file_open_outlined,
          onPressed: () => _pick(context, 'auto'),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.importPickFileHelp,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.language,
              title: l10n.importChrome,
              subtitle: l10n.importChromeHelp,
              onTap: () => _pick(context, 'chrome'),
            ),
            KvSettingsRow(
              icon: Icons.phone_android_outlined,
              title: l10n.importSamsung,
              subtitle: l10n.importSamsungHelp,
              onTap: () => _pick(context, 'samsung'),
            ),
            KvSettingsRow(
              icon: Icons.shield_outlined,
              title: l10n.importBitwarden,
              subtitle: l10n.importBitwardenHelp,
              onTap: () => _pick(context, 'bitwarden'),
            ),
            KvSettingsRow(
              icon: Icons.lock_outline,
              title: l10n.importEnpass,
              subtitle: l10n.importEnpassHelp,
              onTap: () => _pick(context, 'enpass'),
            ),
            KvSettingsRow(
              icon: Icons.password,
              title: l10n.importOnePassword,
              subtitle: l10n.importOnePasswordHelp,
              onTap: () => _pick(context, 'onepassword'),
            ),
            KvSettingsRow(
              icon: Icons.vpn_key_outlined,
              title: l10n.importKeePass,
              subtitle: l10n.importKeePassHelp,
              onTap: () => _pick(context, 'keepass'),
            ),
          ],
        ),
        if (controller.errorToken != null) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: controller.importErrorText(AppLocalizations.of(context)),
            tone: StatusTone.err,
            icon: Icons.error_outline,
          ),
        ],
      ],
    );
  }

  Future<void> _pick(BuildContext context, String source) async {
    if (controller.importPreviewSeeded) {
      controller.showImportPreview();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final picked = await controller.runWithAutoLockSuppressed(
      () => FilePicker.pickFile(dialogTitle: l10n.importChooseFile),
    );
    if (picked == null) {
      return;
    }
    Uint8List bytes;
    var path = picked.path ?? '';
    if (path.isNotEmpty && File(path).existsSync()) {
      if (await File(path).length() > 64 * 1024 * 1024) {
        controller.errorToken = 'too_large';
        controller.refreshUi();
        return;
      }
      bytes = await File(path).readAsBytes();
    } else {
      bytes = await picked.readAsBytes();
    }
    if (bytes.length > 64 * 1024 * 1024) {
      controller.errorToken = 'too_large';
      controller.refreshUi();
      return;
    }
    final name = path.isNotEmpty
        ? path.split(Platform.pathSeparator).last
        : (picked.name);
    await controller.previewImportFile(
      source,
      bytes,
      path.isNotEmpty ? path : name,
    );
  }
}

class _ImportUnlock extends StatefulWidget {
  const _ImportUnlock({required this.controller});

  final VaultController controller;

  @override
  State<_ImportUnlock> createState() => _ImportUnlockState();
}

class _ImportUnlockState extends State<_ImportUnlock> {
  final _password = TextEditingController();
  var _obscure = true;

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final sourceName = switch (controller.importSource) {
      'bitwarden' => l10n.importBitwarden,
      'enpass' => l10n.importEnpass,
      'keepass' => l10n.importKeePass,
      'onepassword' => l10n.importOnePassword,
      'samsung' => l10n.importSamsung,
      _ => l10n.importChrome,
    };
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(sourceName, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          controller.importFileName ?? '',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.importUnlockBody,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _password,
          obscureText: _obscure,
          enableIMEPersonalizedLearning: false,
          enableSuggestions: false,
          autocorrect: false,
          keyboardType: TextInputType.visiblePassword,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.importMasterPassword,
            suffixIcon: IconButton(
              tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (controller.importSupportsKeyfile) ...[
          const SizedBox(height: 12),
          KvGroup(
            children: [
              KvSettingsRow(
                icon: Icons.attach_file,
                title: l10n.importAddKeyfile,
                subtitle: controller.importKeyfileName,
                onTap: _pickKeyfile,
                trailing: controller.importKeyfileBytes == null
                    ? null
                    : IconButton(
                        tooltip: l10n.importClearKeyfile,
                        onPressed: () =>
                            controller.setImportKeyfile(null, null),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ],
          ),
        ],
        if (controller.errorToken != null) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: controller.importErrorText(l10n),
            tone: StatusTone.err,
            icon: Icons.error_outline,
          ),
        ],
        const SizedBox(height: 16),
        if (controller.busy)
          const Center(child: CircularProgressIndicator())
        else
          KvFilledButton(
            label: l10n.importDecryptPreview,
            onPressed: _password.text.isEmpty
                ? null
                : () => controller.unlockImportFile(_password.text),
          ),
      ],
    );
  }

  Future<void> _pickKeyfile() async {
    final picked = await widget.controller.runWithAutoLockSuppressed(
      () => FilePicker.pickFile(
        dialogTitle: AppLocalizations.of(context).importAddKeyfile,
      ),
    );
    if (picked == null) {
      return;
    }
    final path = picked.path ?? '';
    if (path.isNotEmpty &&
        File(path).existsSync() &&
        await File(path).length() > 64 * 1024 * 1024) {
      widget.controller.errorToken = 'too_large';
      widget.controller.refreshUi();
      return;
    }
    final bytes = path.isNotEmpty && File(path).existsSync()
        ? await File(path).readAsBytes()
        : await picked.readAsBytes();
    if (bytes.length > 64 * 1024 * 1024) {
      widget.controller.errorToken = 'too_large';
      widget.controller.refreshUi();
      return;
    }
    widget.controller.setImportKeyfile(
      bytes,
      path.isNotEmpty ? path.split(Platform.pathSeparator).last : picked.name,
    );
  }
}

class _ImportPreview extends StatelessWidget {
  const _ImportPreview({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preview = controller.importPreview;
    if (preview == null) {
      return Center(child: Text(l10n.genericError));
    }
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(
          '${l10n.importAutoDetect}: ${_importSourceLabel(l10n, preview.source)}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        KvGroup(
          children: [
            KvSettingsRow(
              title: l10n.importOverrideFormat,
              subtitle: _importSourceLabel(l10n, preview.source),
              onTap: () => _overrideFormat(context),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassPanel(
          radius: 22,
          child: Column(
            children: [
              _CountRow(label: l10n.importLogins, count: preview.logins),
              const _Hairline(),
              _CountRow(label: l10n.importCards, count: preview.cards),
              const _Hairline(),
              _CountRow(
                label: l10n.importIdentities,
                count: preview.identities,
              ),
              const _Hairline(),
              _CountRow(label: l10n.importNotes, count: preview.notes),
              const _Hairline(),
              _CountRow(label: l10n.importToAdd, count: preview.toAdd),
              const _Hairline(),
              _CountRow(
                label: l10n.importDuplicates,
                count: preview.duplicates,
              ),
              const _Hairline(),
              _CountRow(label: l10n.importSkipped, count: preview.skipped),
              if (preview.warnings.isNotEmpty) ...[
                const _Hairline(),
                _CountRow(
                  label: l10n.importWarnings,
                  count: preview.warnings.length,
                ),
              ],
            ],
          ),
        ),
        if (preview.duplicates > 0) ...[
          const SizedBox(height: 16),
          KvGroup(
            children: [
              KvRadioRow(
                label: l10n.importSkipDuplicates,
                selected: controller.importDuplicatePolicy == 'skip',
                onTap: () => controller.setImportDuplicatePolicy('skip'),
              ),
              KvRadioRow(
                label: l10n.importKeepBoth,
                selected: controller.importDuplicatePolicy == 'keep',
                onTap: () => controller.setImportDuplicatePolicy('keep'),
              ),
              KvRadioRow(
                label: l10n.importReplaceDuplicates,
                selected: controller.importDuplicatePolicy == 'replace',
                onTap: () => controller.setImportDuplicatePolicy('replace'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        KvBanner(
          text: l10n.importPlaintextWarning,
          tone: StatusTone.warn,
          icon: Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 16),
        KvFilledButton(
          label: l10n.importConfirm,
          onPressed: controller.busy ? null : controller.commitImport,
        ),
      ],
    );
  }

  Future<void> _overrideFormat(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await kvShowModalBottomSheet<String>(
      context: context,
      backgroundColor: vaultPopupFill(context),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(l10n.importChrome),
                onTap: () => Navigator.pop(context, 'chrome'),
              ),
              ListTile(
                title: Text(l10n.importSamsung),
                onTap: () => Navigator.pop(context, 'samsung'),
              ),
              ListTile(
                title: Text(l10n.importBitwarden),
                onTap: () => Navigator.pop(context, 'bitwarden'),
              ),
              ListTile(
                title: Text(l10n.importOnePassword),
                onTap: () => Navigator.pop(context, 'onepassword'),
              ),
              ListTile(
                title: Text(l10n.importEnpass),
                onTap: () => Navigator.pop(context, 'enpass'),
              ),
              ListTile(
                title: Text(l10n.importKeePass),
                onTap: () => Navigator.pop(context, 'keepass'),
              ),
            ],
          ),
        );
      },
    );
    if (chosen == null) {
      return;
    }
    controller.setImportSourceOverride(chosen);
    final path = controller.importExportPath;
    if (path != null && File(path).existsSync()) {
      if (await File(path).length() > 64 * 1024 * 1024) {
        controller.errorToken = 'too_large';
        controller.refreshUi();
        return;
      }
      await controller.previewImportFile(
        chosen,
        await File(path).readAsBytes(),
        path,
      );
    }
  }
}

String _importSourceLabel(AppLocalizations l10n, String source) {
  return switch (source) {
    'chrome' => l10n.importChrome,
    'samsung' => l10n.importSamsung,
    'bitwarden' => l10n.importBitwarden,
    'onepassword' => l10n.importOnePassword,
    'enpass' => l10n.importEnpass,
    'keepass' => l10n.importKeePass,
    _ => source,
  };
}

class _ImportDone extends StatelessWidget {
  const _ImportDone({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = controller.importResult;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        GlassPanel(
          radius: 22,
          child: Column(
            children: [
              _CountRow(label: l10n.importAdded, count: result?.added ?? 0),
              const _Hairline(),
              _CountRow(label: l10n.importUpdated, count: result?.updated ?? 0),
              const _Hairline(),
              _CountRow(label: l10n.importSkipped, count: result?.skipped ?? 0),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KvBanner(
          text: controller.importFileDeleted
              ? l10n.importFileDeleted
              : l10n.importFileKeep,
          tone: controller.importFileDeleted ? StatusTone.ok : StatusTone.warn,
          icon: controller.importFileDeleted
              ? Icons.check_circle_outline
              : Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 16),
        KvFilledButton(label: l10n.done, onPressed: controller.closeImport),
      ],
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
          Text('$count', style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}
