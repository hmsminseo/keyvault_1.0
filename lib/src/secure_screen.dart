import 'package:flutter/services.dart';

/// Android window flag. Other platforms have no recents shield.
class SecureWindow {
  static const _channel = MethodChannel('app.keyvault/window');

  /// Native pause and resume. Android can pause Dart before Flutter delivers
  /// [AppLifecycleState.paused], so lock-on-leave also listens here.
  static void listenLifecycle({
    required void Function() onPaused,
    required void Function() onResumed,
  }) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'paused') {
        onPaused();
      } else if (call.method == 'resumed') {
        onResumed();
      }
    });
  }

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
