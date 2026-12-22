import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/passkey_channel.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show pumpKeyvaultForPreview;

void main() {
  testWidgets('passkeys chip lists saved passkeys', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'passkeys', light: false);
    expect(find.text('Example Bank'), findsWidgets);
    expect(find.text('Mail'), findsWidgets);
    expect(find.text('ES256'), findsWidgets);
    expect(find.text('Ed25519'), findsOneWidget);
  });

  testWidgets('passkeys settings card shows help', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    expect(find.text('Passkeys (Android Credential Manager)'), findsOneWidget);
    expect(find.byKey(const Key('setting-help-passkeys')), findsOneWidget);
  });

  testWidgets('passkeys settings button opens the platform channel', (
    tester,
  ) async {
    var opened = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      passkeyChannel,
      (call) async {
        if (call.method == 'status') {
          return <String, Object>{'supported': true, 'enabled': false};
        }
        if (call.method == 'openSettings') {
          opened += 1;
          return null;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        passkeyChannel,
        null,
      );
    });
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('open-passkey-settings')),
    );
    expect(button.onPressed, isNotNull);
    expect(find.text('Off'), findsWidgets);
    await tester.ensureVisible(find.byKey(const Key('open-passkey-settings')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-passkey-settings')));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('android passkey settings button stays enabled if status fails', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      passkeyChannel,
      (call) async {
        if (call.method == 'status') {
          throw PlatformException(code: 'security');
        }
        if (call.method == 'openSettings') {
          return null;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        passkeyChannel,
        null,
      );
    });
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('open-passkey-settings')),
    );
    expect(button.onPressed, isNotNull);
    expect(find.text('Needs Android 14'), findsNothing);
  });

  testWidgets('passkeys settings button reports a failed open', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      passkeyChannel,
      (call) async {
        if (call.method == 'status') {
          return <String, Object>{'supported': true, 'enabled': false};
        }
        if (call.method == 'openSettings') {
          throw PlatformException(code: 'passkey_settings');
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        passkeyChannel,
        null,
      );
    });
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    await tester.ensureVisible(find.byKey(const Key('open-passkey-settings')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-passkey-settings')));
    await tester.pump();
    expect(
      find.text(
        'Android could not open passkey settings. Open Settings, then Passwords, passkeys, and autofill.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('passkey detail can link and unlink a login', (tester) async {
    await pumpKeyvaultForPreview(tester, screenshot: 'passkeys', light: false);
    await tester.tap(find.text('Example Bank').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('passkey-link-login')), findsOneWidget);
    expect(find.text('Linked login'), findsOneWidget);
    await tester.tap(find.byKey(const Key('passkey-unlink-login')));
    await tester.pump();
    expect(find.text('Not linked to a login'), findsOneWidget);
    await tester.tap(find.byKey(const Key('passkey-link-login')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Choose a login'), findsOneWidget);
    await tester.tap(find.text('Example Bank').last);
    await tester.pump();
    expect(find.text('Linked login'), findsOneWidget);
  });

  testWidgets('desktop passkey settings hide the Android button', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    expect(find.text('Passkeys'), findsWidgets);
    expect(find.text('In-app vault active'), findsOneWidget);
    expect(find.byKey(const Key('open-passkey-settings')), findsNothing);
    expect(find.text('Open passkey settings'), findsNothing);
  });

  testWidgets('apple passkey settings show AutoFill status', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys-settings',
      light: false,
    );
    expect(find.text('Passkeys (Apple AutoFill)'), findsOneWidget);
    expect(find.text('In-app vault active'), findsOneWidget);
    expect(find.byKey(const Key('open-passkey-settings')), findsNothing);
  });

  testWidgets('korean passkeys chip is localized', (tester) async {
    await pumpKeyvaultForPreview(
      tester,
      screenshot: 'passkeys',
      light: false,
      locale: const Locale('ko'),
    );
    expect(find.text('Example Bank'), findsWidgets);
    await tester.drag(find.byType(ListView).first, const Offset(-240, 0));
    await tester.pump();
    expect(find.textContaining('패스키'), findsWidgets);
  });
}
