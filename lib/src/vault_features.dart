import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/backup_pages.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_spring.dart';
import 'package:keyvault/src/kv_tokens.dart';

/// Opaque popup fill. Liquid Glass sets [ColorScheme.surface] to transparent,
/// so vault sheets and dialogs must not use that color.
Color vaultPopupFill(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF1A1A1A)
      : Colors.white;
}

Color vaultPopupOnFill(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF12141C);
}

class VaultsSettingsPage extends StatefulWidget {
  const VaultsSettingsPage({super.key, required this.controller});

  final VaultController controller;

  @override
  State<VaultsSettingsPage> createState() => _VaultsSettingsPageState();
}

class _VaultsSettingsPageState extends State<VaultsSettingsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshVaults();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onFill = vaultPopupOnFill(context);
    final fill = vaultPopupFill(context);
    return Material(
      key: const Key('vault-sheet'),
      color: fill,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            l10n.vaultScreenHelp,
            key: const Key('vault-screen-help'),
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: onFill, height: 1.35),
          ),
          const SizedBox(height: 16),
          for (final vault in widget.controller.vaults)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: fill,
                child: ListTile(
                  key: Key('vault-row-${vault.id}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: CircleAvatar(
                    backgroundColor: _parseColor(vault.color),
                    child: const Icon(
                      Icons.lock_outline,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          vault.name,
                          style: TextStyle(
                            color: onFill,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (vault.id == widget.controller.activeVault?.id)
                        Icon(Icons.check, color: onFill, size: 20),
                    ],
                  ),
                  subtitle: widget.controller.switcherItemCount(vault) == null
                      ? null
                      : Text(
                          l10n.vaultItemCount(
                            widget.controller.switcherItemCount(vault)!,
                          ),
                          style: TextStyle(
                            color: onFill.withValues(alpha: 0.78),
                          ),
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('vault-rename-${vault.id}'),
                        tooltip: l10n.vaultRename,
                        onPressed: () => showRenameVaultDialog(
                          context,
                          widget.controller,
                          vault,
                        ),
                        icon: Icon(Icons.edit_outlined, color: onFill),
                      ),
                      if (!vault.isDefault)
                        IconButton(
                          key: Key('vault-delete-${vault.id}'),
                          tooltip: l10n.vaultDelete,
                          onPressed: () => _confirmDelete(context, vault),
                          icon: Icon(Icons.delete_outline, color: onFill),
                        ),
                    ],
                  ),
                  onTap: () => widget.controller.switchToVault(vault.id),
                ),
              ),
            ),
          const SizedBox(height: 12),
          KvFilledButton(
            key: const Key('vault-new'),
            label: l10n.vaultAdd,
            onPressed: () => showCreateVaultDialog(context, widget.controller),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, VaultInfo vault) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: vaultPopupFill(context),
        title: Text(
          l10n.vaultDelete,
          style: TextStyle(color: vaultPopupOnFill(context)),
        ),
        content: Text(
          l10n.vaultDeleteConfirm(vault.name),
          style: TextStyle(color: vaultPopupOnFill(context)),
        ),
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
      widget.controller.deleteVaultEntry(vault.id, vault.id);
    }
  }
}

