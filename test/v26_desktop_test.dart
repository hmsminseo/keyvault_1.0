import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/cloud_oauth.dart';
import 'package:keyvault/src/desktop_host.dart';
import 'package:keyvault/src/desktop_oauth.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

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

  testWidgets('desktop Settings hides the Android Autofill row', (tester) async {
    debugDesktopHostOverride = true;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'settings',
      light: false,
      size: const Size(1280, 800),
    );
    expect(find.text('Autofill'), findsNothing);
    expect(
      find.text('Let Android offer saved logins in other apps.'),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('Browser Extension'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Browser Extension'), findsOneWidget);
  });

  testWidgets('mobile Settings keeps the Android Autofill row', (tester) async {
    debugDesktopHostOverride = false;
    addTearDown(() => debugDesktopHostOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'settings',
      light: false,
      size: const Size(412, 915),
    );
    expect(find.text('Autofill'), findsOneWidget);
    expect(
      find.text('Let Android offer saved logins in other apps.'),
      findsOneWidget,
    );
  });
}
