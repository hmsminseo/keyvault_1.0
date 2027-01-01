import 'package:flutter/services.dart';
import 'package:keyvault/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const deviceChannel = MethodChannel('app.keyvault/device');

/// Release signing certificate SHA-256. This is the public certificate
/// hash, not a key. A build signed with anything else shows a warning.
const expectedReleaseCertSha256 =
    '21:05:4E:AB:1B:E2:A2:E0:9F:85:01:6E:1F:29:87:09:68:6A:48:54:B2:44:BB:6A:5A:13:4E:A1:4D:EE:C8:B7';

class AttemptSample {
  const AttemptSample({
    required this.wallMs,
    required this.elapsedMs,
    required this.bootCount,
  });

  final int wallMs;
  final BigInt elapsedMs;
  final int bootCount;

  static Future<AttemptSample> now() async {
    final wall = DateTime.now().millisecondsSinceEpoch;
    try {
      final raw = await deviceChannel.invokeMapMethod<String, Object>('clock');
      final elapsed =
          BigInt.tryParse('${raw?['elapsedMs'] ?? 0}') ?? BigInt.zero;
      final boot = raw?['bootCount'];
      return AttemptSample(
        wallMs: wall,
        elapsedMs: elapsed,
        bootCount: boot is int ? boot : int.tryParse('$boot') ?? 0,
      );
    } catch (_) {
      return AttemptSample(wallMs: wall, elapsedMs: BigInt.zero, bootCount: 0);
    }
  }
}

class DeviceIntegrity {
  const DeviceIntegrity({required this.certMismatch, required this.rootSigns});

  final bool certMismatch;
  final List<String> rootSigns;

  bool get warn => certMismatch || rootSigns.isNotEmpty;

  static Future<DeviceIntegrity?> read() async {
    try {
      final raw = await deviceChannel.invokeMapMethod<String, Object>(
        'integrity',
      );
      if (raw == null) {
        return null;
      }
      final cert = '${raw['cert'] ?? ''}'.replaceAll(' ', '').toUpperCase();
      final expected = expectedReleaseCertSha256
          .replaceAll(' ', '')
          .toUpperCase();
      final roots = raw['root'];
      return DeviceIntegrity(
        certMismatch: cert.isNotEmpty && cert != expected,
        rootSigns: [if (roots is List) ...roots.map((item) => '$item')],
      );
    } catch (_) {
      return null;
    }
  }
}

Future<String> keystoreLevel() async {
  try {
    final level = await deviceChannel.invokeMethod<String>('keystore');
    return switch (level) {
      'strongbox' || 'tee' || 'unknown' => level!,
      _ => 'unknown',
    };
  } catch (_) {
    return 'unknown';
  }
}

/// Dismissible notice. It never blocks the vault.
class TamperBanner extends StatefulWidget {
  const TamperBanner({super.key});

  @override
  State<TamperBanner> createState() => _TamperBannerState();
}

class _TamperBannerState extends State<TamperBanner> {
  DeviceIntegrity? _status;
  var _dismissed = false;

  @override
  void initState() {
    super.initState();
    DeviceIntegrity.read().then((status) {
      if (mounted) {
        setState(() => _status = status);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (_dismissed || status == null || !status.warn) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xFF3D1F1F) : const Color(0xFFFFE8E6);
    final foreground = dark ? Colors.white : const Color(0xFF1A1A1A);
    return SafeArea(
      bottom: false,
      child: Material(
        color: background,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.tamperTitle,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (status.certMismatch) ...[
                const SizedBox(height: 4),
                Text(l10n.tamperCert, style: TextStyle(color: foreground)),
              ],
              if (status.rootSigns.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(l10n.tamperRoot, style: TextStyle(color: foreground)),
              ],
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(() => _dismissed = true),
                  child: Text(
                    l10n.tamperDismiss,
                    style: TextStyle(color: foreground),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class KeystoreLine extends StatefulWidget {
  const KeystoreLine({super.key});

  @override
  State<KeystoreLine> createState() => _KeystoreLineState();
}

class _KeystoreLineState extends State<KeystoreLine> {
  String _level = 'unknown';

  @override
  void initState() {
    super.initState();
    keystoreLevel().then((level) {
      if (mounted) {
        setState(() => _level = level);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = switch (_level) {
      'strongbox' => l10n.keystoreStrongbox,
      'tee' => l10n.keystoreTee,
      _ => l10n.keystoreUnknown,
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(l10n.keystoreTitle),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(value), Text(l10n.keystoreHelp)],
      ),
      isThreeLine: true,
    );
  }
}
