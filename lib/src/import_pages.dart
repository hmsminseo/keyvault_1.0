import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class ImportPage extends StatelessWidget {
  const ImportPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.importPane) {
      ImportPane.sources => _ImportSources(controller: controller),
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
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.language,
              title: l10n.importChrome,
              subtitle: l10n.importChromeHelp,
              onTap: () => _pick(context, 'chrome'),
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
    final picked = await FilePicker.pickFile(
      dialogTitle: l10n.importChooseFile,
    );
    if (picked == null) {
      return;
    }
    Uint8List bytes;
    var path = picked.path ?? '';
    if (path.isNotEmpty && File(path).existsSync()) {
      bytes = await File(path).readAsBytes();
    } else {
      bytes = await picked.readAsBytes();
      if (path.isEmpty) {
        final temp = File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}keyvault-import-export',
        );
        await temp.writeAsBytes(bytes);
        path = temp.path;
      }
    }
    await controller.previewImportFile(source, bytes, path);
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
        GlassPanel(
          radius: 22,
          child: Column(
            children: [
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
                label: l10n.importUpdateDuplicates,
                selected: controller.importUpdateDuplicates,
                onTap: () => controller.setImportUpdateDuplicates(true),
              ),
              KvRadioRow(
                label: l10n.importSkipDuplicates,
                selected: !controller.importUpdateDuplicates,
                onTap: () => controller.setImportUpdateDuplicates(false),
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
