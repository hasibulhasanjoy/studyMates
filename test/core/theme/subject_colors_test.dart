import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/tokens.dart';

void main() {
  group('kSubjectColors — 10 colors per spec §2.2', () {
    test('exactly 10 entries', () {
      expect(kSubjectColors.length, 10);
    });

    test('Indigo', () {
      expect(kSubjectColors[0], const Color(0xFF5B5BD6));
    });
    test('Teal', () {
      expect(kSubjectColors[1], const Color(0xFF2BB5A0));
    });
    test('Coral', () {
      expect(kSubjectColors[2], const Color(0xFFF2705E));
    });
    test('Amber', () {
      expect(kSubjectColors[3], const Color(0xFFF2A93B));
    });
    test('Sky', () {
      expect(kSubjectColors[4], const Color(0xFF4DA3F0));
    });
    test('Rose', () {
      expect(kSubjectColors[5], const Color(0xFFE5619A));
    });
    test('Lime', () {
      expect(kSubjectColors[6], const Color(0xFF8BC34A));
    });
    test('Violet', () {
      expect(kSubjectColors[7], const Color(0xFF9B6BE0));
    });
    test('Slate', () {
      expect(kSubjectColors[8], const Color(0xFF6B7A99));
    });
    test('Orange', () {
      expect(kSubjectColors[9], const Color(0xFFF28A3B));
    });
  });

  group('named accessors match list values', () {
    test('kSubjectIndigo', () {
      expect(kSubjectIndigo, kSubjectColors[0]);
    });
    test('kSubjectTeal', () {
      expect(kSubjectTeal, kSubjectColors[1]);
    });
    test('kSubjectCoral', () {
      expect(kSubjectCoral, kSubjectColors[2]);
    });
    test('kSubjectAmber', () {
      expect(kSubjectAmber, kSubjectColors[3]);
    });
    test('kSubjectSky', () {
      expect(kSubjectSky, kSubjectColors[4]);
    });
    test('kSubjectRose', () {
      expect(kSubjectRose, kSubjectColors[5]);
    });
    test('kSubjectLime', () {
      expect(kSubjectLime, kSubjectColors[6]);
    });
    test('kSubjectViolet', () {
      expect(kSubjectViolet, kSubjectColors[7]);
    });
    test('kSubjectSlate', () {
      expect(kSubjectSlate, kSubjectColors[8]);
    });
    test('kSubjectOrange', () {
      expect(kSubjectOrange, kSubjectColors[9]);
    });
  });
}
