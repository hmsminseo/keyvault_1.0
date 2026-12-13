import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:keyvault/src/mh2_mark.dart';
import 'package:keyvault/src/svg_path.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('logo paths match the path_drawing goldens', () async {
    await _expectSame(
      kMh2MarkPath,
      405.5,
      468,
      811,
      936,
      File('test/goldens/mh2_clean.png'),
    );
    await _expectSame(
      parseSvgPathData(
        _pathOf(File('assets/brand/mh2_mark.svg').readAsStringSync()),
      ),
      382,
      468,
      382,
      468,
      File('test/goldens/mh2_traced.png'),
    );
    await _expectSame(
      parseSvgPathData(
        _pathOf(File('assets/brand/c3_key_shield_mono.svg').readAsStringSync()),
      ),
      108,
      108,
      216,
      216,
      File('test/goldens/c3_mono.png'),
    );
  });
}

String _pathOf(String svg) {
  final start = svg.indexOf(' d="');
  expect(start, greaterThan(0));
  final from = start + 4;
  final end = svg.indexOf('"', from);
  return svg.substring(from, end);
}

Future<void> _expectSame(
  ui.Path path,
  double viewW,
  double viewH,
  int width,
  int height,
  File golden,
) async {
  final actual = await _raster(path, viewW, viewH, width, height);
  expect(actual, golden.readAsBytesSync());
}

Future<List<int>> _raster(
  ui.Path path,
  double viewW,
  double viewH,
  int width,
  int height,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  canvas.save();
  canvas.scale(width / viewW, height / viewH);
  canvas.drawPath(
    path,
    Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true,
  );
  canvas.restore();
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
