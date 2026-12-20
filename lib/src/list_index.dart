const _choseong = <String>[
  'ㄱ',
  'ㄲ',
  'ㄴ',
  'ㄷ',
  'ㄸ',
  'ㄹ',
  'ㅁ',
  'ㅂ',
  'ㅃ',
  'ㅅ',
  'ㅆ',
  'ㅇ',
  'ㅈ',
  'ㅉ',
  'ㅊ',
  'ㅋ',
  'ㅌ',
  'ㅍ',
  'ㅎ',
];

const _plainChoseong = <String, String>{
  'ㄲ': 'ㄱ',
  'ㄸ': 'ㄷ',
  'ㅃ': 'ㅂ',
  'ㅆ': 'ㅅ',
  'ㅉ': 'ㅈ',
};

/// Index letter for a vault title. Hangul uses the initial consonant.
String listGroupHeader(String title) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) {
    return '#';
  }
  final first = String.fromCharCode(trimmed.runes.first);
  final code = first.runes.first;
  if (code >= 0xAC00 && code <= 0xD7A3) {
    final index = (code - 0xAC00) ~/ (21 * 28);
    final letter = _choseong[index];
    return _plainChoseong[letter] ?? letter;
  }
  if (code >= 0x3131 && code <= 0x314E) {
    return _plainChoseong[first] ?? first;
  }
  return first.toUpperCase();
}

/// Six-digit one-time codes read as two groups of three.
String formatTotpCode(String code) {
  final digits = code.replaceAll(' ', '');
  if (digits.length == 6) {
    return '${digits.substring(0, 3)} ${digits.substring(3)}';
  }
  return code;
}
