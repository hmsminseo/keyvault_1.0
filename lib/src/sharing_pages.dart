import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/app_name.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:keyvault/src/kv_motion.dart';

class SharingPage extends StatelessWidget {
  const SharingPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.sharingPane) {
      SharingPane.mine => _Mine(controller: controller),
      SharingPane.add => _AddContact(controller: controller),
      SharingPane.share => _ShareItem(controller: controller),
      SharingPane.import => _ImportItem(controller: controller),
    };
  }
}

class QrMark extends StatelessWidget {
  const QrMark({super.key, required this.size, required this.dark});

  final int size;
  final List<bool> dark;

  @override
  Widget build(BuildContext context) {
    if (size <= 0 || dark.length != size * size) {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: CustomPaint(
            size: const Size.square(196),
            painter: _QrPainter(size, dark),
          ),
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.count, this.dark);

  final int count;
  final List<bool> dark;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / count;
    final paint = Paint()..color = Colors.black;
    for (var y = 0; y < count; y++) {
      for (var x = 0; x < count; x++) {
        if (dark[y * count + x]) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.dark != dark;
}

class _Mine extends StatelessWidget {
  const _Mine({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final card = controller.sharingKeyView;
    final contacts = controller.sharingContacts;
    return ListView(
      padding: _pagePad(context),
      children: [
        if (card != null)
          _GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Semantics(
                    label: l10n.sharingMineTitle,
                    child: QrMark(size: card.qrSize, dark: card.qrDark),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.sharingFingerprint,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _HexBlocks(groups: card.hexGroups),
                const SizedBox(height: 16),
                Text(
                  l10n.sharingWords,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _WordChips(words: card.words),
                const SizedBox(height: 16),
                _WideButton(
                  filled: true,
                  icon: Icons.file_download_outlined,
                  label: l10n.sharingExport,
                  onPressed: () {
                    _confirmed(context, controller, () {
                      return _save(
                        controller,
                        card.card,
                        'keyvault-sharing-key.kvpk',
                      );
                    });
                  },
                ),
              ],
            ),
          ),
        _section(context, l10n.sharingContacts),
        if (contacts.isEmpty)
          _EmptyNote(text: l10n.sharingNoContacts)
        else
          _GlassCard(
            child: Column(
              children: [
                for (var i = 0; i < contacts.length; i++) ...[
                  if (i > 0) const _Hairline(),
                  _PersonRow(contact: contacts[i]),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        _GlassCard(
          child: Column(
            children: [
              _NavRow(
                icon: Icons.person_add_alt_outlined,
                label: l10n.sharingAddContact,
                onTap: () => controller.showSharing(SharingPane.add),
              ),
              const _Hairline(),
              _NavRow(
                icon: Icons.ios_share,
                label: l10n.sharingShareItem,
                onTap: () => controller.showSharing(SharingPane.share),
              ),
              const _Hairline(),
              _NavRow(
                icon: Icons.move_to_inbox_outlined,
                label: l10n.sharingImportItem,
                onTap: () => controller.showSharing(SharingPane.import),
              ),
            ],
          ),
        ),
        _ErrorNote(controller: controller),
      ],
    );
  }
}

class _AddContact extends StatefulWidget {
  const _AddContact({required this.controller});

  final VaultController controller;

  @override
  State<_AddContact> createState() => _AddContactState();
}

class _AddContactState extends State<_AddContact> {
  final _name = TextEditingController();
  bool _unreadable = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final staged = controller.stagedCard;
    final match = staged == null
        ? null
        : controller.sharingContacts
              .where((contact) => contact.name == _name.text.trim())
              .firstOrNull;
    final shown =
        match ??
        (controller.seedSharingPreview
            ? controller.sharingContacts
                  .where((contact) => !contact.verified)
                  .firstOrNull
            : null);
    final waiting = staged == null && shown == null && !_unreadable;
    return ListView(
      padding: _pagePad(context),
      children: [
        _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: l10n.sharingName),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              _WideButton(
                icon: Icons.qr_code_scanner,
                label: l10n.sharingScan,
                onPressed: () => _scan(context),
              ),
              const SizedBox(height: 8),
              _WideButton(
                icon: Icons.folder_open_outlined,
                label: l10n.sharingImportFile,
                onPressed: () => _open(context),
              ),
            ],
          ),
        ),
        if (waiting) ...[
          const SizedBox(height: 12),
          _EmptyNote(text: l10n.sharingEmptyKey),
        ],
        if (_unreadable) ...[
          const SizedBox(height: 12),
          _Notice(text: l10n.sharingCouldNotRead),
        ],
        _ErrorNote(controller: controller),
        if (shown != null) ...[
          const SizedBox(height: 16),
          _GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.sharingCompare),
                const SizedBox(height: 12),
                _HexBlocks(groups: shown.hexGroups),
                const SizedBox(height: 12),
                _WordChips(words: shown.words),
                const SizedBox(height: 16),
                _WideButton(
                  filled: true,
                  icon: Icons.check,
                  label: l10n.sharingMarkVerified,
                  onPressed: shown.verified
                      ? null
                      : () => controller.verifySharingContact(shown.id),
                ),
              ],
            ),
          ),
        ],
        if (staged != null && match == null) ...[
          const SizedBox(height: 12),
          _WideButton(
            filled: true,
            icon: Icons.person_add_alt_outlined,
            label: l10n.sharingAddContact,
            onPressed: _name.text.trim().isEmpty
                ? null
                : () => controller.addSharingContact(_name.text),
          ),
        ],
      ],
    );
  }

  Future<void> _scan(BuildContext context) async {
    final bytes = await Navigator.of(
      context,
    ).push<Uint8List>(MaterialPageRoute(builder: (_) => const _QrScanPage()));
    if (bytes != null) {
      setState(() => _unreadable = false);
      widget.controller.stageSharingCard(bytes);
    }
  }

  Future<void> _open(BuildContext context) async {
    try {
      final picked = await widget.controller.runWithAutoLockSuppressed(
        FilePicker.pickFile,
      );
      if (picked == null) {
        return;
      }
      final length = await picked.length();
      if (length != null && length > 48 * 1024) {
        setState(() => _unreadable = true);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() => _unreadable = false);
      widget.controller.stageSharingCard(bytes);
    } catch (_) {
      if (mounted) {
        setState(() => _unreadable = true);
      }
    }
  }
}

