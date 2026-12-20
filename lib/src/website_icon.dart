import 'dart:typed_data';

import 'package:keyvault/src/kv_tokens.dart';
import 'package:keyvault/src/list_index.dart';
import 'package:material_ui/material_ui.dart';

Color badgeColor(String category) {
  return switch (category) {
    'login' => KvColors.badgeLogin,
    'card' => KvColors.badgeCard,
    'identity' => KvColors.badgeIdentity,
    'note' => KvColors.badgeNote,
    'password' => KvColors.badgePassword,
    _ => KvColors.badgeOther,
  };
}

/// Deduplicates in-flight icon lookups per host and never blocks a list row.
class WebsiteIconLoader {
  WebsiteIconLoader({
    required this.hostOf,
    required this.fetch,
    required this.enabled,
    required this.cacheDir,
  });

  final String? Function(String url) hostOf;
  final Future<Uint8List?> Function({
    required String url,
    required String cacheDir,
    required bool allowNetwork,
  })
  fetch;
  final bool Function() enabled;
  final String Function() cacheDir;

  final Map<String, Uint8List?> _memory = {};
  final Map<String, Future<Uint8List?>> _inflight = {};

  void clearMemory() {
    _memory.clear();
    _inflight.clear();
  }

  Future<Uint8List?> load(String url) {
    if (!enabled()) {
      return Future<Uint8List?>.value();
    }
    final host = hostOf(url);
    if (host == null || host.isEmpty) {
      return Future<Uint8List?>.value();
    }
    if (_memory.containsKey(host)) {
      return Future<Uint8List?>.value(_memory[host]);
    }
    return _inflight.putIfAbsent(host, () async {
      try {
        final bytes = await fetch(
          url: url,
          cacheDir: cacheDir(),
          allowNetwork: enabled(),
        );
        _memory[host] = bytes;
        return bytes;
      } catch (_) {
        _memory[host] = null;
        return null;
      } finally {
        _inflight.remove(host);
      }
    });
  }
}

/// Rounded-square badge. Shows a cached website icon when one is ready,
/// otherwise the existing letter monogram.
class ItemBadge extends StatefulWidget {
  const ItemBadge({
    super.key,
    required this.title,
    required this.category,
    required this.enabled,
    required this.load,
    this.url = '',
    this.epoch = 0,
  });

  final String title;
  final String category;
  final String url;
  final bool enabled;
  final int epoch;
  final Future<Uint8List?> Function(String url) load;

  @override
  State<ItemBadge> createState() => _ItemBadgeState();
}

class _ItemBadgeState extends State<ItemBadge> {
  Uint8List? _bytes;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ItemBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.epoch != widget.epoch) {
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    if (!widget.enabled || widget.url.isEmpty) {
      if (_bytes != null && mounted) {
        setState(() => _bytes = null);
      }
      return;
    }
    final bytes = await widget.load(widget.url);
    if (!mounted || generation != _generation) {
      return;
    }
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final letter = widget.title.isEmpty ? '?' : listGroupHeader(widget.title);
    final bytes = _bytes;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: badgeColor(widget.category),
        borderRadius: BorderRadius.circular(10),
      ),
      child: bytes == null
          ? Text(
              letter,
              key: const Key('item-badge-letter'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            )
          : Image.memory(
              bytes,
              key: const Key('item-badge-icon'),
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Text(
                letter,
                key: const Key('item-badge-letter'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
    );
  }
}

/// 32×32 PNG used by widget tests and screenshot fakes.
final Uint8List kTestIconPng = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x20,
  0x00,
  0x00,
  0x00,
  0x20,
  0x08,
  0x02,
  0x00,
  0x00,
  0x00,
  0xFC,
  0x18,
  0xED,
  0xA3,
  0x00,
  0x00,
  0x00,
  0x7F,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0xDA,
  0xED,
  0x96,
  0x3B,
  0x0E,
  0xC0,
  0x20,
  0x0C,
  0x43,
  0x73,
  0x08,
  0x4E,
  0xDC,
  0xB9,
  0x77,
  0x0E,
  0x52,
  0x47,
  0x04,
  0xC1,
  0x06,
  0xC5,
  0x43,
  0x15,
  0x8B,
  0x85,
  0x4F,
  0x78,
  0x08,
  0xC8,
  0xC7,
  0xDA,
  0xFB,
  0xE0,
  0xCD,
  0x3F,
  0x51,
  0x26,
  0x56,
  0x80,
  0x7B,
  0x80,
  0x87,
  0xBA,
  0x02,
  0x38,
  0xAC,
  0x13,
  0x80,
  0x93,
  0xE2,
  0x00,
  0x2B,
  0xE3,
  0x69,
  0x37,
  0x66,
  0x58,
  0xBC,
  0x3B,
  0xF2,
  0xC8,
  0x31,
  0xC3,
  0xA8,
  0xD5,
  0xF1,
  0xF8,
  0x74,
  0x76,
  0x09,
  0x60,
  0xBF,
  0x29,
  0x04,
  0xD8,
  0x5E,
  0x28,
  0x02,
  0x18,
  0x16,
  0x18,
  0x7E,
  0xFC,
  0xAD,
  0xA3,
  0xFD,
  0x15,
  0xE0,
  0xC9,
  0xCA,
  0x07,
  0xD4,
  0x23,
  0x9F,
  0x01,
  0xB2,
  0x1C,
  0x2D,
  0x3D,
  0x54,
  0x28,
  0x82,
  0x5D,
  0x7A,
  0xB8,
  0x56,
  0x24,
  0x1C,
  0x45,
  0xCA,
  0x54,
  0x24,
  0x7D,
  0x45,
  0xD9,
  0x52,
  0xA5,
  0xA3,
  0x06,
  0xD0,
  0x01,
  0x5F,
  0x56,
  0xC3,
  0xD7,
  0x9C,
  0x00,
  0xDF,
  0xED,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);
