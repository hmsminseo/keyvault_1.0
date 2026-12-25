import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:keyvault/src/glass.dart';
import 'package:keyvault/src/kv_motion.dart';
import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/kv_widgets.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/sharing_pages.dart';
import 'package:keyvault/src/vault_controller.dart';
import 'package:keyvault/src/vault_pages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class RecentlyDeletedPage extends StatelessWidget {
  const RecentlyDeletedPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = controller.trashItems;
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            title: l10n.recentlyDeletedHelpTitle,
            body: l10n.recentlyDeletedHelpBody,
          ),
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const KvEmptyFloat(child: Icon(Icons.delete_outline, size: 40)),
                const SizedBox(height: 12),
                Text(l10n.recentlyDeletedEmpty),
              ],
            ),
          )
        else ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('empty-trash'),
              onPressed: () => _confirmEmpty(context),
              child: Text(l10n.emptyTrash),
            ),
          ),
          for (final row in rows) ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    row.title.isEmpty
                        ? categoryLabel(l10n, row.category)
                        : row.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${categoryLabel(l10n, row.category)} · ${l10n.daysRemaining(row.daysRemaining)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        key: Key('restore-${row.id}'),
                        onPressed: () => controller.restoreTrashItem(row.id),
                        child: Text(l10n.restoreItem),
                      ),
                      TextButton(
                        key: Key('purge-${row.id}'),
                        onPressed: () => _confirmPurge(context, row.id),
                        child: Text(
                          l10n.deletePermanently,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  Future<void> _confirmEmpty(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.emptyTrash),
        content: Text(l10n.emptyTrashConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.emptyTrash),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.emptyTrash();
    }
  }

  Future<void> _confirmPurge(BuildContext context, String id) async {
    final l10n = AppLocalizations.of(context);
    final ok = await kvShowDialog<bool>(
      context: context,
      builder: (context) => GlassDialog(
        title: Text(l10n.deletePermanently),
        content: Text(l10n.deletePermanentlyConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deletePermanently),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.purgeTrashItem(id);
    }
  }
}

