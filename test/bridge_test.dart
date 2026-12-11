import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/rust/frb_generated.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
  });

  test('generator, strength, and TOTP cross the bridge', () {
    expect(minimumMasterLength(), 12);
    expect(passwordStrength(password: 'short'), 0);
    final password = generatePassword(
      request: const PasswordRequest(
        length: 20,
        lower: true,
        upper: true,
        digits: true,
        symbols: false,
        excludeAmbiguous: true,
      ),
    );
    expect(password.length, 20);
    final code = totpNow(
      secret: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      unixSeconds: 59,
    );
    expect(code.code, '287082');
    expect(code.period, 30);
  });

  test('a vault round-trips through the encrypted file', () async {
    final dir = Directory.systemTemp.createTempSync('keyvault-bridge');
    final path = '${dir.path}${Platform.pathSeparator}vault.keyvault';
    const master = 'correct horse battery staple';
    final created = await createVault(path: path, password: master);
    final id = saveLogin(
      sessionId: created.sessionId,
      input: const LoginInput(
        title: 'Bank',
        username: 'ada',
        password: 's3cret-value',
        url: 'https://example.com',
        notes: 'note',
        totp: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      ),
    );
    lockVault(sessionId: created.sessionId);
    final opened = await unlockVault(path: path, password: master);
    final detail = getLogin(sessionId: opened.sessionId, id: id);
    expect(detail.title, 'Bank');
    expect(detail.password, 's3cret-value');
    expect(detail.totp, 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ');
    expect(listLogins(sessionId: opened.sessionId, query: 's3cret').length, 1);
    lockVault(sessionId: opened.sessionId);
    await dir.delete(recursive: true);
  });
}
