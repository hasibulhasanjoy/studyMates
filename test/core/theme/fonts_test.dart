import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Each entry: (family, weight, asset path relative to project root)
const _expectedFonts = [
  ('PlusJakartaSans', 600, 'assets/fonts/PlusJakartaSans-SemiBold.ttf'),
  ('PlusJakartaSans', 700, 'assets/fonts/PlusJakartaSans-Bold.ttf'),
  ('Inter', 400, 'assets/fonts/Inter-Regular.ttf'),
  ('Inter', 500, 'assets/fonts/Inter-Medium.ttf'),
  ('Inter', 600, 'assets/fonts/Inter-SemiBold.ttf'),
  ('NotoSansBengali', 400, 'assets/fonts/NotoSansBengali-Regular.ttf'),
  ('NotoSansBengali', 500, 'assets/fonts/NotoSansBengali-Medium.ttf'),
];

void main() {
  final projectRoot = Directory.current.path;

  for (final (family, weight, assetPath) in _expectedFonts) {
    test('$family weight $weight — file exists and is non-empty', () {
      final file = File('$projectRoot/$assetPath');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'Font file missing: $assetPath',
      );
      final length = file.lengthSync();
      expect(
        length,
        greaterThan(0),
        reason: 'Font file is zero-byte: $assetPath',
      );
    });
  }

  test('OFL license files exist next to each family', () {
    final expectedOfls = [
      'assets/fonts/OFL-PlusJakartaSans.txt',
      'assets/fonts/OFL-Inter.txt',
      'assets/fonts/OFL-NotoSansBengali.txt',
    ];
    for (final path in expectedOfls) {
      final file = File('$projectRoot/$path');
      expect(file.existsSync(), isTrue, reason: 'OFL missing: $path');
    }
  });
}