class _ShareItem extends StatelessWidget {
  const _ShareItem({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = controller.items;
    final contacts = controller.sharingContacts;
    final contact = contacts
        .where((row) => row.id == controller.shareContactId)
        .firstOrNull;
    final ready =
        controller.shareItemId != null && controller.shareContactId != null;
    final packaged = controller.sharePackage;
    return ListView(
      padding: _pagePad(context),
      children: [
        _Notice(icon: Icons.info_outline, text: l10n.sharingCopyWarning),
        _section(context, l10n.sharingChooseItem),
        if (items.isEmpty)
          _EmptyNote(text: l10n.sharingNoItems)
        else
          _GlassCard(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const _Hairline(),
                  _ItemChoice(
                    item: items[i],
                    selected: items[i].id == controller.shareItemId,
                    onTap: () => controller.chooseShareItem(items[i].id),
                  ),
                ],
              ],
            ),
          ),
        _section(context, l10n.sharingChooseContact),
        if (contacts.isEmpty)
          _EmptyNote(text: l10n.sharingNoContacts)
        else
          _GlassCard(
            child: Column(
              children: [
                for (var i = 0; i < contacts.length; i++) ...[
                  if (i > 0) const _Hairline(),
                  _PersonRow(
                    contact: contacts[i],
                    selected: contacts[i].id == controller.shareContactId,
                    onTap: () => controller.chooseShareContact(contacts[i].id),
                  ),
                ],
              ],
            ),
          ),
        if (contact != null && !contact.verified) ...[
          const SizedBox(height: 12),
          _Notice(
            icon: Icons.info_outline,
            text: l10n.sharingUnverifiedWarning,
          ),
        ],
        const SizedBox(height: 12),
        _GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(l10n.sharingOmitTotp),
            subtitle: Text(l10n.sharingOmitTotpHelp),
            value: controller.omitTotp,
            onChanged: controller.setOmitTotp,
          ),
        ),
        const SizedBox(height: 16),
        _WideButton(
          filled: true,
          icon: Icons.ios_share,
          label: l10n.sharingCreateShare,
          onPressed: ready
              ? () {
                  _confirmed(context, controller, () async {
                    controller.sealShare();
                  });
                }
              : null,
        ),
        if (packaged != null) ...[
          const SizedBox(height: 16),
          _GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (packaged.qrSize == 0)
                  Text(l10n.sharingTooBig)
                else
                  Center(
                    child: QrMark(size: packaged.qrSize, dark: packaged.qrDark),
                  ),
                const SizedBox(height: 12),
                _WideButton(
                  icon: Icons.file_download_outlined,
                  label: l10n.sharingSaveFile,
                  onPressed: () =>
                      _save(
                        controller,
                        packaged.bytes,
                        'keyvault-share.kvshare',
                      ),
                ),
              ],
            ),
          ),
        ],
        _ErrorNote(controller: controller),
      ],
    );
  }
}

