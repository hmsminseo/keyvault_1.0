import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/cloud_oauth.dart';
import 'package:keyvault/src/folder_sync.dart' show readableFolderPath;
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/secure_screen.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

/// Settings → Cloud Sync. Direction C layout, current theme only.
class CloudSyncPage extends StatelessWidget {
  const CloudSyncPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = controller.cloudDisplayStatus;
    if (controller.cloudSetupPreview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controller.cloudSetupPreview) {
          controller.cloudSetupPreview = false;
          _openSetup(context, controller.cloudSetupProvider);
        }
      });
    }
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            key: const Key('setting-help-cloud-sync'),
            title: l10n.cloudSyncHelpTitle,
            body: l10n.cloudSyncHelpBody,
          ),
        ),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  KvSyncStatusIcon(
                    syncing: status == 'syncing' || controller.cloudBusy,
                    success: status == 'synced' || status == 'connected',
                    icon: Icons.cloud_outlined,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _providerLabel(l10n, controller.cloudProvider),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    label: _statusLabel(l10n, status),
                    tone: _statusTone(status),
                    icon: switch (status) {
                      'conflict' => Icons.warning_amber_rounded,
                      'failed' => Icons.error_outline,
                      'syncing' => Icons.sync,
                      'not_configured' => Icons.cloud_off_outlined,
                      _ => Icons.cloud_done_outlined,
                    },
                  ),
                ],
              ),
              if (controller.cloudAccountLabel != null &&
                  controller.cloudAccountLabel!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(controller.cloudAccountLabel!),
              ],
              if (controller.cloudProvider == 'folder' &&
                  _localFolderPath(controller) != null) ...[
                const SizedBox(height: 8),
                Text(
                  _localFolderPath(controller)!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (controller.cloudFileName != null &&
                  controller.cloudFileName!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(controller.cloudFileName!),
              ],
              if (status == 'failed') ...[
                const SizedBox(height: 8),
                KvBanner(
                  text:
                      controller.cloudLastError == null ||
                          controller.cloudLastError!.isEmpty
                      ? l10n.cloudStatusFailed
                      : (controller.cloudLastError == 'permission' ||
                            controller.cloudLastError == 'not_found' ||
                            (controller.cloudLastError ?? '').contains(
                              'permission',
                            ))
                      ? '${l10n.cloudStatusFailed}. ${l10n.cloudFolderPermission}'
                      : '${l10n.cloudStatusFailed}. ${controller.cloudLastError}',
                  tone: StatusTone.err,
                  icon: Icons.error_outline,
                ),
              ],
              const SizedBox(height: 12),
              KvSettingsRow(
                icon: Icons.schedule,
                title: l10n.lastSynced,
                trailing: Flexible(
                  child: Text(
                    controller.cloudLastSyncedLabel ?? l10n.cloudNeverSynced,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.cloudAutoSyncUnlockSave),
                value: controller.autoSync,
                onChanged: controller.cloudProvider.isEmpty
                    ? null
                    : (value) => controller.setCloudAutoSync(value),
              ),
              KvFilledButton(
                label: controller.cloudBusy ? l10n.syncing : l10n.syncNow,
                icon: Icons.sync,
                onPressed:
                    controller.cloudProvider.isEmpty || controller.cloudBusy
                    ? null
                    : controller.syncCloudNow,
              ),
              if (controller.cloudProvider.isNotEmpty)
                TextButton(
                  onPressed: controller.disconnectCloud,
                  child: Text(l10n.cloudSignOut),
                ),
            ],
          ),
        ),
        if (controller.cloudConflictCount > 0 ||
            controller.syncConflicts.isNotEmpty) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: l10n.cloudConflictBanner(
              controller.syncConflicts.isNotEmpty
                  ? controller.syncConflicts.length
                  : controller.cloudConflictCount,
            ),
            tone: StatusTone.warn,
          ),
          KvSettingsRow(
            key: const Key('sync-conflicts'),
            icon: Icons.warning_amber_rounded,
            title: l10n.syncConflicts,
            subtitle: l10n.syncConflictsHelpBody,
            helpTitle: l10n.syncConflictsHelpTitle,
            helpBody: l10n.syncConflictsHelpBody,
            onTap: controller.openConflicts,
          ),
        ],
        KvSectionLabel(l10n.cloudChooseProvider),
        KvGroup(
          children: [
            KvSettingsRow(
              icon: Icons.folder_shared_outlined,
              title: l10n.cloudFileSyncTitle,
              subtitle: l10n.cloudFileSyncSubtitle,
              helpTitle: l10n.cloudFileSyncHelpTitle,
              helpBody: l10n.cloudFileSyncHelpBody,
              trailing: StatusPill(
                label: controller.cloudProvider == 'cloudfile'
                    ? _statusLabel(l10n, status)
                    : l10n.cloudStatusNotConfigured,
                tone: controller.cloudProvider == 'cloudfile'
                    ? _statusTone(status)
                    : StatusTone.neutral,
              ),
              onTap: () => _openSetup(context, 'cloudfile'),
            ),
            _accountRow(context, l10n, 'gdrive', l10n.cloudSignInGoogle),
            _accountRow(context, l10n, 'dropbox', l10n.cloudSignInDropbox),
            KvSettingsRow(
              icon: Icons.cloud_outlined,
              title: l10n.cloudProviderIcloud,
              subtitle: controller.icloudSupported
                  ? null
                  : l10n.cloudIcloudUnavailable,
              helpTitle: l10n.cloudSyncHelpIcloudTitle,
              helpBody: l10n.cloudSyncHelpIcloudBody,
              trailing: StatusPill(
                label: controller.icloudSupported
                    ? l10n.cloudStatusNotConfigured
                    : l10n.cloudAppleOnly,
                tone: StatusTone.neutral,
              ),
              enabled: controller.icloudSupported,
              onTap: controller.icloudSupported
                  ? () => _openSetup(context, 'icloud')
                  : null,
            ),
            KvSettingsRow(
              icon: Icons.folder_open_outlined,
              title: l10n.cloudProviderFolder,
              subtitle: controller.cloudProvider == 'folder'
                  ? _localFolderPath(controller)
                  : null,
              helpTitle: l10n.cloudSyncHelpFolderTitle,
              helpBody: l10n.cloudSyncHelpFolderBody,
              trailing: StatusPill(
                label: controller.cloudProvider == 'folder'
                    ? _statusLabel(l10n, status)
                    : l10n.cloudStatusNotConfigured,
                tone: controller.cloudProvider == 'folder'
                    ? _statusTone(status)
                    : StatusTone.neutral,
              ),
              onTap: () => _openSetup(context, 'folder'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlassPanel(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: ExpansionTile(
            key: const Key('cloud-advanced-self-hosted'),
            title: Text(l10n.cloudAdvancedSelfHosted),
            children: [
              KvSettingsRow(
                icon: Icons.dns_outlined,
                title: l10n.cloudProviderWebdav,
                helpTitle: l10n.cloudSyncHelpWebdavTitle,
                helpBody: l10n.cloudSyncHelpWebdavBody,
                onTap: () => _openSetup(context, 'webdav'),
              ),
              KvSettingsRow(
                icon: Icons.inventory_2_outlined,
                title: l10n.cloudProviderS3,
                helpTitle: l10n.cloudSyncHelpS3Title,
                helpBody: l10n.cloudSyncHelpS3Body,
                onTap: () => _openSetup(context, 's3'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accountRow(
    BuildContext context,
    AppLocalizations l10n,
    String provider,
    String signInLabel,
  ) {
    final connected = controller.cloudProvider == provider;
    return KvSettingsRow(
      icon: Icons.cloud_outlined,
      title: _providerLabel(l10n, provider),
      subtitle: connected && (controller.cloudAccountLabel ?? '').isNotEmpty
          ? controller.cloudAccountLabel
          : signInLabel,
      helpTitle: l10n.cloudSyncHelpOauthTitle,
      helpBody: l10n.cloudSyncHelpOauthBody,
      trailing: StatusPill(
        label: connected
            ? _statusLabel(l10n, controller.cloudDisplayStatus)
            : l10n.cloudStatusNotConfigured,
        tone: connected
            ? _statusTone(controller.cloudDisplayStatus)
            : StatusTone.neutral,
      ),
      onTap: () => _openSetup(context, provider),
    );
  }

  Future<void> _openSetup(BuildContext context, String provider) async {
    controller.enforceSecureScreen();
    await kvShowModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return CloudSetupSheet(controller: controller, provider: provider);
      },
    );
    controller.restoreSecureScreen();
  }
}

class CloudSetupSheet extends StatefulWidget {
  const CloudSetupSheet({
    super.key,
    required this.controller,
    required this.provider,
  });

  final VaultController controller;
  final String provider;

  @override
  State<CloudSetupSheet> createState() => _CloudSetupSheetState();
}

class _CloudSetupSheetState extends State<CloudSetupSheet> {
  final endpoint = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  final remotePath = TextEditingController(text: 'Keyvault');
  final bearer = TextEditingController();
  final region = TextEditingController(text: 'auto');
  final bucket = TextEditingController();
  final prefix = TextEditingController(text: 'Keyvault/');
  final accessKey = TextEditingController();
  final secretKey = TextEditingController();
  final folderPath = TextEditingController();
  bool allowHttp = false;
  String? message;

  @override
  void initState() {
    super.initState();
    SecureWindow.setSecure(true);
  }

  @override
  void dispose() {
    endpoint.dispose();
    username.dispose();
    password.dispose();
    remotePath.dispose();
    bearer.dispose();
    region.dispose();
    bucket.dispose();
    prefix.dispose();
    accessKey.dispose();
    secretKey.dispose();
    folderPath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: GlassPanel(
        key: const Key('cloud-setup-sheet'),
        radius: 28,
        blur: true,
        overlay: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: SingleChildScrollView(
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
                _providerLabel(l10n, widget.provider),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ..._fields(l10n),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(message!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(AppLocalizations l10n) {
    switch (widget.provider) {
      case 'cloudfile':
        return [
          Text(l10n.cloudFileSyncHelpBody),
          const SizedBox(height: 12),
          KvFilledButton(
            label: l10n.cloudFileCreate,
            icon: Icons.note_add_outlined,
            onPressed: () async {
              await widget.controller.createCloudFileSync();
              if (mounted) {
                Navigator.pop(context);
              }
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () async {
              await widget.controller.openCloudFileSync();
              if (mounted) {
                Navigator.pop(context);
              }
            },
            child: Text(l10n.cloudFileOpen),
          ),
        ];
      case 'gdrive':
      case 'dropbox':
        if (!cloudSignInEnabled(widget.provider) &&
            !widget.controller.folderSyncPreview) {
          return [
            Text(l10n.cloudSignInUnavailable),
            const SizedBox(height: 12),
            Text(l10n.cloudSignInUseFileSync),
          ];
        }
        return [
          KvFilledButton(
            label: widget.provider == 'gdrive'
                ? l10n.cloudSignInGoogle
                : l10n.cloudSignInDropbox,
            icon: Icons.login,
            onPressed: () async {
              await widget.controller.startOneTapCloudSignIn(widget.provider);
              if (mounted) {
                Navigator.pop(context);
              }
            },
          ),
          if (widget.controller.cloudProvider == widget.provider) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: () async {
                await widget.controller.disconnectCloud();
                if (mounted) {
                  Navigator.pop(context);
                }
              },
              child: Text(l10n.cloudSignOut),
            ),
          ],
        ];
      case 'webdav':
        return [
          TextField(
            controller: endpoint,
            decoration: InputDecoration(labelText: l10n.cloudServerUrl),
            onChanged: (_) => setState(() {}),
          ),
          if (endpoint.text.startsWith('http://')) ...[
            const SizedBox(height: 8),
            KvBanner(text: l10n.cloudHttpWarning, tone: StatusTone.warn),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.cloudAllowHttp),
              value: allowHttp,
              onChanged: (value) => setState(() => allowHttp = value),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: username,
            decoration: InputDecoration(labelText: l10n.cloudUsername),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: password,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.cloudPassword),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bearer,
            obscureText: true,
            decoration: InputDecoration(labelText: l10n.cloudBearerToken),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remotePath,
            decoration: InputDecoration(labelText: l10n.cloudRemoteFolder),
          ),
          const SizedBox(height: 12),
          KvFilledButton(label: l10n.cloudSetup, onPressed: _saveAdvanced),
          TextButton(onPressed: _test, child: Text(l10n.cloudTestConnection)),
        ];
      case 's3':
        return [
          TextField(
            controller: endpoint,
            decoration: InputDecoration(labelText: l10n.cloudEndpoint),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: region,
            decoration: InputDecoration(labelText: l10n.cloudRegion),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bucket,
            decoration: InputDecoration(labelText: l10n.cloudBucket),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: prefix,
            decoration: InputDecoration(labelText: l10n.cloudPrefix),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: accessKey,
            decoration: InputDecoration(labelText: l10n.cloudAccessKey),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: secretKey,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(labelText: l10n.cloudSecretKey),
          ),
          const SizedBox(height: 12),
          KvFilledButton(label: l10n.cloudSetup, onPressed: _saveAdvanced),
          TextButton(onPressed: _test, child: Text(l10n.cloudTestConnection)),
        ];
      case 'folder':
        return [
          Text(l10n.cloudSyncHelpFolderBody),
          if (_localFolderPath(widget.controller) != null) ...[
            const SizedBox(height: 12),
            Text(
              _localFolderPath(widget.controller)!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          KvFilledButton(
            key: const Key('cloud-choose-folder'),
            label: l10n.folderChooseButton,
            icon: Icons.folder_open_outlined,
            onPressed: () async {
              await widget.controller.connectLocalFolder();
              if (mounted) {
                Navigator.pop(context);
              }
            },
          ),
        ];
      default:
        return [
          TextField(
            controller: folderPath,
            decoration: InputDecoration(labelText: l10n.cloudProviderIcloud),
          ),
        ];
    }
  }

  Future<void> _saveAdvanced() async {
    await widget.controller.saveCloudConfig({
      'provider': widget.provider,
      'endpoint': endpoint.text,
      'username': username.text,
      'password': password.text,
      'bearer': bearer.text,
      'remote_path': remotePath.text,
      'region': region.text,
      'bucket': bucket.text,
      'prefix': prefix.text,
      'access_key': accessKey.text,
      'secret_key': secretKey.text,
      'folder_path': folderPath.text,
      'allow_http': allowHttp,
      'auto_sync': widget.controller.autoSync,
    });
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _test() async {
    await widget.controller.saveCloudConfig({
      'provider': widget.provider,
      'endpoint': endpoint.text,
      'username': username.text,
      'password': password.text,
      'bearer': bearer.text,
      'remote_path': remotePath.text,
      'region': region.text,
      'bucket': bucket.text,
      'prefix': prefix.text,
      'access_key': accessKey.text,
      'secret_key': secretKey.text,
      'allow_http': allowHttp,
      'auto_sync': widget.controller.autoSync,
    });
    final ok = await widget.controller.testCloudConnection();
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      message = ok ? l10n.cloudConnectionOk : l10n.cloudConnectionFailed;
    });
  }
}

String? _localFolderPath(VaultController controller) {
  final uri = controller.settings.folderUri ?? '';
  final name = controller.folderName ?? controller.cloudAccountLabel ?? '';
  if (uri.isEmpty && name.isEmpty) {
    return null;
  }
  final path = readableFolderPath(uri.isEmpty ? name : uri, name);
  return path.isEmpty ? null : path;
}

String _providerLabel(AppLocalizations l10n, String? id) {
  return switch (id) {
    'cloudfile' => l10n.cloudFileSyncTitle,
    'gdrive' => l10n.cloudProviderGdrive,
    'onedrive' => l10n.cloudProviderOnedrive,
    'dropbox' => l10n.cloudProviderDropbox,
    'icloud' => l10n.cloudProviderIcloud,
    'webdav' => l10n.cloudProviderWebdav,
    's3' => l10n.cloudProviderS3,
    'folder' => l10n.cloudProviderFolder,
    _ => l10n.cloudStatusNotConfigured,
  };
}

String _statusLabel(AppLocalizations l10n, String status) {
  return switch (status) {
    'connected' => l10n.cloudStatusConnected,
    'synced' => l10n.cloudStatusSynced,
    'offline' || 'failed' => l10n.cloudStatusFailed,
    'syncing' => l10n.syncing,
    'conflict' => l10n.cloudStatusConflict,
    _ => l10n.cloudStatusNotConfigured,
  };
}

StatusTone _statusTone(String status) {
  return switch (status) {
    'synced' || 'connected' => StatusTone.ok,
    'conflict' => StatusTone.warn,
    'offline' || 'failed' => StatusTone.err,
    'syncing' => StatusTone.info,
    _ => StatusTone.neutral,
  };
}
