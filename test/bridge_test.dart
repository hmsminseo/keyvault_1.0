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
    final id = saveItem(
      sessionId: created.sessionId,
      input: ItemInput(
        category: 'login',
        favorite: false,
        auditExcluded: false,
        tags: const ['work'],
        travelSafe: false,
        customFields: const [],
        fields: const [
          FieldValue(key: 'title', value: 'Bank', sensitive: false),
          FieldValue(key: 'username', value: 'ada', sensitive: false),
          FieldValue(key: 'password', value: 's3cret-value', sensitive: true),
          FieldValue(
            key: 'url',
            value: 'https://example.com',
            sensitive: false,
          ),
          FieldValue(key: 'notes', value: 'note', sensitive: false),
          FieldValue(
            key: 'totp',
            value: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
            sensitive: true,
          ),
        ],
      ),
    );
    final counts = auditCounts(
      sessionId: created.sessionId,
      nowMs: DateTime.now().millisecondsSinceEpoch,
      maxAgeDays: 180,
    );
    expect(counts.totp, 1);
    lockVault(sessionId: created.sessionId);
    final opened = await unlockVault(
      path: path,
      password: master,
      wallMs: 0,
      elapsedMs: BigInt.zero,
      bootCount: 0,
    );
    final detail = getItem(sessionId: opened.sessionId, id: id);
    expect(detail.category, 'login');
    expect(
      detail.fields.firstWhere((field) => field.key == 'password').value,
      's3cret-value',
    );
    expect(detail.tags, ['work']);
    expect(
      listItems(
        sessionId: opened.sessionId,
        query: 'Bank',
        favoritesOnly: false,
      ).length,
      1,
    );
    expect(
      listItems(
        sessionId: opened.sessionId,
        query: 's3cret',
        favoritesOnly: false,
      ).length,
      0,
    );
    lockVault(sessionId: opened.sessionId);
    await dir.delete(recursive: true);
  });
}
