import 'package:flutter/foundation.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/secure_screen.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Cloud Sync. Direction C layout, current theme only.
class CloudSyncPage extends StatelessWidget {
  const CloudSyncPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = controller.cloudStatus;
    if (controller.cloudSetupPreview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controller.cloudSetupPreview) {
          controller.cloudSetupPreview = false;
          _openSetup(context, 'webdav');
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
                  const Icon(Icons.cloud_outlined),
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
                    icon: status == 'conflict'
                        ? Icons.warning_amber_rounded
                        : Icons.cloud_done_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              KvSettingsRow(
                icon: Icons.schedule,
                title: l10n.lastSynced,
                trailing: Text(
                  controller.cloudLastSyncedLabel ?? l10n.cloudNeverSynced,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.cloudAutoSyncUnlockSave),
                value: controller.autoSync,
                onChanged: status == 'not_configured'
                    ? null
                    : (value) => controller.setCloudAutoSync(value),
              ),
              KvFilledButton(
                label: controller.cloudBusy ? l10n.syncing : l10n.syncNow,
                icon: Icons.sync,
                onPressed: status == 'not_configured' || controller.cloudBusy
                    ? null
                    : controller.syncCloudNow,
              ),
            ],
          ),
        ),
        if (controller.cloudConflictCount > 0) ...[
          const SizedBox(height: 12),
          KvBanner(
            text: l10n.cloudConflictBanner(controller.cloudConflictCount),
            tone: StatusTone.warn,
          ),
        ],
        KvSectionLabel(l10n.cloudChooseProvider),
        KvGroup(
          children: [
            for (final provider in _providers)
              KvSettingsRow(
                icon: provider.icon,
                title: provider.title(l10n),
                subtitle: provider.id == 'icloud' && !controller.icloudSupported
                    ? l10n.cloudIcloudUnavailable
                    : null,
                helpTitle: provider.helpTitle(l10n),
                helpBody: provider.helpBody(l10n),
                trailing: StatusPill(
                  label: provider.id == 'icloud' && !controller.icloudSupported
                      ? l10n.cloudAppleOnly
                      : controller.cloudProvider == provider.id
                      ? _statusLabel(l10n, status)
                      : l10n.cloudStatusNotConfigured,
                  tone: provider.id == 'icloud' && !controller.icloudSupported
                      ? StatusTone.neutral
                      : controller.cloudProvider == provider.id
                      ? _statusTone(status)
                      : StatusTone.neutral,
                ),
                enabled: provider.id != 'icloud' || controller.icloudSupported,
                onTap: provider.id == 'icloud' && !controller.icloudSupported
                    ? null
                    : () => _openSetup(context, provider.id),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openSetup(BuildContext context, String provider) async {
    controller.enforceSecureScreen();
    await showModalBottomSheet<void>(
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
  final clientId = TextEditingController();
  final redirectUri = TextEditingController(
    text: 'http://127.0.0.1:17825/oauth',
  );
  final authCode = TextEditingController();
  final folderPath = TextEditingController();
  bool allowHttp = false;
  String? signInLink;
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
    clientId.dispose();
    redirectUri.dispose();
    authCode.dispose();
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
              const SizedBox(height: 12),
              KvFilledButton(
                label: l10n.cloudSetup,
                onPressed: _save,
              ),
              TextButton(
                onPressed: _test,
                child: Text(l10n.cloudTestConnection),
              ),
              if (widget.controller.cloudProvider == widget.provider)
                TextButton(
                  onPressed: () async {
                    await widget.controller.disconnectCloud();
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                  child: Text(l10n.cloudDisconnect),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(AppLocalizations l10n) {
    switch (widget.provider) {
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
        ];
      case 'gdrive':
      case 'onedrive':
      case 'dropbox':
        return [
          TextField(
            controller: clientId,
            decoration: InputDecoration(labelText: l10n.cloudClientId),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: redirectUri,
            decoration: InputDecoration(labelText: l10n.cloudRedirectUri),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () async {
              final link = await widget.controller.startCloudOauth(
                widget.provider,
                clientId: clientId.text,
                redirectUri: redirectUri.text,
              );
              setState(() => signInLink = link);
            },
            child: Text(l10n.cloudOpenSignIn),
          ),
          if (signInLink != null)
            SelectableText('${l10n.cloudSignInLink}: $signInLink'),
          const SizedBox(height: 12),
          TextField(
            controller: authCode,
            decoration: InputDecoration(labelText: l10n.cloudAuthCode),
          ),
          TextButton(
            onPressed: () async {
              await widget.controller.finishCloudOauth(authCode.text);
            },
            child: Text(l10n.cloudFinishSignIn),
          ),
        ];
      default:
        return [
          TextField(
            controller: folderPath,
            decoration: InputDecoration(
              labelText: widget.provider == 'icloud'
                  ? l10n.cloudProviderIcloud
                  : l10n.cloudProviderFolder,
            ),
          ),
          if (widget.provider == 'folder' && !kIsWeb)
            TextButton(
              onPressed: widget.controller.chooseSyncFolder,
              child: Text(l10n.folderChooseButton),
            ),
        ];
    }
  }

  Future<void> _save() async {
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
      'client_id': clientId.text,
      'redirect_uri': redirectUri.text,
      'folder_path': folderPath.text.isEmpty
          ? (widget.controller.folderName ?? '')
          : folderPath.text,
      'allow_http': allowHttp,
      'auto_sync': widget.controller.autoSync,
    });
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _test() async {
    await _saveWithoutClose();
    final ok = await widget.controller.testCloudConnection();
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      message = ok ? l10n.cloudConnectionOk : l10n.cloudConnectionFailed;
    });
  }

  Future<void> _saveWithoutClose() {
    return widget.controller.saveCloudConfig({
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
      'client_id': clientId.text,
      'redirect_uri': redirectUri.text,
      'folder_path': folderPath.text,
      'allow_http': allowHttp,
      'auto_sync': widget.controller.autoSync,
    });
  }
}

class _Provider {
  const _Provider(this.id, this.icon);
  final String id;
  final IconData icon;

  String title(AppLocalizations l10n) => _providerLabel(l10n, id);

  String helpTitle(AppLocalizations l10n) => switch (id) {
    'webdav' => l10n.cloudSyncHelpWebdavTitle,
    's3' => l10n.cloudSyncHelpS3Title,
    'icloud' => l10n.cloudSyncHelpIcloudTitle,
    'folder' => l10n.cloudSyncHelpFolderTitle,
    _ => l10n.cloudSyncHelpOauthTitle,
  };

  String helpBody(AppLocalizations l10n) => switch (id) {
    'webdav' => l10n.cloudSyncHelpWebdavBody,
    's3' => l10n.cloudSyncHelpS3Body,
    'icloud' => l10n.cloudSyncHelpIcloudBody,
    'folder' => l10n.cloudSyncHelpFolderBody,
    _ => l10n.cloudSyncHelpOauthBody,
  };
}

const _providers = [
  _Provider('gdrive', Icons.cloud_outlined),
  _Provider('onedrive', Icons.cloud_outlined),
  _Provider('dropbox', Icons.cloud_outlined),
  _Provider('icloud', Icons.cloud_outlined),
  _Provider('webdav', Icons.dns_outlined),
  _Provider('s3', Icons.inventory_2_outlined),
  _Provider('folder', Icons.folder_open_outlined),
];

String _providerLabel(AppLocalizations l10n, String? id) {
  return switch (id) {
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
    'offline' => l10n.cloudStatusOffline,
    'conflict' => l10n.cloudStatusConflict,
    _ => l10n.cloudStatusNotConfigured,
  };
}

StatusTone _statusTone(String status) {
  return switch (status) {
    'synced' || 'connected' => StatusTone.ok,
    'conflict' => StatusTone.warn,
    'offline' => StatusTone.err,
    _ => StatusTone.neutral,
  };
}
