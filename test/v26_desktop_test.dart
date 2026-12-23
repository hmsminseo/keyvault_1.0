import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_oauth.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/desktop_oauth.dart';

void main() {
  test('desktop loopback redirect uses 127.0.0.1 and /callback', () {
    expect(
      desktopAwareRedirectUri('gdrive', 'client', port: 54321),
      'http://127.0.0.1:54321/callback',
    );
  });

  test('Android Google redirect stays the custom scheme', () {
    expect(
      cloudRedirectUriForClient(
        'gdrive',
        '753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v.apps.googleusercontent.com',
      ),
      'com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v:/oauth2redirect',
    );
  });

  test('Chrome native messaging manifest names the host and extension', () {
    final manifest = chromeHostManifest('/opt/keyvault/keyvault-nmh');
    expect(manifest['name'], kNmhHostName);
    expect(manifest['path'], '/opt/keyvault/keyvault-nmh');
    expect(manifest['type'], 'stdio');
  });
}
