import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const oauthChannel = MethodChannel('app.keyvault/oauth');

const googleClientId = String.fromEnvironment('KEYVAULT_GOOGLE_CLIENT_ID');
const onedriveClientId = String.fromEnvironment('KEYVAULT_ONEDRIVE_CLIENT_ID');
const dropboxClientId = String.fromEnvironment('KEYVAULT_DROPBOX_CLIENT_ID');

String cloudClientIdFor(String provider) {
  return switch (provider) {
    'gdrive' => googleClientId,
    'onedrive' => onedriveClientId,
    'dropbox' => dropboxClientId,
    _ => '',
  };
}

String cloudRedirectUriFor(String provider) {
  return cloudRedirectUriForClient(provider, cloudClientIdFor(provider));
}

String cloudRedirectUriForClient(String provider, String clientId) {
  if (provider == 'gdrive') {
    const suffix = '.apps.googleusercontent.com';
    if (clientId.endsWith(suffix) && clientId.length > suffix.length) {
      final prefix = clientId.substring(0, clientId.length - suffix.length);
      return 'com.googleusercontent.apps.$prefix:/oauth2redirect';
    }
    return 'app.keyvault.keyvault.google:/oauth2redirect';
  }
  return 'app.keyvault.keyvault://oauth/callback';
}

bool cloudSignInEnabled(String provider) => cloudClientIdFor(provider).isNotEmpty;

Future<void> launchCloudOauth(String url) async {
  if (kIsWeb) {
    return;
  }
  try {
    await oauthChannel.invokeMethod<void>('launch', {'url': url});
  } on MissingPluginException {
    // Desktop and tests have no Android browser channel.
  }
}

Future<String?> takePendingOauthCallback() async {
  try {
    return await oauthChannel.invokeMethod<String>('takePending');
  } catch (_) {
    return null;
  }
}

void listenOauthCallbacks(void Function(String callback) onCallback) {
  oauthChannel.setMethodCallHandler((call) async {
    if (call.method == 'callback' && call.arguments is String) {
      onCallback(call.arguments as String);
    }
  });
}

String? oauthCodeFromCallback(String callback) {
  final queryAt = callback.indexOf('?');
  if (queryAt < 0 || queryAt == callback.length - 1) {
    return null;
  }
  final query = Uri.splitQueryString(callback.substring(queryAt + 1));
  final code = query['code'];
  if (code == null || code.isEmpty) {
    return null;
  }
  return code;
}

class CloudTokenStore {
  CloudTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  String _key(String provider) => 'cloud_refresh_$provider';

  Future<void> saveRefreshToken(String provider, String token) {
    if (token.isEmpty) {
      return _storage.delete(key: _key(provider));
    }
    return _storage.write(key: _key(provider), value: token);
  }

  Future<String?> readRefreshToken(String provider) {
    return _storage.read(key: _key(provider));
  }

  Future<void> clear(String provider) {
    return _storage.delete(key: _key(provider));
  }
}
