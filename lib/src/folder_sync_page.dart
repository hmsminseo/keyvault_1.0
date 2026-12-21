import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Direction C folder-sync settings. Drive, iCloud, and Wi-Fi stay Coming soon.
class FolderSyncPage extends StatelessWidget {
  const FolderSyncPage({
    super.key,
    required this.controller,
    this.restore = false,
  });

  final VaultController controller;
  final bool restore;

  @override
  Widget build(BuildContext context) {
    if (restore) {
      return _RestoreFromFolder(controller: controller);
    }
    final l10n = AppLocalizations.of(context);
    final status = controller.folderStatus;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        if (status == FolderSyncStatus.error) ...[
          KvBanner(
            text: '${l10n.syncFailed}. ${l10n.syncFailedBody}',
            tone: StatusTone.err,
            icon: Icons.error_outline,
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: controller.syncConnectedFolder,
              child: Text(l10n.retryNow),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            key: const Key('setting-help-folder-sync'),
            title: l10n.helpFolderSyncTitle,
            body: l10n.helpFolderSyncBody,
          ),
        ),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: SwitchListTile(
            title: Text(l10n.autoSync),
            subtitle: Text(l10n.autoSyncHelp),
            value: controller.autoSync,
            onChanged: status == FolderSyncStatus.off
                ? null
                : (value) {
                    controller.autoSync = value;
                    controller.settings.autoSync = value;
                    controller.settings.save();
                    controller.refreshVisible();
                  },
          ),
        ),
        const SizedBox(height: 16),
        if (status == FolderSyncStatus.off)
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.chooseFolder,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(l10n.folderChooseBody),
                const SizedBox(height: 8),
                Text(
                  l10n.folderSubfolderHelp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                KvFilledButton(
                  label: l10n.folderChooseButton,
                  icon: Icons.folder_open_outlined,
                  onPressed: controller.chooseSyncFolder,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.folderPermissionNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          )
        else
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.folder_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            controller.folderName ?? l10n.folderSampleName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            l10n.folderVaultSample,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            l10n.folderSubfolderHelp,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatusPill(
                      label: switch (status) {
                        FolderSyncStatus.syncing => l10n.syncing,
                        FolderSyncStatus.error => l10n.syncError,
                        FolderSyncStatus.unavailable => l10n.unavailable,
                        _ => l10n.synced,
                      },
                      tone: switch (status) {
                        FolderSyncStatus.syncing => StatusTone.info,
                        FolderSyncStatus.error => StatusTone.err,
                        FolderSyncStatus.unavailable => StatusTone.warn,
                        _ => StatusTone.ok,
                      },
                      icon: switch (status) {
                        FolderSyncStatus.syncing => Icons.sync,
                        FolderSyncStatus.error => Icons.error_outline,
                        _ => Icons.check_circle_outline,
                      },
                    ),
                  ],
                ),
                if (status == FolderSyncStatus.syncing) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(minHeight: 4),
                  const SizedBox(height: 8),
                  Text(l10n.mergingItems(controller.items.length)),
                ],
                const SizedBox(height: 12),
                KvSettingsRow(
                  icon: Icons.schedule,
                  title: l10n.lastSynced,
                  trailing: Text(l10n.lastSyncedSample),
                ),
                KvSettingsRow(
                  icon: Icons.cloud_outlined,
                  title: l10n.backupsKept,
                  trailing: const Text('5'),
                ),
                const SizedBox(height: 8),
                KvFilledButton(
                  label: status == FolderSyncStatus.syncing
                      ? l10n.syncing
                      : l10n.syncNow,
                  icon: Icons.sync,
                  onPressed: status == FolderSyncStatus.syncing
                      ? null
                      : controller.syncConnectedFolder,
                ),
                TextButton(
                  onPressed: controller.stopFolderSync,
                  child: Text(
                    l10n.stopSyncing,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                Text(
                  l10n.stopSyncingHelp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        if (status == FolderSyncStatus.syncing) ...[
          const SizedBox(height: 16),
          KvGroup(
            children: [
              KvSettingsRow(
                icon: Icons.check_circle_outline,
                title: l10n.syncReadFolder,
              ),
              KvSettingsRow(icon: Icons.sync, title: l10n.syncMergeItems),
              KvSettingsRow(
                icon: Icons.schedule,
                title: l10n.syncWriteFile,
                enabled: false,
              ),
            ],
          ),
        ],
        if (status == FolderSyncStatus.conflict) ...[
          const SizedBox(height: 16),
          GlassPanel(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.syncFinished,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                KvSettingsRow(title: l10n.syncAdded, trailing: const Text('2')),
                KvSettingsRow(
                  title: l10n.syncUpdated,
                  trailing: const Text('1'),
                ),
                KvSettingsRow(
                  title: l10n.syncConflicts,
                  trailing: const Text('1'),
                ),
                KvBanner(text: l10n.conflictBanner(1)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {},
                        child: Text(l10n.review),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {},
                        child: Text(l10n.done),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (status == FolderSyncStatus.rollback) ...[
          const SizedBox(height: 16),
          KvBanner(text: l10n.rollbackBody, tone: StatusTone.warn),
          const SizedBox(height: 8),
          KvFilledButton(label: l10n.keepPhoneCopy, onPressed: () {}),
          TextButton(onPressed: () {}, child: Text(l10n.restoreAsNew)),
        ],
        const SizedBox(height: 16),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.cloud_outlined,
              title: l10n.driveSync,
              enabled: false,
              trailing: StatusPill(
                label: l10n.comingSoon,
                tone: StatusTone.neutral,
              ),
            ),
            KvSettingsRow(
              icon: Icons.cloud_outlined,
              title: l10n.icloudSync,
              enabled: false,
              trailing: StatusPill(
                label: l10n.comingSoon,
                tone: StatusTone.neutral,
              ),
            ),
            KvSettingsRow(
              icon: Icons.wifi,
              title: l10n.wifiSync,
              enabled: false,
              trailing: StatusPill(
                label: l10n.comingSoon,
                tone: StatusTone.neutral,
              ),
            ),
            KvSettingsRow(
              icon: Icons.folder_open_outlined,
              title: l10n.restoreFolder,
              subtitle: l10n.restoreFolderHelp,
              onTap: controller.restoreFromPickedFolder,
            ),
          ],
        ),
      ],
    );
  }
}

class _RestoreFromFolder extends StatelessWidget {
  const _RestoreFromFolder({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Text(l10n.restoreFolderHelp),
        const SizedBox(height: 16),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.folder_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.folderVaultSample,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          l10n.encryptedLabel,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.check_circle,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.restorePassword),
              ),
              const SizedBox(height: 12),
              KvBanner(text: l10n.restoreReplaceWarning, tone: StatusTone.warn),
              const SizedBox(height: 16),
              KvFilledButton(label: l10n.restoreButton, onPressed: () {}),
            ],
          ),
        ),
        KvSectionLabel(l10n.restoreFolderStepsTitle),
        KvGroup(
          children: [
            KvSettingsRow(title: '1  ${l10n.restoreFolderStep1}'),
            KvSettingsRow(title: '2  ${l10n.restoreFolderStep2}'),
            KvSettingsRow(title: '3  ${l10n.restoreFolderStep3}'),
          ],
        ),
      ],
    );
  }
}
