import 'package:flutter/services.dart';

/// Android window flag. Other platforms have no recents shield.
class SecureWindow {
  static const _channel = MethodChannel('app.keyvault/window');

  static Future<void> setSecure(bool secure) async {
    try {
      await _channel.invokeMethod<void>('setSecure', {'secure': secure});
    } on MissingPluginException {
      // Linux screenshots and widget tests have no Android window.
    } on PlatformException {
      // The activity can reject the call during shutdown.
    }
  }
}
