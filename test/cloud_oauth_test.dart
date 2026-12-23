import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_oauth.dart';

void main() {
  test('Google redirect URI uses a single slash after the colon', () {
    expect(
      cloudRedirectUriForClient(
        'gdrive',
        '753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v.apps.googleusercontent.com',
      ),
      'com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v:/oauth2redirect',
    );
  });

  test('Dropbox redirect URI is the exact app callback', () {
    expect(
      cloudRedirectUriForClient('dropbox', 'l68dou7uv210geg'),
      'app.keyvault.keyvault://oauth/callback',
    );
    expect(
      cloudRedirectUriForClient('dropbox', 'l68dou7uv210geg').endsWith('/'),
      isFalse,
    );
  });

  test('OAuth callback parser reads the code from both redirect shapes', () {
    expect(
      oauthCodeFromCallback(
        'com.googleusercontent.apps.753233265007-avjbrdepmoanrcfiv85h47naev2c2c1v:/oauth2redirect?code=google-code',
      ),
      'google-code',
    );
    expect(
      oauthCodeFromCallback(
        'app.keyvault.keyvault://oauth/callback?code=dropbox-code',
      ),
      'dropbox-code',
    );
  });
}