class _ImportItem extends StatefulWidget {
  const _ImportItem({required this.controller});

  final VaultController controller;

  @override
  State<_ImportItem> createState() => _ImportItemState();
}

class _ImportItemState extends State<_ImportItem> {
  bool _unreadable = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final preview = controller.sharePreview;
    final sender = preview == null
        ? ''
        : (preview.senderName.isEmpty
              ? l10n.sharingUnknownSender
              : preview.senderName);
    return ListView(
      padding: _pagePad(context),
      children: [
        _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _WideButton(
                icon: Icons.qr_code_scanner,
                label: l10n.sharingScan,
                onPressed: () => _scan(context),
              ),
              const SizedBox(height: 8),
              _WideButton(
                icon: Icons.folder_open_outlined,
                label: l10n.sharingImportFile,
                onPressed: () => _open(context),
              ),
            ],
          ),
        ),
        if (preview == null &&
            !_unreadable &&
            controller.errorToken == null) ...[
          const SizedBox(height: 12),
          _EmptyNote(text: l10n.sharingEmptyShare),
        ],
        if (_unreadable) ...[
          const SizedBox(height: 12),
          _Notice(text: l10n.sharingCouldNotRead),
        ],
        _ErrorNote(controller: controller),
        if (preview != null) ...[
          const SizedBox(height: 16),
          _GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.sharingSender,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _PersonRow(
                  name: sender,
                  words: preview.words,
                  verified: preview.verified,
                ),
                const SizedBox(height: 12),
                _HexBlocks(groups: preview.hexGroups),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _GlassCard(
            child: Column(
              children: [
                for (var i = 0; i < preview.fields.length; i++) ...[
                  if (i > 0) const _Hairline(),
                  _FieldRow(field: preview.fields[i]),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (preview.alreadyImported)
            _Notice(text: l10n.sharingAlreadyImported)
          else
            _WideButton(
              filled: true,
              icon: Icons.add,
              label: l10n.sharingAddToVault,
              onPressed: controller.stagedCard == null
                  ? null
                  : () async {
                      final bytes = controller.stagedCard!;
                      if (!preview.verified) {
                        final accepted = await _confirmUnverified(
                          context,
                          preview.words,
                        );
                        if (accepted != true || !context.mounted) {
                          return;
                        }
                      }
                      await _confirmed(context, controller, () async {
                        controller.importShare(bytes);
                      });
                    },
            ),
        ],
      ],
    );
  }

  Future<void> _scan(BuildContext context) async {
    final bytes = await Navigator.of(
      context,
    ).push<Uint8List>(MaterialPageRoute(builder: (_) => const _QrScanPage()));
    if (bytes != null) {
      setState(() => _unreadable = false);
      widget.controller.stageSharingCard(bytes);
      widget.controller.previewShare(bytes);
    }
  }

  Future<void> _open(BuildContext context) async {
    try {
      final picked = await widget.controller.runWithAutoLockSuppressed(
        FilePicker.pickFile,
      );
      if (picked == null) {
        return;
      }
      final length = await picked.length();
      if (length != null && length > 48 * 1024) {
        setState(() => _unreadable = true);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() => _unreadable = false);
      widget.controller.stageSharingCard(bytes);
      widget.controller.previewShare(bytes);
    } catch (_) {
      if (mounted) {
        setState(() => _unreadable = true);
      }
    }
  }
}

