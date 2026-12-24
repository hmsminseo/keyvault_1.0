import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

class VaultSwitcherButton extends StatelessWidget {
  const VaultSwitcherButton({super.key, required this.controller, this.compact = false});

  final VaultController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vault = controller.activeVault;
    final name = vault?.name ?? l10n.vaultPersonal;
    final count = controller.switcherItemCount(vault);
    return Semantics(
      button: true,
      label: l10n.vaultSwitcher,
      child: InkWell(
        key: const Key('vault-switcher'),
        onTap: () => showVaultSwitcher(context, controller),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: _parseColor(vault?.color ?? '#1E6AFF'),
                child: const Icon(Icons.lock_outline, size: 14, color: Colors.white),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name, overflow: TextOverflow.ellipsis),
                      if (count != null)
                        Text(
                          l10n.vaultItemCount(count),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more, size: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showVaultSwitcher(
  BuildContext context,
  VaultController controller,
) async {
  controller.refreshVaults();
  final l10n = AppLocalizations.of(context);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.vaultSwitcher, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final vault in controller.vaults)
                ListTile(
                  key: Key('vault-row-${vault.id}'),
                  leading: CircleAvatar(
                    backgroundColor: _parseColor(vault.color),
                    child: const Icon(Icons.lock_outline, color: Colors.white, size: 16),
                  ),
                  title: Text(vault.name),
                  subtitle: controller.switcherItemCount(vault) == null
                      ? null
                      : Text(l10n.vaultItemCount(controller.switcherItemCount(vault)!)),
                  trailing: vault.id == controller.activeVault?.id
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    controller.switchToVault(vault.id);
                  },
                ),
              const SizedBox(height: 8),
              KvFilledButton(
                key: const Key('vault-new'),
                label: l10n.vaultNew,
                onPressed: () {
                  Navigator.pop(context);
                  showCreateVaultDialog(context, controller);
                },
              ),
              TextButton(
                key: const Key('vault-manage'),
                onPressed: () {
                  Navigator.pop(context);
                  showManageVaults(context, controller);
                },
                child: Text(l10n.vaultManage),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showCreateVaultDialog(
  BuildContext context,
  VaultController controller,
) async {
  final l10n = AppLocalizations.of(context);
  final name = TextEditingController();
  final password = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        title: Text(l10n.vaultNew),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('vault-new-name'),
              controller: name,
              decoration: InputDecoration(labelText: l10n.vaultName),
            ),
            TextField(
              key: const Key('vault-new-password'),
              controller: password,
              obscureText: true,
              decoration: InputDecoration(labelText: l10n.masterPassword),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              controller.createNamedVault(
                name: name.text,
                password: password.text,
              );
            },
            child: Text(l10n.vaultCreate),
          ),
        ],
      );
    },
  );
}

Future<void> showManageVaults(
  BuildContext context,
  VaultController controller,
) async {
  final l10n = AppLocalizations.of(context);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (context) {
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.vaultManage, style: Theme.of(context).textTheme.titleMedium),
            for (final vault in controller.vaults)
              ListTile(
                title: Text(vault.name),
                subtitle: controller.switcherItemCount(vault) == null
                    ? null
                    : Text(l10n.vaultItemCount(controller.switcherItemCount(vault)!)),
                trailing: vault.isDefault
                    ? null
                    : IconButton(
                        tooltip: l10n.deleteLogin,
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor:
                                  Theme.of(context).dialogTheme.backgroundColor,
                              title: Text(l10n.vaultDelete),
                              content: Text(l10n.vaultDeleteConfirm(vault.name)),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: Text(l10n.cancel),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: Text(l10n.vaultDelete),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            controller.deleteVaultEntry(vault.id, vault.id);
                          }
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
              ),
          ],
        ),
      );
    },
  );
}

