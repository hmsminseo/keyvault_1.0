import 'package:flutter/services.dart';

const passkeyChannel = MethodChannel('app.keyvault/passkeys');

class PasskeyProviderStatus {
  const PasskeyProviderStatus({required this.supported, required this.enabled});

  final bool supported;
  final bool enabled;
}

Future<PasskeyProviderStatus> readPasskeyProviderStatus() async {
  try {
    final raw = await passkeyChannel.invokeMethod<Map<dynamic, dynamic>>(
      'status',
    );
    return PasskeyProviderStatus(
      supported: raw?['supported'] == true,
      enabled: raw?['enabled'] == true,
    );
  } on MissingPluginException {
    return const PasskeyProviderStatus(supported: false, enabled: false);
  } on PlatformException {
    return const PasskeyProviderStatus(supported: false, enabled: false);
  }
}

Future<void> openPasskeyProviderSettings() async {
  try {
    await passkeyChannel.invokeMethod<void>('openSettings');
  } on MissingPluginException {
    // Linux previews have no Android settings screen.
  } on PlatformException {
    // The activity can reject the call during shutdown.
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
  }
}
