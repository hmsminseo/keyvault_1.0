import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/vault_core.dart';

void main() {
  test('staged invalid_input tokens keep the stage code', () {
    expect(
      errorToken(Exception('invalid_input:enpass_sqlite_overflow')),
      'invalid_input:enpass_sqlite_overflow',
    );
    expect(errorToken(Exception('invalid_input')), 'invalid_input');
    expect(errorToken(Exception('needs_password')), 'needs_password');
  });
}
