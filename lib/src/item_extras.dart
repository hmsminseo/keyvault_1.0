import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:material_ui/material_ui.dart';

bool categoryHasExpiry(String category) {
  if (category == 'api') {
    return true;
  }
  return category == 'card' || category == 'identity' || category == 'note';
}

String expiryBadgeLabel(AppLocalizations l10n, ExpiryStatus? status) {
  if (status == null) {
    return '';
  }
  if (status.expired) {
    return l10n.expiredBadge;
  }
  if (status.daysRemaining == 0) {
    return l10n.expiresToday;
  }
  return l10n.expiresInDays(status.daysRemaining);
}

String formatBytesMb(int bytes) {
  final mb = bytes / (1024 * 1024);
  if (mb > 0 && mb < 0.1) {
    return '0.1';
  }
  if (mb >= 10) {
    return mb.toStringAsFixed(0);
  }
  return mb.toStringAsFixed(1);
}

IconData attachmentIcon(String mime) {
  if (mime.startsWith('image/')) {
    return Icons.image_outlined;
  }
  if (mime.startsWith('text/')) {
    return Icons.description_outlined;
  }
  return Icons.attach_file;
}

class TravelModeBanner extends StatelessWidget {
  const TravelModeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
      child: KvBanner(
        text: l10n.travelModeOn,
        tone: StatusTone.info,
        icon: Icons.flight_outlined,
      ),
    );
  }
}

class ExpiryDetailRow extends StatelessWidget {
  const ExpiryDetailRow({
    super.key,
    required this.controller,
    required this.item,
  });

  final VaultController controller;
  final ItemDetail item;

  @override
  Widget build(BuildContext context) {
    final date = item.expiresAt;
    if (date == null || date.isEmpty || !categoryHasExpiry(item.category)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final status = controller.expiryStatusOf(date);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.expiryDate,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(l10n.expiresOn(date)),
                  ],
                ),
              ),
              if (status != null)
                StatusPill(
                  label: expiryBadgeLabel(l10n, status),
                  tone: status.expired ? StatusTone.err : StatusTone.warn,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class TravelSafeSwitch extends StatelessWidget {
  const TravelSafeSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.travelSafe),
      value: value,
      onChanged: onChanged,
    );
  }
}

class AttachmentsCard extends StatelessWidget {
  const AttachmentsCard({
    super.key,
    required this.controller,
    required this.item,
    this.editable = true,
  });

  final VaultController controller;
  final ItemDetail item;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final usage = controller.attachmentUsage;
    return GlassPanel(
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.attachmentsTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  l10n.attachmentUsage(
                    formatBytesMb(usage.usedBytes.toInt()),
                    formatBytesMb(usage.limitBytes.toInt()),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          for (final attachment in item.attachments) ...[
            const Divider(height: 1),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              leading: Icon(attachmentIcon(attachment.mimeType)),
              title: Text(attachment.filename),
              subtitle: Text(
                '${formatBytesMb(attachment.sizeBytes.toInt())} MB · ${attachment.mimeType}',
              ),
              onTap: () => _openViewer(context, attachment),
              trailing: editable
                  ? IconButton(
                      tooltip: l10n.attachmentDelete,
                      onPressed: () => controller.deleteOpenAttachment(
                        attachment.id,
                      ),
                      icon: const Icon(Icons.delete_outline),
                    )
                  : null,
            ),
          ],
          if (editable)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _attach(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.attachFile),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _attach(BuildContext context) async {
    final picked = await controller.runWithAutoLockSuppressed(
      FilePicker.pickFile,
    );
    if (picked == null) {
      return;
    }
    final bytes = await picked.readAsBytes();
    await controller.attachToOpenItem(picked.name, bytes);
  }

  Future<void> _openViewer(
    BuildContext context,
    AttachmentInfo attachment,
  ) async {
    final bytes = controller.readOpenAttachment(attachment.id);
    if (bytes == null || !context.mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AttachmentViewerPage(
          attachment: attachment,
          bytes: bytes,
        ),
      ),
    );
  }
}

class AttachmentViewerPage extends StatefulWidget {
  const AttachmentViewerPage({
    super.key,
    required this.attachment,
    required this.bytes,
  });

  final AttachmentInfo attachment;
  final Uint8List bytes;

  @override
  State<AttachmentViewerPage> createState() => _AttachmentViewerPageState();
}

class _AttachmentViewerPageState extends State<AttachmentViewerPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mime = widget.attachment.mimeType;
    Widget body;
    if (mime.startsWith('image/')) {
      body = InteractiveViewer(
        child: Center(child: Image.memory(widget.bytes)),
      );
    } else if (mime.startsWith('text/')) {
      body = SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Text(utf8.decode(widget.bytes, allowMalformed: true)),
      );
    } else {
      body = Center(child: Text(widget.attachment.filename));
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.attachmentViewer)),
      body: body,
    );
  }
}

class ExpiryEditor extends StatelessWidget {
  const ExpiryEditor({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: l10n.expiryDate,
        hintText: l10n.expiryDateHint,
        suffixIcon: IconButton(
          tooltip: l10n.clearExpiry,
          onPressed: () {
            controller.clear();
            onChanged();
          },
          icon: const Icon(Icons.clear),
        ),
      ),
      onChanged: (_) => onChanged(),
    );
  }
}
