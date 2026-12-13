import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/theme.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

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
    return ColoredBox(
      color: Colors.white,
      child: CustomPaint(
        size: const Size.square(220),
        painter: _QrPainter(size, dark),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          l10n.sharingMineTitle,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        if (card != null) ...[
          Center(
            child: Semantics(
              label: l10n.sharingMineTitle,
              child: QrMark(size: card.qrSize, dark: card.qrDark),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.sharingFingerprint,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          SelectableText(card.hexGroups),
          const SizedBox(height: 12),
          Text(
            l10n.sharingWords,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          SelectableText(card.words.join('  ')),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () =>
                _save(context, card.card, 'keyvault-sharing-key.kvpk'),
            child: Text(l10n.sharingExport),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          l10n.sharingContacts,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final contact in controller.sharingContacts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(contact.name),
            subtitle: Text(contact.words.join('  ')),
            trailing: Text(
              contact.verified ? l10n.sharingVerified : l10n.sharingNotVerified,
            ),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.sharingAddContact),
          onTap: () => controller.showSharing(SharingPane.add),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.sharingShareItem),
          onTap: () => controller.showSharing(SharingPane.share),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.sharingImportItem),
          onTap: () => controller.showSharing(SharingPane.import),
        ),
        if (controller.errorToken != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              explainToken(
                l10n,
                controller.errorToken,
                controller.core.minMasterLength,
              ),
            ),
          ),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          l10n.sharingAddContact,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          decoration: InputDecoration(labelText: l10n.sharingName),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => _scan(context),
          child: Text(l10n.sharingScan),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _open(context),
          child: Text(l10n.sharingImportFile),
        ),
        if (shown != null) ...[
          const SizedBox(height: 16),
          Text(l10n.sharingCompare),
          const SizedBox(height: 8),
          SelectableText(shown.hexGroups),
          const SizedBox(height: 8),
          SelectableText(shown.words.join('  ')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: shown.verified
                ? null
                : () => controller.verifySharingContact(shown.id),
            child: Text(l10n.sharingMarkVerified),
          ),
        ],
        if (staged != null && match == null) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _name.text.trim().isEmpty
                ? null
                : () => controller.addSharingContact(_name.text),
            child: Text(l10n.sharingAddContact),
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
      widget.controller.stageSharingCard(bytes);
    }
  }

  Future<void> _open(BuildContext context) async {
    final picked = await FilePicker.pickFile();
    if (picked == null) {
      return;
    }
    final bytes = await picked.readAsBytes();
    widget.controller.stageSharingCard(bytes);
  }
}

class _ShareItem extends StatelessWidget {
  const _ShareItem({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final contact = controller.sharingContacts
        .where((row) => row.id == controller.shareContactId)
        .firstOrNull;
    final packaged = controller.sharePackage;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          l10n.sharingShareItem,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(l10n.sharingCopyWarning),
        const SizedBox(height: 12),
        for (final item in controller.items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.title),
            selected: item.id == controller.shareItemId,
            onTap: () => controller.chooseShareItem(item.id),
          ),
        for (final row in controller.sharingContacts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(row.name),
            trailing: Text(
              row.verified ? l10n.sharingVerified : l10n.sharingNotVerified,
            ),
            selected: row.id == controller.shareContactId,
            onTap: () => controller.chooseShareContact(row.id),
          ),
        if (contact != null && !contact.verified)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.sharingUnverifiedWarning),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.sharingOmitTotp),
          value: controller.omitTotp,
          onChanged: controller.setOmitTotp,
        ),
        FilledButton(
          onPressed:
              controller.shareItemId == null ||
                  controller.shareContactId == null
              ? null
              : controller.sealShare,
          child: Text(l10n.sharingShareItem),
        ),
        if (packaged != null) ...[
          const SizedBox(height: 16),
          if (packaged.qrSize == 0)
            Text(l10n.sharingTooBig)
          else
            Center(
              child: QrMark(size: packaged.qrSize, dark: packaged.qrDark),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () =>
                _save(context, packaged.bytes, 'keyvault-share.kvshare'),
            child: Text(l10n.sharingSaveFile),
          ),
        ],
      ],
    );
  }
}

class _ImportItem extends StatelessWidget {
  const _ImportItem({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preview = controller.sharePreview;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          l10n.sharingImportItem,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => _scan(context),
          child: Text(l10n.sharingScan),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => _open(context),
          child: Text(l10n.sharingImportFile),
        ),
        if (preview != null) ...[
          const SizedBox(height: 16),
          Text(
            l10n.sharingSender,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            preview.senderName.isEmpty
                ? l10n.sharingUnknownSender
                : preview.senderName,
          ),
          Text(
            preview.verified ? l10n.sharingVerified : l10n.sharingNotVerified,
          ),
          const SizedBox(height: 8),
          SelectableText(preview.hexGroups),
          SelectableText(preview.words.join('  ')),
          const SizedBox(height: 12),
          for (final field in preview.fields)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(field.key),
              subtitle: Text(field.sensitive ? '••••••••' : field.value),
            ),
          if (preview.alreadyImported)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(l10n.sharingAlreadyImported),
            )
          else
            FilledButton(
              onPressed: controller.stagedCard == null
                  ? null
                  : () => controller.importShare(controller.stagedCard!),
              child: Text(l10n.sharingAddToVault),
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
      controller.stageSharingCard(bytes);
      controller.previewShare(bytes);
    }
  }

  Future<void> _open(BuildContext context) async {
    final picked = await FilePicker.pickFile();
    if (picked == null) {
      return;
    }
    final bytes = await picked.readAsBytes();
    controller.stageSharingCard(bytes);
    controller.previewShare(bytes);
  }
}

class _QrScanPage extends StatelessWidget {
  const _QrScanPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: MobileScanner(
        onDetect: (capture) {
          final code = capture.barcodes.isEmpty ? null : capture.barcodes.first;
          final bytes = code?.rawBytes;
          if (bytes == null || bytes.isEmpty) {
            return;
          }
          Navigator.of(context).pop(bytes);
        },
      ),
    );
  }
}

Future<void> _save(BuildContext context, Uint8List bytes, String name) async {
  final tmp = File('${Directory.systemTemp.path}/$name');
  await tmp.writeAsBytes(bytes, flush: true);
  await FilePicker.saveFile(dialogTitle: name, fileName: name, bytes: bytes);
  if (tmp.existsSync()) {
    await tmp.delete();
  }
}