class DuplicateFinderPage extends StatelessWidget {
  const DuplicateFinderPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = controller.duplicateGroups;
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            title: l10n.duplicatesHelpTitle,
            body: l10n.duplicatesHelpBody,
          ),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const KvEmptyFloat(
                  child: Icon(Icons.copy_all_outlined, size: 40),
                ),
                const SizedBox(height: 12),
                Text(l10n.duplicatesEmpty),
              ],
            ),
          )
        else
          for (final group in groups) ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.duplicateGroupSubtitle(group.host, group.username),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final item in group.items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.title),
                      subtitle: Text(item.subtitle),
                      trailing: TextButton(
                        onPressed: () => controller.trashDuplicate(item.id),
                        child: Text(l10n.moveToTrash),
                      ),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton(
                      key: Key('merge-${group.key}'),
                      onPressed: () => controller.mergeDuplicateGroup(group),
                      child: Text(l10n.mergeDuplicates),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class ConflictReviewPage extends StatelessWidget {
  const ConflictReviewPage({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final conflicts = controller.syncConflicts;
    return ListView(
      padding: barClearance(
        context,
        const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 24),
      ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KvHelpButton(
            title: l10n.syncConflictsHelpTitle,
            body: l10n.syncConflictsHelpBody,
          ),
        ),
        if (conflicts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const KvEmptyFloat(
                  child: Icon(Icons.sync_problem_outlined, size: 40),
                ),
                const SizedBox(height: 12),
                Text(l10n.conflictReviewEmpty),
              ],
            ),
          )
        else
          for (final conflict in conflicts) ...[
            GlassPanel(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    conflict.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Table(
                    columnWidths: const {
                      0: FlexColumnWidth(1.1),
                      1: FlexColumnWidth(1.4),
                      2: FlexColumnWidth(1.4),
                    },
                    children: [
                      TableRow(
                        children: [
                          Text(
                            l10n.conflictField,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Text(
                            l10n.thisDevice,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          Text(
                            l10n.syncedVersion,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                      for (final field in conflict.fields)
                        if (field.localValue.isNotEmpty ||
                            field.remoteValue.isNotEmpty)
                          TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(fieldLabel(l10n, field.key)),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  field.sensitive && field.localValue.isNotEmpty
                                      ? '••••••••'
                                      : field.localValue,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  field.sensitive &&
                                          field.remoteValue.isNotEmpty
                                      ? '••••••••'
                                      : field.remoteValue,
                                ),
                              ),
                            ],
                          ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        key: Key('keep-local-${conflict.id}'),
                        onPressed: () =>
                            controller.resolveConflict(conflict.id, 'local'),
                        child: Text(l10n.keepThisDevice),
                      ),
                      FilledButton.tonal(
                        key: Key('keep-remote-${conflict.id}'),
                        onPressed: () =>
                            controller.resolveConflict(conflict.id, 'remote'),
                        child: Text(l10n.keepSyncedVersion),
                      ),
                      TextButton(
                        key: Key('keep-both-${conflict.id}'),
                        onPressed: () =>
                            controller.resolveConflict(conflict.id, 'both'),
                        child: Text(l10n.keepBoth),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

Future<void> showWifiQrDialog(
  BuildContext context,
  VaultController controller,
) async {
  final l10n = AppLocalizations.of(context);
  final item = controller.readOpenItem(includeSecrets: true);
  if (item == null || item.category != 'wifi') {
    return;
  }
  controller.enforceSecureScreen();
  QrView? qr;
  try {
    qr = controller.wifiQr(item.id);
  } catch (_) {
    qr = null;
  }
  if (!context.mounted) {
    controller.restoreSecureScreen();
    return;
  }
  final ssid = fieldValue(item, 'ssid');
  await kvShowDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) {
      return Center(
        child: Material(
          color: const Color(0xFFFFFFFF),
          surfaceTintColor: const Color(0xFFFFFFFF),
          shadowColor: Colors.transparent,
          elevation: 0,
          type: MaterialType.canvas,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ssid,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (qr != null)
                    QrMark(size: qr.size, dark: qr.dark)
                  else
                    Text(
                      l10n.totpQrInvalid,
                      style: const TextStyle(color: Colors.black),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.wifiQrCaption(ssid),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        l10n.done,
                        style: const TextStyle(color: Colors.black),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  controller.restoreSecureScreen();
}

Future<OtpAuthView?> scanTotpQr(
  BuildContext context,
  VaultController controller,
) async {
  final l10n = AppLocalizations.of(context);
  controller.enforceSecureScreen();
  String? raw;
  try {
    raw = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const TotpScanPage()));
  } catch (_) {
    raw = null;
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.totpScanUnavailable)));
    }
  }
  controller.restoreSecureScreen();
  if (raw == null || raw.isEmpty) {
    return null;
  }
  try {
    return controller.parseOtpauth(raw);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.totpQrInvalid)));
    }
    return null;
  }
}

class TotpScanPage extends StatefulWidget {
  const TotpScanPage({super.key});

  @override
  State<TotpScanPage> createState() => _TotpScanPageState();
}

class _TotpScanPageState extends State<TotpScanPage> {
  late final MobileScannerController _controller;
  var _handled = false;
  var _detected = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
      autoStart: true,
    );
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) {
      return;
    }
    String? text;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        text = value;
        break;
      }
    }
    if (text == null) {
      return;
    }
    _handled = true;
    try {
      await _controller.stop();
    } catch (_) {}
    if (!mounted) {
      return;
    }
    setState(() => _detected = true);
    final reduce = kvReduceMotion(context);
    if (!reduce) {
      await Future<void>.delayed(KvMotion.qrLock);
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.32),
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(l10n.scanQrCode),
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final torchOn = state.torchState == TorchState.on;
              return IconButton(
                key: const Key('qr-scan-torch'),
                tooltip: l10n.toggleFlashlight,
                onPressed: state.torchState == TorchState.unavailable
                    ? null
                    : () => _controller.toggleTorch(),
                icon: Icon(torchOn ? Icons.flash_on : Icons.flash_off),
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = constraints.biggest;
          final scanWindow = qrScanWindowFor(layout);
          return MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            scanWindow: scanWindow,
            overlayBuilder: (context, _) {
              return QrScanOverlay(
                scanWindow: scanWindow,
                hint: l10n.totpScanHint,
                detected: _detected,
              );
            },
            errorBuilder: (context, error) {
              final denied =
                  error.errorCode == MobileScannerErrorCode.permissionDenied;
              final message = denied
                  ? l10n.totpScanPermissionDenied
                  : '${l10n.totpScanUnavailable} (${error.errorCode.name})';
              return ColoredBox(
                color: Colors.black,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(l10n.back),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Centered square scan window, slightly above vertical center so the hint
/// can sit underneath the cutout.
Rect qrScanWindowFor(Size size) {
  final side = (size.shortestSide * 0.68).clamp(220.0, 290.0);
  final center = Offset(size.width / 2, size.height * 0.44);
  return Rect.fromCenter(center: center, width: side, height: side);
}

/// Dark scrim with a rounded cutout, corner brackets, and a hint under the frame.
class QrScanOverlay extends StatefulWidget {
  const QrScanOverlay({
    super.key,
    required this.scanWindow,
    required this.hint,
    this.animate = true,
    this.detected = false,
    this.beamProgress,
  });

  final Rect scanWindow;
  final String hint;

  /// When false, the beam and brackets stay still for widget tests.
  final bool animate;
  final bool detected;

  /// Optional frozen beam position in 0–1, used by preview captures.
  final double? beamProgress;

  @override
  State<QrScanOverlay> createState() => _QrScanOverlayState();
}

class _QrScanOverlayState extends State<QrScanOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: KvMotion.qrSweep,
  );
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: KvMotion.qrBreath,
  );
  late final AnimationController _lock = AnimationController(
    vsync: this,
    duration: KvMotion.qrLock,
  );

  @override
  void initState() {
    super.initState();
    if (widget.detected) {
      _lock.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant QrScanOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.detected && !oldWidget.detected) {
      _sweep.stop();
      _breath.stop();
      if (kvReduceMotion(context) || !widget.animate) {
        _lock.value = 1;
      } else {
        _lock.forward(from: 0);
      }
    } else if (!widget.detected && oldWidget.detected) {
      _lock.value = 0;
      _syncMotion();
    } else {
      _syncMotion();
    }
  }

  void _syncMotion() {
    final reduce = kvReduceMotion(context);
    final live = widget.animate && !reduce && !widget.detected;
    if (live) {
      if (!_sweep.isAnimating) {
        _sweep.repeat(reverse: true);
      }
      if (!_breath.isAnimating) {
        _breath.repeat(reverse: true);
      }
    } else {
      _sweep.stop();
      _breath.stop();
      if (widget.beamProgress != null) {
        _sweep.value = widget.beamProgress!.clamp(0.0, 1.0);
      } else if (!widget.animate) {
        _sweep.value = 0.42;
        _breath.value = 0.55;
      }
      if (reduce) {
        _breath.value = 0;
      }
    }
    if (widget.detected && (reduce || !widget.animate)) {
      _lock.value = 1;
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _breath.dispose();
    _lock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        key: const Key('qr-scan-overlay'),
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_sweep, _breath, _lock]),
            builder: (context, _) {
              return CustomPaint(
                painter: QrScanOverlayPainter(
                  scanWindow: widget.scanWindow,
                  beam: widget.beamProgress ?? _sweep.value,
                  breath: _breath.value,
                  lock: widget.detected ? _lock.value : 0,
                  detected: widget.detected,
                  showBeam: !widget.detected,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            top: widget.scanWindow.bottom + 16,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Text(
                    widget.hint,
                    key: const Key('qr-scan-hint'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QrScanOverlayPainter extends CustomPainter {
  const QrScanOverlayPainter({
    required this.scanWindow,
    this.beam = 0.42,
    this.breath = 0,
    this.lock = 0,
    this.detected = false,
    this.showBeam = true,
  });

  final Rect scanWindow;
  final double beam;
  final double breath;
  final double lock;
  final bool detected;
  final bool showBeam;

  static const double radius = 24;
  static const double arm = 28;
  static const double stroke = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    final cutout = RRect.fromRectAndRadius(
      scanWindow,
      const Radius.circular(radius),
    );
    final scrim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(cutout);
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawRRect(
      cutout,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    if (showBeam) {
      canvas.save();
      canvas.clipRRect(cutout);
      final y = scanWindow.top + 10 + (scanWindow.height - 20) * beam;
      final trail = Rect.fromLTRB(
        scanWindow.left + 8,
        y - 28,
        scanWindow.right - 8,
        y + 6,
      );
      canvas.drawRect(
        trail,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0x007CFFB2),
              const Color(0x557CFFB2),
              const Color(0xCCE8FFF2),
            ],
          ).createShader(trail),
      );
      canvas.drawLine(
        Offset(scanWindow.left + 10, y),
        Offset(scanWindow.right - 10, y),
        Paint()
          ..color = const Color(0xF2FFFFFF)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
      );
      canvas.drawLine(
        Offset(scanWindow.left + 10, y),
        Offset(scanWindow.right - 10, y),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    final lockT = detected ? lock.clamp(0.0, 1.0) : 0.0;
    final glow = detected ? 0.0 : (0.25 + 0.55 * breath);
    final color = Color.lerp(Colors.white, const Color(0xFF3DDC84), lockT)!;
    final scale = detected
        ? (0.96 + 0.04 * (1 - (lockT - 0.55).abs() * 1.4).clamp(0.0, 1.0))
        : 1.0;
    canvas.save();
    canvas.translate(scanWindow.center.dx, scanWindow.center.dy);
    canvas.scale(scale);
    canvas.translate(-scanWindow.center.dx, -scanWindow.center.dy);

    if (glow > 0) {
      final glowPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.18 + 0.22 * glow)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 5
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      _drawCorners(canvas, glowPaint);
    }
    if (lockT > 0) {
      final flash = Paint()
        ..color = const Color(0xFF3DDC84).withValues(alpha: 0.28 + 0.4 * lockT)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 6
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      _drawCorners(canvas, flash);
    }

    final bracket = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    _drawCorners(canvas, bracket);
    canvas.restore();
  }

  void _drawCorners(Canvas canvas, Paint paint) {
    _drawCorner(canvas, paint, scanWindow.topLeft, 1, 1);
    _drawCorner(canvas, paint, scanWindow.topRight, -1, 1);
    _drawCorner(canvas, paint, scanWindow.bottomLeft, 1, -1);
    _drawCorner(canvas, paint, scanWindow.bottomRight, -1, -1);
  }

  void _drawCorner(
    Canvas canvas,
    Paint paint,
    Offset corner,
    double dx,
    double dy,
  ) {
    final path = Path()
      ..moveTo(corner.dx, corner.dy + dy * arm)
      ..lineTo(corner.dx, corner.dy + dy * radius)
      ..quadraticBezierTo(
        corner.dx,
        corner.dy,
        corner.dx + dx * radius,
        corner.dy,
      )
      ..lineTo(corner.dx + dx * arm, corner.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(QrScanOverlayPainter oldDelegate) {
    return oldDelegate.scanWindow != scanWindow ||
        oldDelegate.beam != beam ||
        oldDelegate.breath != breath ||
        oldDelegate.lock != lock ||
        oldDelegate.detected != detected ||
        oldDelegate.showBeam != showBeam;
  }
}

/// Camera-free preview of the scan overlay, used by widget tests and screenshots.
class QrScanPreview extends StatelessWidget {
  const QrScanPreview({
    super.key,
    required this.title,
    required this.hint,
    required this.torchTooltip,
    this.animate = true,
    this.detected = false,
    this.beamProgress,
  });

  final String title;
  final String hint;
  final String torchTooltip;
  final bool animate;
  final bool detected;
  final double? beamProgress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.32),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(title),
        actions: [
          IconButton(
            key: const Key('qr-scan-torch'),
            tooltip: torchTooltip,
            onPressed: () {},
            icon: const Icon(Icons.flash_off),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final window = qrScanWindowFor(constraints.biggest);
          return Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF3A404C),
                      Color(0xFF232833),
                      Color(0xFF2C313C),
                    ],
                  ),
                ),
              ),
              QrScanOverlay(
                scanWindow: window,
                hint: hint,
                animate: animate,
                detected: detected,
                beamProgress: beamProgress,
              ),
            ],
          );
        },
      ),
    );
  }
}

bool get totpScanSupported {
  if (kIsWeb) {
    return false;
  }
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}