class SmartFilterBar extends StatelessWidget {
  const SmartFilterBar({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chips = [
      ('weak', l10n.filterWeak),
      ('reused', l10n.filterReused),
      ('expiring', l10n.filterExpiring),
      ('totp', l10n.filterHas2fa),
      ('attachments', l10n.filterAttachments),
    ];
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 4),
        children: [
          for (final chip in chips)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(
                key: Key('smart-${chip.$1}'),
                label: Text(chip.$2),
                selected: controller.smartFilter == chip.$1,
                onSelected: (_) {
                  controller.setSmartFilter(
                    controller.smartFilter == chip.$1 ? null : chip.$1,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class BulkActionBar extends StatelessWidget {
  const BulkActionBar({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!controller.selecting) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Wrap(
          spacing: 8,
          children: [
            Text(l10n.bulkSelected(controller.selectedIds.length)),
            TextButton(
              key: const Key('bulk-tag'),
              onPressed: () => _promptTag(context),
              child: Text(l10n.bulkAddTag),
            ),
            TextButton(
              key: const Key('bulk-move'),
              onPressed: () => _pickVault(context, copy: false),
              child: Text(l10n.moveToVault),
            ),
            TextButton(
              key: const Key('bulk-travel'),
              onPressed: controller.bulkTravelSafe,
              child: Text(l10n.travelSafe),
            ),
            TextButton(
              key: const Key('bulk-delete'),
              onPressed: () => _confirmDelete(context),
              child: Text(l10n.deleteLogin),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _promptTag(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final field = TextEditingController();
    final tag = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        title: Text(l10n.bulkAddTag),
        content: TextField(controller: field),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, field.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (tag != null) {
      await controller.bulkAddTag(tag);
    }
  }

  Future<void> _pickVault(BuildContext context, {required bool copy}) async {
    final id = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        title: Text(copy ? AppLocalizations.of(context).copyToVault : AppLocalizations.of(context).moveToVault),
        children: [
          for (final vault in controller.vaults)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, vault.id),
              child: Text(vault.name),
            ),
        ],
      ),
    );
    if (id != null) {
      await controller.bulkMoveToVault(id);
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        title: Text(l10n.deleteLogin),
        content: Text(l10n.bulkDeleteConfirm(controller.selectedIds.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteLogin),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.bulkDelete();
    }
  }
}

class CustomFieldsEditor extends StatefulWidget {
  const CustomFieldsEditor({
    super.key,
    required this.fields,
    required this.onChanged,
  });

  final List<CustomFieldValue> fields;
  final ValueChanged<List<CustomFieldValue>> onChanged;

  @override
  State<CustomFieldsEditor> createState() => _CustomFieldsEditorState();
}

class _CustomFieldsEditorState extends State<CustomFieldsEditor> {
  late List<CustomFieldValue> _fields;

  @override
  void initState() {
    super.initState();
    _fields = [...widget.fields];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.customFields, style: Theme.of(context).textTheme.titleSmall),
        for (var i = 0; i < _fields.length; i++)
          ListTile(
            key: Key('custom-field-$i'),
            title: Text(_fields[i].label),
            subtitle: Text(_fields[i].kind),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.moveUp,
                  onPressed: i == 0
                      ? null
                      : () {
                          setState(() {
                            final item = _fields.removeAt(i);
                            _fields.insert(i - 1, item);
                          });
                          widget.onChanged(_fields);
                        },
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: l10n.deleteLogin,
                  onPressed: () {
                    setState(() => _fields.removeAt(i));
                    widget.onChanged(_fields);
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        TextButton.icon(
          key: const Key('custom-field-add'),
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: Text(l10n.customFieldAdd),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final label = TextEditingController();
    final value = TextEditingController();
    var kind = 'text';
    final added = await showDialog<CustomFieldValue>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
              title: Text(l10n.customFieldAdd),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: label,
                    decoration: InputDecoration(labelText: l10n.customFieldLabel),
                  ),
                  DropdownButton<String>(
                    value: kind,
                    items: [
                      DropdownMenuItem(value: 'text', child: Text(l10n.customFieldText)),
                      DropdownMenuItem(value: 'hidden', child: Text(l10n.customFieldHidden)),
                      DropdownMenuItem(value: 'url', child: Text(l10n.customFieldUrl)),
                      DropdownMenuItem(value: 'date', child: Text(l10n.customFieldDate)),
                      DropdownMenuItem(value: 'totp', child: Text(l10n.customFieldTotp)),
                    ],
                    onChanged: (next) => setLocal(() => kind = next ?? 'text'),
                  ),
                  TextField(
                    controller: value,
                    decoration: InputDecoration(labelText: l10n.customFieldValue),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    CustomFieldValue(
                      id: '',
                      label: label.text,
                      kind: kind,
                      value: value.text,
                    ),
                  ),
                  child: Text(l10n.save),
                ),
              ],
            );
          },
        );
      },
    );
    if (added != null && added.label.trim().isNotEmpty) {
      setState(() => _fields.add(added));
      widget.onChanged(_fields);
    }
  }
}

class CustomFieldsDetail extends StatefulWidget {
  const CustomFieldsDetail({
    super.key,
    required this.controller,
    required this.fields,
  });

  final VaultController controller;
  final List<CustomFieldValue> fields;

  @override
  State<CustomFieldsDetail> createState() => _CustomFieldsDetailState();
}

class _CustomFieldsDetailState extends State<CustomFieldsDetail> {
  final Set<String> _revealed = {};

