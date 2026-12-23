import 'dart:async';
import 'dart:io';

import 'cloud_oauth.dart';
import 'desktop_host.dart';

class LoopbackOauthSession {
  LoopbackOauthSession(this.server, this.redirectUri);

  final HttpServer server;
  final String redirectUri;

  Future<void> close() => server.close(force: true);
}

/// Bind `http://127.0.0.1:<ephemeral>/callback` for desktop PKCE sign-in.
Future<LoopbackOauthSession> bindLoopbackOauth() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final redirect = 'http://127.0.0.1:${server.port}/callback';
  return LoopbackOauthSession(server, redirect);
}

Future<String?> waitForLoopbackCode(
  LoopbackOauthSession session, {
  Duration timeout = const Duration(minutes: 5),
}) async {
  try {
    final request = await session.server.first.timeout(timeout);
    final code = request.uri.queryParameters['code'];
    request.response
      ..statusCode = 200
      ..headers.contentType = ContentType.html
      ..write(
        '<!doctype html><html><body style="font-family:sans-serif;padding:32px">'
        '<p>Keyvault sign-in finished. You can close this tab.</p>'
        '</body></html>',
      );
    await request.response.close();
    if (code == null || code.isEmpty) {
      return null;
    }
    return code;
  } on TimeoutException {
    return null;
  } finally {
    await session.close();
  }
}

Future<void> launchDesktopBrowser(String url) async {
  if (!isDesktopOs) {
    return;
  }
  try {
    if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', url], runInShell: true);
    } else if (Platform.isMacOS) {
      await Process.start('open', [url]);
    } else {
      await Process.start('xdg-open', [url]);
    }
  } catch (_) {}
}

String desktopAwareRedirectUri(String provider, String clientId, {int? port}) {
  if (isDesktopOs && port != null) {
    return 'http://127.0.0.1:$port/callback';
  }
  return cloudRedirectUriForClient(provider, clientId);
}