Future<void> showRenameVaultDialog(
  BuildContext context,
  VaultController controller,
  VaultInfo vault,
) async {
  final l10n = AppLocalizations.of(context);
  final name = TextEditingController(text: vault.name);
  await kvShowDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: vaultPopupFill(context),
        title: Text(
          l10n.vaultRename,
          style: TextStyle(color: vaultPopupOnFill(context)),
        ),
        content: TextField(
          key: const Key('vault-rename-name'),
          controller: name,
          style: TextStyle(color: vaultPopupOnFill(context)),
          decoration: InputDecoration(labelText: l10n.vaultName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              controller.renameVaultEntry(vault.id, name.text);
            },
            child: Text(l10n.save),
          ),
        ],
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
  await kvShowDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        key: const Key('vault-create-dialog'),
        backgroundColor: vaultPopupFill(context),
        title: Text(
          l10n.vaultNew,
          style: TextStyle(color: vaultPopupOnFill(context)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('vault-new-name'),
              controller: name,
              style: TextStyle(color: vaultPopupOnFill(context)),
              decoration: InputDecoration(
                labelText: l10n.vaultName,
                labelStyle: TextStyle(color: vaultPopupOnFill(context)),
              ),
            ),
            TextField(
              key: const Key('vault-new-password'),
              controller: password,
              obscureText: true,
              style: TextStyle(color: vaultPopupOnFill(context)),
              decoration: InputDecoration(
                labelText: l10n.masterPassword,
                labelStyle: TextStyle(color: vaultPopupOnFill(context)),
              ),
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
    return KvGlidingChipRow(
      height: 44,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 4),
      selectedId: controller.smartFilter ?? 'none',
      children: [
        for (final chip in chips)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: KvPressScale(
              child: KvChipAnchor(
                id: chip.$1,
                child: FilterChip(
                  key: Key('smart-${chip.$1}'),
                  label: Text(chip.$2),
                  selected: controller.smartFilter == chip.$1,
                  selectedColor: Colors.transparent,
                  onSelected: (_) {
                    controller.setSmartFilter(
                      controller.smartFilter == chip.$1 ? null : chip.$1,
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class BulkActionBar extends StatefulWidget {
  const BulkActionBar({super.key, required this.controller});

  final VaultController controller;

  @override
  State<BulkActionBar> createState() => _BulkActionBarState();
}

class _BulkActionBarState extends State<BulkActionBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  VaultController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (kvReduceMotion(context)) {
        _enter.value = 1;
      } else {
        kvSpringTo(_enter, 1, spring: KvSprings.spatial);
      }
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!controller.selecting) {
      return const SizedBox.shrink();
    }
    final reduce = kvReduceMotion(context);
    final onFill = vaultPopupOnFill(context);
    final fill = vaultPopupFill(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + safeBottom),
      child: Material(
        key: const Key('bulk-bar'),
        color: fill,
        elevation: 8,
        shadowColor: Colors.black.withValues(alpha: dark ? 0.45 : 0.18),
        surfaceTintColor: Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: dark ? const Color(0x33FFFFFF) : const Color(0x1F12141C),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Semantics(
                  label: l10n.bulkSelected(controller.selectedIds.length),
                  child: Container(
                    key: const Key('bulk-count'),
                    constraints: const BoxConstraints(minWidth: 28),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: onFill.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${controller.selectedIds.length}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: onFill,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      _bulkAction(
                        key: const Key('bulk-move'),
                        icon: Icons.drive_file_move_outline,
                        label: l10n.bulkMoveShort,
                        tooltip: l10n.moveToVault,
                        color: onFill,
                        onPressed: () => _pickVault(context, copy: false),
                      ),
                      _bulkAction(
                        key: const Key('bulk-tag'),
                        icon: Icons.sell_outlined,
                        label: l10n.bulkTagShort,
                        tooltip: l10n.bulkAddTag,
                        color: onFill,
                        onPressed: () => _promptTag(context),
                      ),
                      _bulkAction(
                        key: const Key('bulk-favorite'),
                        icon: Icons.star_outline,
                        label: l10n.favorite,
                        tooltip: l10n.favorite,
                        color: onFill,
                        onPressed: controller.bulkFavorite,
                      ),
                      _bulkAction(
                        key: const Key('bulk-delete'),
                        icon: Icons.delete_outline,
                        label: l10n.deleteLogin,
                        tooltip: l10n.deleteLogin,
                        color: onFill,
                        onPressed: () => _confirmDelete(context),
                      ),
                      _bulkAction(
                        key: const Key('bulk-cancel'),
                        icon: Icons.close,
                        label: l10n.done,
                        tooltip: l10n.done,
                        color: onFill,
                        onPressed: () => controller.toggleSelecting(false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (reduce) {
      return bar;
    }
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final t = _enter.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: Transform.scale(
              scale:
                  KvMotion.selectEnterScale +
                  (1 - KvMotion.selectEnterScale) * t,
              child: child,
            ),
          ),
        );
      },
      child: bar,
    );
  }

  Widget _bulkAction({
    required Key key,
    required IconData icon,
    required String label,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: key,
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: Semantics(
            button: true,
            label: tooltip,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _promptTag(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final field = TextEditingController();
    final tag = await kvShowDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: vaultPopupFill(context),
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
    final id = await kvShowDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: vaultPopupFill(context),
        title: Text(
          copy
              ? AppLocalizations.of(context).copyToVault
              : AppLocalizations.of(context).moveToVault,
        ),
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
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: vaultPopupFill(context),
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
    final added = await kvShowDialog<CustomFieldValue>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              backgroundColor: vaultPopupFill(context),
              title: Text(l10n.customFieldAdd),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: label,
                    decoration: InputDecoration(
                      labelText: l10n.customFieldLabel,
                    ),
                  ),
                  DropdownButton<String>(
                    value: kind,
                    dropdownColor: vaultPopupFill(context),
                    items: [
                      DropdownMenuItem(
                        value: 'text',
                        child: Text(l10n.customFieldText),
                      ),
                      DropdownMenuItem(
                        value: 'hidden',
                        child: Text(l10n.customFieldHidden),
                      ),
                      DropdownMenuItem(
                        value: 'url',
                        child: Text(l10n.customFieldUrl),
                      ),
                      DropdownMenuItem(
                        value: 'date',
                        child: Text(l10n.customFieldDate),
                      ),
                      DropdownMenuItem(
                        value: 'totp',
                        child: Text(l10n.customFieldTotp),
                      ),
                    ],
                    onChanged: (next) => setLocal(() => kind = next ?? 'text'),
                  ),
                  TextField(
                    controller: value,
                    decoration: InputDecoration(
                      labelText: l10n.customFieldValue,
                    ),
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

  Widget? _trailing(
    BuildContext context,
    AppLocalizations l10n,
    CustomFieldValue field,
  ) {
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
        icon: Icon(
          _revealed.contains(field.id)
              ? Icons.visibility_off
              : Icons.visibility,
        ),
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
                Text(
                  '${l10n.emergencyKitSync}: ${controller.cloudProvider.isEmpty ? l10n.cloudStatusNotConfigured : controller.cloudProvider}',
                ),
                if ((controller.folderName ?? '').isNotEmpty)
                  Text(controller.folderName!),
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
          const SizedBox(height: 8),
          KvFilledButton(
            key: const Key('emergency-kit-share'),
            label: l10n.emergencyKitShare,
            onPressed: () async {
              final bytes = controller.emergencyPdfBytes;
              if (bytes == null) {
                return;
              }
              await controller.runWithAutoLockSuppressed(() async {
                await sharePdfBytes(bytes, 'keyvault-emergency-kit.pdf');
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
  final id = await kvShowModalBottomSheet<String>(
    context: context,
    backgroundColor: vaultPopupFill(context),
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
