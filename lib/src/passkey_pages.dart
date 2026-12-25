import 'package:intl/intl.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/passkey_channel.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:keyvault/src/website_icon.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';

String passkeyAlgorithmLabel(AppLocalizations l10n, String algorithm) {
  return switch (algorithm) {
    'EdDSA' || 'Ed25519' => l10n.passkeyAlgorithmEd25519,
    _ => l10n.passkeyAlgorithmEs256,
  };
}

String passkeyDate(BuildContext context, int ms) {
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMMMd(locale).format(
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal(),
  );
}

class PasskeyListPage extends StatelessWidget {
  const PasskeyListPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.visiblePasskeys();
    return Column(
      children: [
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.passkeyEmpty,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.passkeyEmptyHelp,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    16,
                    8,
                    16,
                    88 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassPanel(
                        radius: 18,
                        child: PasskeyTile(
                          controller: controller,
                          passkey: row,
                          selected:
                              controller.openPasskeyId == row.credentialId,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class PasskeyTile extends StatelessWidget {
  const PasskeyTile({
    super.key,
    required this.controller,
    required this.passkey,
    this.selected = false,
  });

  final VaultController controller;
  final PasskeyInfo passkey;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lastUsed = passkey.lastUsedAt == null
        ? l10n.passkeyNeverUsed
        : l10n.passkeyLastUsed(passkeyDate(context, passkey.lastUsedAt!));
    return Material(
      color: selected
          ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.16)
          : Colors.transparent,
      child: InkWell(
        onTap: () => controller.openPasskey(passkey.credentialId),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              ItemBadge(
                title: passkey.rpName.isEmpty ? passkey.rpId : passkey.rpName,
                category: 'passkey',
                url: 'https://${passkey.rpId}',
                enabled: controller.settings.websiteIcons,
                epoch: controller.iconEpoch,
                load: controller.icons.load,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      passkey.rpName.isEmpty ? passkey.rpId : passkey.rpName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${passkey.rpId} · ${passkey.userName}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      '${l10n.passkeyCreated(passkeyDate(context, passkey.createdAt))} · $lastUsed',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (controller.linkedLoginFor(passkey) != null)
                      Text(
                        controller.linkedLoginFor(passkey)!.title,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              StatusPill(
                label: passkeyAlgorithmLabel(l10n, passkey.algorithm),
                tone: StatusTone.info,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PasskeyDetailPage extends StatelessWidget {
  const PasskeyDetailPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final passkey = controller.openPasskeyView();
    if (passkey == null) {
      return Center(child: Text(l10n.passkeyEmpty));
    }
    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          children: [
            ItemBadge(
              title: passkey.rpName.isEmpty ? passkey.rpId : passkey.rpName,
              category: 'passkey',
              url: 'https://${passkey.rpId}',
              enabled: controller.settings.websiteIcons,
              epoch: controller.iconEpoch,
              load: controller.icons.load,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    passkey.rpName.isEmpty ? passkey.rpId : passkey.rpName,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(passkey.userName),
                ],
              ),
            ),
            StatusPill(
              label: passkeyAlgorithmLabel(l10n, passkey.algorithm),
              tone: StatusTone.info,
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassPanel(
          radius: 22,
          child: Column(
            children: [
              _PasskeyMeta(label: l10n.passkeyRpId, value: passkey.rpId),
              const Divider(height: 1, thickness: 1),
              _PasskeyMeta(label: l10n.passkeyUsername, value: passkey.userName),
              const Divider(height: 1, thickness: 1),
              _PasskeyMeta(
                label: l10n.passkeyCreated('').trim(),
                value: passkeyDate(context, passkey.createdAt),
              ),
              const Divider(height: 1, thickness: 1),
              _PasskeyMeta(
                label: l10n.passkeyLastUsed('').trim(),
                value: passkey.lastUsedAt == null
                    ? l10n.passkeyNeverUsed
                    : passkeyDate(context, passkey.lastUsedAt!),
              ),
              const Divider(height: 1, thickness: 1),
              _LinkedLoginRow(controller: controller, passkey: passkey),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonal(
              key: const Key('passkey-link-login'),
              onPressed: () => showPasskeyLoginPicker(
                context,
                controller: controller,
                credentialId: passkey.credentialId,
              ),
              child: Text(
                passkey.linkedItemId == null
                    ? l10n.passkeyLinkLogin
                    : l10n.passkeyChangeLogin,
              ),
            ),
            if (passkey.linkedItemId != null)
              TextButton(
                key: const Key('passkey-unlink-login'),
                onPressed: () =>
                    controller.linkPasskey(passkey.credentialId, null),
                child: Text(l10n.passkeyUnlinkLogin),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => _confirmDelete(context, passkey),
          child: Text(
            l10n.passkeyDelete,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, PasskeyInfo passkey) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.passkeyDeleteTitle),
        content: Text(l10n.passkeyDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.passkeyDelete),
          ),
        ],
      ),
    );
    if (ok == true) {
      controller.deleteOpenPasskey();
    }
  }
}

class LinkedPasskeysCard extends StatelessWidget {
  const LinkedPasskeysCard({
    super.key,
    required this.controller,
    required this.itemId,
  });

  final VaultController controller;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.passkeysForItem(itemId);
    final unlinked = controller.unlinkedPasskeys();
    if (rows.isEmpty && unlinked.isEmpty) {
      return const SizedBox.shrink();
    }
    return GlassPanel(
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 4),
            child: Text(
              l10n.passkeyLinked,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
              child: Text(l10n.passkeyNoLinkedLogin),
            ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1),
            PasskeyTile(controller: controller, passkey: rows[i]),
          ],
          if (unlinked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonal(
                  key: const Key('login-link-passkey'),
                  onPressed: () => showLoginPasskeyPicker(
                    context,
                    controller: controller,
                    itemId: itemId,
                  ),
                  child: Text(l10n.passkeyLinkPasskey),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LinkedLoginRow extends StatelessWidget {
  const _LinkedLoginRow({required this.controller, required this.passkey});

  final VaultController controller;
  final PasskeyInfo passkey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final login = controller.linkedLoginFor(passkey);
    return InkWell(
      onTap: login == null ? null : () => controller.openItem(login.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.passkeyLinkedLogin,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Flexible(
              child: Text(
                login?.title ?? l10n.passkeyNoLinkedLogin,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showPasskeyLoginPicker(
  BuildContext context, {
  required VaultController controller,
  required String credentialId,
}) {
  final l10n = AppLocalizations.of(context);
  final logins = controller.loginChoices();
  return kvShowModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GlassPanel(
          overlay: true,
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    l10n.passkeyPickLogin,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final login in logins)
                ListTile(
                  title: Text(login.title),
                  subtitle: Text(login.subtitle),
                  onTap: () {
                    controller.linkPasskey(credentialId, login.id);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showLoginPasskeyPicker(
  BuildContext context, {
  required VaultController controller,
  required String itemId,
}) {
  final l10n = AppLocalizations.of(context);
  final rows = controller.unlinkedPasskeys();
  return kvShowModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: GlassPanel(
          overlay: true,
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    rows.isEmpty ? l10n.passkeyNoUnlinked : l10n.passkeyLinkPasskey,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final row in rows)
                ListTile(
                  title: Text(row.rpName.isEmpty ? row.rpId : row.rpName),
                  subtitle: Text(row.userName),
                  onTap: () {
                    controller.linkPasskey(row.credentialId, itemId);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

class PasskeySettingsCard extends StatefulWidget {
  const PasskeySettingsCard({super.key});

  @override
  State<PasskeySettingsCard> createState() => _PasskeySettingsCardState();
}

class _PasskeySettingsCardState extends State<PasskeySettingsCard>
    with WidgetsBindingObserver {
  PasskeyProviderStatus _status = const PasskeyProviderStatus(
    supported: false,
    enabled: false,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    final status = await readPasskeyProviderStatus();
    if (mounted) {
      setState(() => _status = status);
    }
  }

  Future<void> _openSettings() async {
    final opened = await openPasskeyProviderSettings();
    if (!opened && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.passkeysOpenSettingsFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final host = passkeyHost();
    final title = switch (host) {
      PasskeyHost.android => l10n.passkeysCredentialManager,
      PasskeyHost.apple => l10n.passkeysAppleTitle,
      PasskeyHost.desktop => l10n.passkeysDesktopTitle,
    };
    final help = switch (host) {
      PasskeyHost.android => l10n.passkeysCredentialManagerHelp,
      PasskeyHost.apple => l10n.passkeysAppleHelp,
      PasskeyHost.desktop => l10n.passkeysDesktopHelp,
    };
    final label = switch (host) {
      PasskeyHost.android => !_status.supported
          ? l10n.passkeysStatusUnsupported
          : _status.enabled
          ? l10n.passkeysStatusOn
          : l10n.passkeysStatusOff,
      PasskeyHost.apple => l10n.passkeysStatusApple,
      PasskeyHost.desktop => l10n.passkeysStatusDesktop,
    };
    final tone = switch (host) {
      PasskeyHost.android => !_status.supported
          ? StatusTone.neutral
          : _status.enabled
          ? StatusTone.ok
          : StatusTone.warn,
      PasskeyHost.apple || PasskeyHost.desktop => StatusTone.ok,
    };
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.key_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      help,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              KvHelpButton(
                key: const Key('setting-help-passkeys'),
                title: l10n.helpPasskeysTitle,
                body: l10n.helpPasskeysBody,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(label: label, tone: tone),
              if (host == PasskeyHost.android)
                FilledButton.tonal(
                  key: const Key('open-passkey-settings'),
                  onPressed: _openSettings,
                  child: Text(l10n.passkeysOpenSettings),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PasskeyMeta extends StatelessWidget {
  const _PasskeyMeta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