class _QrScanPage extends StatelessWidget {
  const _QrScanPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sharingScan)),
      body: MobileScanner(
        onDetect: (capture) {
          final code = capture.barcodes.isEmpty ? null : capture.barcodes.first;
          final decoded = code?.rawDecodedBytes;
          final bytes = switch (decoded) {
            DecodedBarcodeBytes(:final bytes) => bytes,
            DecodedVisionBarcodeBytes(:final bytes, :final rawBytes) =>
              bytes ?? rawBytes,
            _ => null,
          };
          if (bytes == null || bytes.isEmpty) {
            return;
          }
          Navigator.of(context).pop(bytes);
        },
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(blur: true, radius: 16, padding: padding, child: child);
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return _GlassCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 4, bottom: 4),
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _ErrorNote extends StatelessWidget {
  const _ErrorNote({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final token = controller.errorToken;
    if (token == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: _Notice(
        text: explainToken(
          AppLocalizations.of(context),
          token,
          controller.core.minMasterLength,
        ),
      ),
    );
  }
}

class _HexBlocks extends StatelessWidget {
  const _HexBlocks({required this.groups});

  final String groups;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontFamily: 'KeyvaultMono',
      fontFamilyFallback: const ['KeyvaultSans'],
      letterSpacing: 0.6,
      fontWeight: FontWeight.w600,
    );
    final parts = groups.split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    return SelectionArea(
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [for (final part in parts) Text(part, style: style)],
      ),
    );
  }
}

class _WordChips extends StatelessWidget {
  const _WordChips({required this.words});

  final List<String> words;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = 3;
        const gap = 8.0;
        final width = constraints.maxWidth.isFinite
            ? (constraints.maxWidth - gap * (columns - 1)) / columns
            : 96.0;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final word in words)
              SizedBox(
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    child: Text(
                      word,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      softWrap: true,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LetterAvatar extends StatelessWidget {
  const _LetterAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        letter,
        style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _VerifyBadge extends StatelessWidget {
  const _VerifyBadge({required this.verified});

  final bool verified;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StatusPill(
      label: verified ? l10n.sharingVerified : l10n.sharingNotVerified,
      tone: verified ? StatusTone.ok : StatusTone.warn,
      icon: verified ? Icons.check : Icons.warning_amber_rounded,
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    this.contact,
    this.name,
    this.words = const [],
    this.verified = false,
    this.selected = false,
    this.onTap,
  });

  final ContactSummary? contact;
  final String? name;
  final List<String> words;
  final bool verified;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = contact?.name ?? name ?? '';
    final spoken = contact?.words ?? words;
    final isVerified = contact?.verified ?? verified;
    return Material(
      color: selected
          ? scheme.onSurface.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 4,
            vertical: 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _LetterAvatar(name: label),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.check, color: scheme.onSurface),
                  ],
                  const SizedBox(width: 8),
                  _VerifyBadge(verified: isVerified),
                ],
              ),
              if (spoken.isNotEmpty) ...[
                const SizedBox(height: 8),
                _WordChips(words: spoken),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemChoice extends StatelessWidget {
  const _ItemChoice({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final ItemSummary item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.onSurface.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 4,
            vertical: 10,
          ),
          child: Row(
            children: [
              Icon(_itemIcon(item.category), color: scheme.onSurface),
              const SizedBox(width: 12),
              _LetterAvatar(name: item.title),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (selected) Icon(Icons.check, color: scheme.onSurface),
            ],
          ),
        ),
      ),
    );
  }
}

bool _maskedByUs(String key) {
  return const {
    'password',
    'totp',
    'number',
    'cvv',
    'pin',
    'id_number',
    'body',
  }.contains(key);
}

Future<bool?> _confirmUnverified(BuildContext context, List<String> words) {
  final l10n = AppLocalizations.of(context);
  return kvShowDialog<bool>(
    context: context,
    builder: (context) => GlassDialog(
      title: Text(l10n.sharingNotVerified),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.sharingUnverifiedImport),
          const SizedBox(height: 12),
          _WordChips(words: words),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.sharingAddToVault),
        ),
      ],
    ),
  );
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.field});

  final FieldValue field;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(field.key, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(
            _maskedByUs(field.key) ? '••••••••' : field.value,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: color),
      title: Text(label),
      trailing: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? Icons.chevron_left
            : Icons.chevron_right,
        color: color,
      ),
      onTap: onTap,
    );
  }
}

