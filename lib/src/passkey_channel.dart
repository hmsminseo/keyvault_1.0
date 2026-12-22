import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const passkeyChannel = MethodChannel('app.keyvault/passkeys');

/// Host OS family for passkey settings. Uses [kIsWeb] so Web never imports
/// `dart:io`.
enum PasskeyHost { android, apple, desktop }

PasskeyHost passkeyHost() {
  if (kIsWeb) {
    return PasskeyHost.desktop;
  }
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => PasskeyHost.android,
    TargetPlatform.iOS || TargetPlatform.macOS => PasskeyHost.apple,
    _ => PasskeyHost.desktop,
  };
}

class PasskeyProviderStatus {
  const PasskeyProviderStatus({required this.supported, required this.enabled});

  final bool supported;
  final bool enabled;
}

Future<PasskeyProviderStatus> readPasskeyProviderStatus() async {
  if (passkeyHost() != PasskeyHost.android) {
    return const PasskeyProviderStatus(supported: false, enabled: false);
  }
  try {
    final raw = await passkeyChannel.invokeMethod<Map<dynamic, dynamic>>(
      'status',
    );
    return PasskeyProviderStatus(
      supported: raw?['supported'] == true,
      enabled: raw?['enabled'] == true,
    );
  } on MissingPluginException {
    return _androidStatusFallback();
  } on PlatformException {
    return _androidStatusFallback();
  } on UnsupportedError {
    return _androidStatusFallback();
  }
}

PasskeyProviderStatus _androidStatusFallback() {
  // A failed status read must not mark Android 14+ as unsupported.
  // The Open button stays available either way.
  return PasskeyProviderStatus(
    supported: passkeyHost() == PasskeyHost.android,
    enabled: false,
  );
}

Future<bool> openPasskeyProviderSettings() async {
  if (passkeyHost() != PasskeyHost.android) {
    return false;
  }
  try {
    await passkeyChannel.invokeMethod<void>('openSettings');
    return true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  } on UnsupportedError {
    return false;
  }
}

Future<void> publishPasskeyProviderState({
  required bool unlocked,
  required List<Map<String, String>> passkeys,
}) async {
  try {
    await passkeyChannel.invokeMethod<void>('setUnlocked', {
      'unlocked': unlocked,
      'passkeys': passkeys,
    });
  } on MissingPluginException {
    // Tests and desktop builds have no Credential Manager process state.
  } on PlatformException {
    // Ignore shutdown races.
  } on UnsupportedError {
    // Web and hosts without the Android plugin stay quiet.
  }
}
