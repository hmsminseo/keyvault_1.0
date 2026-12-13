import 'dart:ui' as ui;

/// Parses the SVG path commands our logo files use: moveto, lineto, and
/// close (`M`, `L`, `Z`, and the relative forms). A curve or arc is an
/// error, so a logo that needs one cannot draw the wrong shape quietly.
ui.Path parseSvgPathData(String source) {
  final path = ui.Path();
  var index = 0;
  var command = '';
  double x = 0;
  double y = 0;
  double subX = 0;
  double subY = 0;
  var pairInCommand = 0;

  void skipSeparators() {
    while (index < source.length) {
      final char = source.codeUnitAt(index);
      if (char == 32 || char == 9 || char == 10 || char == 13 || char == 44) {
        index++;
        continue;
      }
      break;
    }
  }

  bool hasNumber() {
    skipSeparators();
    if (index >= source.length) {
      return false;
    }
    final char = source.codeUnitAt(index);
    if (char == 43 || char == 45 || char == 46) {
      return true;
    }
    return char >= 48 && char <= 57;
  }

  double readNumber() {
    skipSeparators();
    final start = index;
    if (index < source.length) {
      final sign = source.codeUnitAt(index);
      if (sign == 43 || sign == 45) {
        index++;
      }
    }
    var sawDigit = false;
    var sawDot = false;
    while (index < source.length) {
      final char = source.codeUnitAt(index);
      if (char >= 48 && char <= 57) {
        sawDigit = true;
        index++;
        continue;
      }
      if (char == 46 && !sawDot) {
        sawDot = true;
        index++;
        continue;
      }
      break;
    }
    if (!sawDigit) {
      throw FormatException('Expected a number in the SVG path', source, start);
    }
    return double.parse(source.substring(start, index));
  }

  void line(double nx, double ny) {
    path.lineTo(nx, ny);
    x = nx;
    y = ny;
  }

  void move(double nx, double ny) {
    path.moveTo(nx, ny);
    x = nx;
    y = ny;
    subX = nx;
    subY = ny;
  }

  while (index < source.length) {
    skipSeparators();
    if (index >= source.length) {
      break;
    }
    final char = source[index];
    if (_isCommand(char)) {
      command = char;
      pairInCommand = 0;
      index++;
    } else if (command.isEmpty) {
      throw FormatException(
        'SVG path does not start with a command',
        source,
        index,
      );
    }
    if (command == 'Z' || command == 'z') {
      path.close();
      x = subX;
      y = subY;
      command = '';
      continue;
    }
    if (command == 'M' || command == 'm') {
      if (!hasNumber()) {
        throw FormatException('Moveto is missing coordinates', source, index);
      }
      while (hasNumber()) {
        final dx = readNumber();
        final dy = readNumber();
        final absolute = command == 'M';
        final nx = absolute ? dx : x + dx;
        final ny = absolute ? dy : y + dy;
        if (pairInCommand == 0) {
          move(nx, ny);
        } else {
          line(nx, ny);
        }
        pairInCommand++;
      }
      continue;
    }
    if (command == 'L' || command == 'l') {
      if (!hasNumber()) {
        throw FormatException('Lineto is missing coordinates', source, index);
      }
      while (hasNumber()) {
        final dx = readNumber();
        final dy = readNumber();
        if (command == 'L') {
          line(dx, dy);
        } else {
          line(x + dx, y + dy);
        }
      }
      continue;
    }
    throw FormatException(
      'SVG path command $command is not used by the Keyvault logos',
      source,
      index,
    );
  }
  return path;
}

bool _isCommand(String char) {
  return char == 'M' ||
      char == 'm' ||
      char == 'L' ||
      char == 'l' ||
      char == 'Z' ||
      char == 'z';
}
