import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class BrowserExtensionPage extends StatefulWidget {
  const BrowserExtensionPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<BrowserExtensionPage> createState() => _BrowserExtensionPageState();
}

class _BrowserExtensionPageState extends State<BrowserExtensionPage> {
  bool _installed = false;
  bool _ipc = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final installed = browserIntegrationInstalled();
    final ipc = await desktopIpcPresent();
    if (!mounted) {
      return;
    }
    setState(() {
      _installed = installed;
      _ipc = ipc;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final connected = controller.sessionId != null && _ipc;
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            key: const Key('setting-help-browser-extension'),
            title: l10n.browserExtensionHelpTitle,
            body: l10n.browserExtensionHelpBody,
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
                  const Icon(Icons.extension_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.browserExtensionTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    label: connected
                        ? l10n.browserExtensionConnected
                        : l10n.browserExtensionLocked,
                    tone: connected ? StatusTone.ok : StatusTone.warn,
                    icon: connected ? Icons.link : Icons.lock_outline,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _installed
                    ? l10n.browserExtensionInstalled
                    : l10n.browserExtensionNotInstalled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        KvGroup(
          children: [
            SwitchListTile(
              key: const Key('setting-browser-pairing'),
              title: Text(l10n.browserExtensionPairing),
              subtitle: Text(l10n.browserExtensionPairingHelp),
              value: controller.settings.browserPairing,
              onChanged: (value) async {
                await controller.setBrowserPairing(value);
                await _refresh();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        KvFilledButton(
          key: const Key('install-browser-integration'),
          label: l10n.browserExtensionInstall,
          icon: Icons.download_outlined,
          onPressed: () async {
            final count = await installBrowserIntegration();
            await _refresh();
            if (!mounted) {
              return;
            }
            setState(() {
              _message = count > 0
                  ? l10n.browserExtensionInstallDone
                  : l10n.browserExtensionInstallMissingHost;
            });
          },
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!),
        ],
      ],
    );
  }
}
