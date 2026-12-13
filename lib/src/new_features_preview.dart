import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:material_ui/material_ui.dart';

class ImportPreview extends StatelessWidget {
  const ImportPreview({super.key, required this.warn});

  /// Dark screen: the warning to delete the plaintext export.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.importPreviewTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          if (warn)
            GlassPanel(
              radius: 20,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.importDeleteExport,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.importDeleteExportBody),
                ],
              ),
            )
          else
            GlassPanel(
              radius: 20,
              fill: light ? const Color(0xF7FFFFFF) : null,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _Count(label: l10n.importAdded, count: '12'),
                  _Count(label: l10n.importUpdated, count: '3'),
                  _Count(label: l10n.importSkipped, count: '2'),
                  const Divider(),
                  const _MapRow(source: 'url', dest: 'Website or app'),
                  const _MapRow(source: 'username', dest: 'Username'),
                  const _MapRow(source: 'password', dest: 'Password'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class HistoryPreview extends StatelessWidget {
  const HistoryPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.historyPrevious)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          _HistoryRow(when: '12 Dec 2026', action: l10n.restoreButton),
          const SizedBox(height: 12),
          _HistoryRow(when: '3 Nov 2026', action: l10n.restoreButton),
        ],
      ),
    );
  }
}

class AttachmentsPreview extends StatelessWidget {
  const AttachmentsPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.attachmentsTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          GlassPanel(
            radius: 18,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.image_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text('card-front.jpg')),
                Text('1.2 MB'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.attachCaps),
        ],
      ),
    );
  }
}

class ExpiryPreview extends StatelessWidget {
  const ExpiryPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.categoryCard)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          Text(
            l10n.expiryReminder,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          GlassPanel(
            radius: 18,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.notifications_none),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.expiryGeneric)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TravelPreview extends StatelessWidget {
  const TravelPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.travelMode)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.travelMode),
            subtitle: Text(l10n.travelSafe),
            value: true,
            onChanged: (_) {},
          ),
          const SizedBox(height: 8),
          Text(l10n.travelHonest),
        ],
      ),
    );
  }
}

class EmergencyPreview extends StatelessWidget {
  const EmergencyPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.emergencyKit)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 24),
        children: [
          GlassPanel(
            radius: 20,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keyvault',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.emergencyWritePassword),
                const SizedBox(height: 12),
                Container(
                  height: 36,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.emergencyFolder),
              ],
            ),
          ),
        ],
      ),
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

class _MapRow extends StatelessWidget {
  const _MapRow({required this.source, required this.dest});

  final String source;
  final String dest;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(child: Text(source)),
          const Icon(Icons.arrow_forward, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(dest)),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.when, required this.action});

  final String when;
  final String action;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(when)),
          TextButton(onPressed: () {}, child: Text(action)),
        ],
      ),
    );
  }
}