  @override
  Widget build(BuildContext context) {
    if (widget.fields.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return GlassPanel(
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              l10n.customFields,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final field in widget.fields)
            ListTile(
              key: Key('custom-detail-${field.id}'),
              title: Text(field.label),
              subtitle: Text(_display(field)),
              trailing: _trailing(context, l10n, field),
              onTap: field.kind == 'url' && field.value.isNotEmpty
                  ? () => widget.controller.copy(field.value)
                  : null,
            ),
        ],
      ),
    );
  }

  String _display(CustomFieldValue field) {
    if (field.kind == 'hidden' && !_revealed.contains(field.id)) {
      return '••••••••';
    }
    if (field.kind == 'totp' && field.value.isNotEmpty) {
      try {
        final code = widget.controller.totp(field.value);
        return '${code.code} · ${code.secondsRemaining}s';
      } catch (_) {
        return field.value;
      }
    }
    return field.value;
  }

  Widget? _trailing(BuildContext context, AppLocalizations l10n, CustomFieldValue field) {
    if (field.kind == 'hidden') {
      return IconButton(
        tooltip: l10n.reveal,
        onPressed: () {
          setState(() {
            if (!_revealed.add(field.id)) {
              _revealed.remove(field.id);
            }
          });
        },
        icon: Icon(_revealed.contains(field.id) ? Icons.visibility_off : Icons.visibility),
      );
    }
    if (field.kind == 'totp' || field.kind == 'url' || field.value.isNotEmpty) {
      return IconButton(
        tooltip: l10n.copy,
        onPressed: () {
          if (field.kind == 'totp') {
            try {
              widget.controller.copy(widget.controller.totp(field.value).code);
              return;
            } catch (_) {}
          }
          widget.controller.copy(field.value);
        },
        icon: const Icon(Icons.copy),
      );
    }
    return null;
  }
}

class EmergencyKitPage extends StatefulWidget {
  const EmergencyKitPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<EmergencyKitPage> createState() => _EmergencyKitPageState();
}

class _EmergencyKitPageState extends State<EmergencyKitPage> {
  final _password = TextEditingController();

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
    final vault = controller.activeVault;
    return ListView(
      key: const Key('emergency-kit'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.emergencyKitTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            KvHelpButton(
              key: const Key('setting-help-emergency-kit'),
              title: l10n.helpEmergencyKitTitle,
              body: l10n.helpEmergencyKitBody,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!controller.emergencyKitVerified) ...[
          Text(l10n.emergencyKitUnlock),
          const SizedBox(height: 12),
          TextField(
            key: const Key('emergency-kit-password'),
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(labelText: l10n.masterPassword),
          ),
          const SizedBox(height: 12),
          KvFilledButton(
            label: l10n.unlockButton,
            onPressed: () => controller.verifyEmergencyKit(_password.text),
          ),
        ] else ...[
          GlassPanel(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${l10n.vaultName}: ${vault?.name ?? l10n.vaultPersonal}'),
                Text('${l10n.vaultIdLabel}: ${vault?.id ?? ''}'),
                Text(l10n.emergencyKitPasswordBlank),
                const SizedBox(height: 8),
                Text(l10n.emergencyKitInstructions),
              ],
            ),
          ),
          const SizedBox(height: 12),
          KvFilledButton(
            key: const Key('emergency-kit-save'),
            label: l10n.emergencyKitSave,
            onPressed: () async {
              final bytes = controller.emergencyPdfBytes;
              if (bytes == null) {
                return;
              }
              await controller.runWithAutoLockSuppressed(() async {
                await FilePicker.saveFile(
                  dialogTitle: l10n.emergencyKitSave,
                  fileName: 'keyvault-emergency-kit.pdf',
                  bytes: bytes,
                );
              });
            },
          ),
        ],
      ],
    );
  }
}

Future<void> showMoveCopySheet(
  BuildContext context,
  VaultController controller, {
  required bool copy,
}) async {
  final l10n = AppLocalizations.of(context);
  final id = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (context) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(copy ? l10n.copyToVault : l10n.moveToVault)),
            for (final vault in controller.vaults)
              ListTile(
                title: Text(vault.name),
                onTap: () => Navigator.pop(context, vault.id),
              ),
          ],
        ),
      );
    },
  );
  if (id != null) {
    await controller.transferOpenItem(id, copy: copy);
  }
}

Color _parseColor(String hex) {
  final cleaned = hex.replaceAll('#', '');
  final value = int.tryParse(cleaned, radix: 16) ?? 0x1E6AFF;
  return Color(0xFF000000 | value);
}
