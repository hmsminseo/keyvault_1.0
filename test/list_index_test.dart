import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/list_index.dart';

void main() {
  test('Hangul titles group by initial consonant', () {
    expect(listGroupHeader('게시판'), 'ㄱ');
    expect(listGroupHeader('메일'), 'ㅁ');
    expect(listGroupHeader('비자'), 'ㅂ');
    expect(listGroupHeader('사진'), 'ㅅ');
    expect(listGroupHeader('업무 VPN'), 'ㅇ');
    expect(listGroupHeader('여권'), 'ㅇ');
    expect(listGroupHeader('예시 은행'), 'ㅇ');
    expect(listGroupHeader('장미'), 'ㅈ');
    expect(listGroupHeader('까치'), 'ㄱ');
    expect(listGroupHeader('딸기'), 'ㄷ');
    expect(listGroupHeader('빵'), 'ㅂ');
    expect(listGroupHeader('쌀'), 'ㅅ');
    expect(listGroupHeader('짜장'), 'ㅈ');
  });

  test('Latin titles keep the first letter', () {
    expect(listGroupHeader('Example Bank'), 'E');
    expect(listGroupHeader(''), '#');
  });

  test('six-digit codes are grouped in threes', () {
    expect(formatTotpCode('287082'), '287 082');
  });
}