class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null;
    final foreground = !filled
        ? Theme.of(context).colorScheme.onSurface
        : enabled
        ? (dark ? Colors.black : Colors.white)
        : (dark ? const Color(0xFFBDBDBD) : const Color(0xFF4A4A4A));
    final background = !filled
        ? Colors.transparent
        : enabled
        ? (dark ? const Color(0xFFE8E8E8) : const Color(0xFF1A1A1A))
        : (dark ? const Color(0xFF2A2A2A) : const Color(0xFFE4E4E4));
    final child = IconTheme(
      data: IconThemeData(color: foreground, size: 20),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: foreground),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
      backgroundColor: WidgetStatePropertyAll(background),
      foregroundColor: WidgetStatePropertyAll(foreground),
      overlayColor: WidgetStatePropertyAll(foreground.withValues(alpha: 0.08)),
    );
    return filled
        ? FilledButton(style: style, onPressed: onPressed, child: child)
        : OutlinedButton(style: style, onPressed: onPressed, child: child);
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

Widget _section(BuildContext context, String text) {
  return Padding(
    padding: const EdgeInsetsDirectional.only(top: 20, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

EdgeInsets _pagePad(BuildContext context) {
  final media = MediaQuery.of(context);
  return EdgeInsetsDirectional.fromSTEB(
    16,
    8,
    16,
    16 + media.padding.bottom + media.viewInsets.bottom,
  ).resolve(Directionality.of(context));
}

IconData _itemIcon(String category) {
  return switch (category) {
    'login' => Icons.key,
    'card' => Icons.credit_card,
    'identity' => Icons.badge_outlined,
    'note' => Icons.sticky_note_2_outlined,
    'password' => Icons.password,
    _ => Icons.more_horiz,
  };
}

Future<void> _confirmed(
  BuildContext context,
  VaultController controller,
  Future<void> Function() action,
) async {
  final l10n = AppLocalizations.of(context);
  final ok = await controller.confirmSharing(
    title: kAppName,
    reason: l10n.sharingConfirmBody,
    cancel: l10n.cancel,
    askPassword: (token) {
      if (!context.mounted) {
        return Future<String?>.value();
      }
      return _askPassword(context, controller, token);
    },
  );
  if (!ok) {
    return;
  }
  await action();
}

Future<String?> _askPassword(
  BuildContext context,
  VaultController controller,
  String? token,
) {
  final l10n = AppLocalizations.of(context);
  final message = token == null
      ? null
      : explainToken(l10n, token, controller.core.minMasterLength);
  return kvShowDialog<String>(
    context: context,
    builder: (context) => _PasswordPrompt(
      title: l10n.unlockTitle,
      body: l10n.sharingConfirmBody,
      label: l10n.masterPassword,
      cancel: l10n.cancel,
      confirm: l10n.unlockButton,
      error: message,
    ),
  );
}

class _PasswordPrompt extends StatefulWidget {
  const _PasswordPrompt({
    required this.title,
    required this.body,
    required this.label,
    required this.cancel,
    required this.confirm,
    required this.error,
  });

  final String title;
  final String body;
  final String label;
  final String cancel;
  final String confirm;
  final String? error;

  @override
  State<_PasswordPrompt> createState() => _PasswordPromptState();
}

class _PasswordPromptState extends State<_PasswordPrompt> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _password.text);

  @override
  Widget build(BuildContext context) {
    final error = widget.error;
    return GlassDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.body),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            enableIMEPersonalizedLearning: false,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: widget.label),
            onSubmitted: (_) => _submit(),
          ),
          if (error != null && error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(error),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.cancel),
        ),
        TextButton(onPressed: _submit, child: Text(widget.confirm)),
      ],
    );
  }
}

Future<void> _save(VaultController controller, Uint8List bytes, String name) {
  return controller.runWithAutoLockSuppressed(
    () => FilePicker.saveFile(dialogTitle: name, fileName: name, bytes: bytes),
  );
}
