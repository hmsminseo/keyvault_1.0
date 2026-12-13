import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:material_ui/material_ui.dart';

/// Planned Sync screen. Not wired into the live settings page.
class FolderSyncSettingsPreview extends StatelessWidget {
  const FolderSyncSettingsPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.settingsSync)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          GlassPanel(
            radius: 20,
            fill: light ? const Color(0xF7FFFFFF) : null,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: Text(l10n.autoSync),
              subtitle: Text(l10n.autoSyncHelp),
              value: true,
              onChanged: (_) {},
            ),
          ),
          const SizedBox(height: 16),
          _SyncRow(
            title: l10n.folderSync,
            subtitle: l10n.folderSampleName,
            trailing: l10n.autofillStatusOn,
            enabled: true,
          ),
          _SyncRow(
            title: l10n.driveSync,
            subtitle: l10n.driveSyncHelp,
            trailing: l10n.comingSoon,
            enabled: false,
          ),
          _SyncRow(
            title: l10n.icloudSync,
            subtitle: l10n.icloudSyncHelp,
            trailing: l10n.comingSoon,
            enabled: false,
          ),
          _SyncRow(
            title: l10n.wifiSync,
            subtitle: l10n.wifiSyncHelp,
            trailing: l10n.comingSoon,
            enabled: false,
          ),
        ],
      ),
    );
  }
}

class FolderChoosePreview extends StatelessWidget {
  const FolderChoosePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.bottomCenter,
        child: GlassPanel(
          radius: 28,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 16),
              Text(
                l10n.folderChooseTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.folderChooseBody),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {},
                child: Text(l10n.folderChooseButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FolderOnPreview extends StatelessWidget {
  const FolderOnPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.folderSync)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          GlassPanel(
            radius: 20,
            fill: light ? const Color(0xF7FFFFFF) : null,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.folderSampleName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(l10n.lastSynced),
                Text(l10n.lastSyncedSample),
                const SizedBox(height: 4),
                Text(l10n.followsAutoSync),
                const SizedBox(height: 12),
                Text('${l10n.backupsKept}: 5'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: () {}, child: Text(l10n.syncNow)),
          const SizedBox(height: 8),
          TextButton(onPressed: () {}, child: Text(l10n.stopSyncing)),
        ],
      ),
    );
  }
}

class SyncResultPreview extends StatelessWidget {
  const SyncResultPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.syncResultTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                _Count(label: l10n.syncAdded, count: '2'),
                _Count(label: l10n.syncUpdated, count: '1'),
                _Count(label: l10n.syncConflicts, count: '1'),
                const SizedBox(height: 8),
                FilledButton(onPressed: () {}, child: Text(l10n.done)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SyncConflictPreview extends StatelessWidget {
  const SyncConflictPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Theme.of(context).colorScheme.error,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.syncDifferentVaultTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.syncDifferentVaultBody),
                const SizedBox(height: 16),
                FilledButton(onPressed: () {}, child: Text(l10n.done)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FolderUnavailablePreview extends StatelessWidget {
  const FolderUnavailablePreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassPanel(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.folder_off_outlined, size: 36),
                const SizedBox(height: 8),
                Text(
                  l10n.folderUnavailableTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.folderUnavailableBody),
                const SizedBox(height: 16),
                FilledButton(onPressed: () {}, child: Text(l10n.chooseAgain)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RestoreFolderPreview extends StatelessWidget {
  const RestoreFolderPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.restoreFolder)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          Text(l10n.restoreFolderHelp),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'vault.keyvault',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: l10n.restorePassword),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () {}, child: Text(l10n.restoreButton)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ItemsSyncStatusPreview extends StatelessWidget {
  const ItemsSyncStatusPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.allItems),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_done_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  const SizedBox(width: 6),
                  Text(l10n.syncStatusSynced),
                ],
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: const [
          _ItemStub(title: 'Example Bank', subtitle: 'ada@example.com'),
          SizedBox(height: 12),
          _ItemStub(title: 'Example Mail', subtitle: 'ada@example.com'),
        ],
      ),
    );
  }
}

class _SyncRow extends StatelessWidget {
  const _SyncRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.enabled,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: enabled,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Text(trailing),
      onTap: enabled ? () {} : null,
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(count, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _ItemStub extends StatelessWidget {
  const _ItemStub({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(subtitle),
        ],
      ),
    );
  }
}
