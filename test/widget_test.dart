import 'dart:io';
import 'dart:typed_data';

import 'package:keyvault/app_name.dart';
import 'package:keyvault/src/biometric_store.dart';
import 'package:keyvault/src/keyvault_app.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/settings_store.dart';
import 'package:keyvault/src/vault_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('launcher name matches the single app-name constant', () {
    final xml = File(
      'android/app/src/main/res/values/strings.xml',
    ).readAsStringSync();
    expect(xml.contains('<string name="app_name">$kAppName</string>'), isTrue);
  });

  testWidgets('create vault screen is localized and shows the strength meter', (
    tester,
  ) async {
    await _pump(tester, locale: const Locale('en'));
    expect(find.text('Create a vault'), findsOneWidget);
    expect(find.text(kAppName), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Screenshot-demo-password-1');
    await tester.pump();
    expect(find.text('Strong'), findsOneWidget);

    await _pump(tester, locale: const Locale('ko'));
    expect(find.text('보관함 만들기'), findsWidgets);
    expect(find.text('마스터 비밀번호'), findsOneWidget);
  });

  testWidgets('unlocked list, detail, generator, and settings render', (
    tester,
  ) async {
    final core = _FakeCore();
    await _pump(tester, core: core, screenshot: 'list');
    expect(find.text('Example Bank'), findsOneWidget);
    expect(find.text('Mail'), findsOneWidget);

    await tester.tap(find.text('Work VPN'));
    await tester.pump();
    expect(find.text('demo-vpn-password'), findsNothing);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.text('demo-vpn-password'), findsOneWidget);
    expect(find.text('287082'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    await tester.tap(find.text('Generator'));
    await tester.pump();
    expect(find.text('correct-horse'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(find.text('Biometric unlock'), findsOneWidget);
    expect(find.text('Export encrypted backup'), findsOneWidget);
  });

  testWidgets('large text and right-to-left layout do not overflow', (
    tester,
  ) async {
    await _pump(
      tester,
      locale: const Locale('en'),
      textScale: 2,
      direction: TextDirection.rtl,
      size: const Size(412, 915),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Create a vault'), findsOneWidget);

    await _pump(
      tester,
      screenshot: 'settings',
      locale: const Locale('ko'),
      textScale: 1.6,
      direction: TextDirection.rtl,
      size: const Size(1280, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('설정'), findsWidgets);
    expect(find.text('생체 인증 잠금 해제'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  Locale? locale,
  _FakeCore? core,
  String? screenshot,
  double textScale = 1,
  TextDirection? direction,
  Size size = const Size(412, 915),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final settings = SettingsStore.memory()..languageCode = locale?.languageCode;
  await tester.pumpWidget(
    KeyvaultApp(
      key: UniqueKey(),
      core: core ?? _FakeCore(),
      settings: settings,
      biometrics: UnavailableBiometric(),
      vaultPath: '/tmp/keyvault-widget-test-missing.keyvault',
      screenshot: screenshot,
      lightOnly: true,
      trackIdle: false,
      textScale: textScale,
      forcedDirection: direction,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

class _FakeCore implements VaultCore {
  final Map<String, LoginDetail> _items = {};
  var _seq = 0;

  @override
  int get minMasterLength => 12;

  @override
  int passwordStrength(String password) {
    if (password.length >= 20) {
      return 4;
    }
    if (password.length >= 12) {
      return 2;
    }
    return password.isEmpty ? 0 : 1;
  }

  @override
  Future<SessionInfo> createVault(String path, String password) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  Future<SessionInfo> unlockVault(String path, String password) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  Future<SessionInfo> unlockWithKey(String path, Uint8List vaultKey) async {
    return SessionInfo(sessionId: _session, vaultId: 'vault');
  }

  @override
  void lock(BigInt sessionId) {}

  @override
  Uint8List copyVaultKey(BigInt sessionId) => Uint8List(32);

  @override
  Future<void> changeMasterPassword(BigInt sessionId, String newPassword) async {}

  @override
  List<LoginSummary> listLogins(BigInt sessionId, String query) {
    final needle = query.toLowerCase();
    return _items.values
        .where((item) {
          if (needle.isEmpty) {
            return true;
          }
          return item.title.toLowerCase().contains(needle) ||
              item.password.toLowerCase().contains(needle);
        })
        .map(
          (item) => LoginSummary(
            id: item.id,
            title: item.title,
            username: item.username,
            url: item.url,
            hasTotp: item.totp != null,
            revision: item.revision,
            modifiedMs: item.modifiedMs,
          ),
        )
        .toList();
  }

  @override
  LoginDetail getLogin(BigInt sessionId, String id) => _items[id]!;

  @override
  String saveLogin(BigInt sessionId, LoginInput input) {
    final id = input.id ?? 'id-${_seq++}';
    _items[id] = LoginDetail(
      id: id,
      title: input.title,
      username: input.username,
      password: input.password,
      url: input.url,
      notes: input.notes,
      totp: input.totp,
      revision: BigInt.one,
      modifiedMs: 0,
    );
    return id;
  }

  @override
  void deleteLogin(BigInt sessionId, String id) {
    _items.remove(id);
  }

  @override
  String generatePassword(PasswordRequest request) => 'correct-horse';

  @override
  String generatePassphrase(int words, String separator) =>
      List.filled(words, 'word').join(separator);

  @override
  TotpView totpNow(String secret, int unixSeconds) {
    return const TotpView(code: '287082', period: 30, secondsRemaining: 12);
  }

  @override
  void exportVault(BigInt sessionId, String dest) {}

  @override
  void importVault(String src, String dest) {}
}

final _session = BigInt.one;
