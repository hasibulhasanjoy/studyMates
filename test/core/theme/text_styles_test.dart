import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/core/theme/tokens.dart';

void main() {
  group('Timer style', () {
    test('size is 64sp', () {
      expect(AppTextStyles.timer.fontSize, 64);
    });
    test('weight is 600 (SemiBold)', () {
      expect(AppTextStyles.timer.fontWeight, FontWeight.w600);
    });
    test('fontFamily is Inter', () {
      expect(AppTextStyles.timer.fontFamily, kFontInter);
    });
    test('tabular figures enabled', () {
      final ff = AppTextStyles.timer.fontFeatures;
      expect(
        ff,
        contains(
          predicate<FontFeature>(
            (f) => f.feature == 'tnum' || f.toString().contains('tnum'),
          ),
        ),
      );
    });
    test('Bangla fallback present', () {
      expect(AppTextStyles.timer.fontFamilyFallback, kFontFallback);
    });
  });

  group('Display style', () {
    test('size is 40sp', () {
      expect(AppTextStyles.display.fontSize, 40);
    });
    test('weight is 700 (Bold)', () {
      expect(AppTextStyles.display.fontWeight, FontWeight.w700);
    });
    test('fontFamily is PlusJakartaSans', () {
      expect(AppTextStyles.display.fontFamily, kFontPlusJakartaSans);
    });
    test('Bangla fallback present', () {
      expect(AppTextStyles.display.fontFamilyFallback, kFontFallback);
    });
  });

  group('Headline style', () {
    test('size is 24sp', () {
      expect(AppTextStyles.headline.fontSize, 24);
    });
    test('weight is 600 (SemiBold)', () {
      expect(AppTextStyles.headline.fontWeight, FontWeight.w600);
    });
    test('fontFamily is PlusJakartaSans', () {
      expect(AppTextStyles.headline.fontFamily, kFontPlusJakartaSans);
    });
  });

  group('Title style', () {
    test('size is 18sp', () {
      expect(AppTextStyles.title.fontSize, 18);
    });
    test('weight is 600 (SemiBold)', () {
      expect(AppTextStyles.title.fontWeight, FontWeight.w600);
    });
    test('fontFamily is PlusJakartaSans', () {
      expect(AppTextStyles.title.fontFamily, kFontPlusJakartaSans);
    });
  });

  group('Body style', () {
    test('size is 15sp', () {
      expect(AppTextStyles.body.fontSize, 15);
    });
    test('weight is 400 (Regular)', () {
      expect(AppTextStyles.body.fontWeight, FontWeight.w400);
    });
    test('fontFamily is Inter', () {
      expect(AppTextStyles.body.fontFamily, kFontInter);
    });
  });

  group('Label style', () {
    test('size is 13sp', () {
      expect(AppTextStyles.label.fontSize, 13);
    });
    test('weight is 500 (Medium)', () {
      expect(AppTextStyles.label.fontWeight, FontWeight.w500);
    });
    test('fontFamily is Inter', () {
      expect(AppTextStyles.label.fontFamily, kFontInter);
    });
  });

  group('all styles have Bangla fallback', () {
    for (final style in [
      AppTextStyles.timer,
      AppTextStyles.display,
      AppTextStyles.headline,
      AppTextStyles.title,
      AppTextStyles.body,
      AppTextStyles.label,
    ]) {
      test(style.toString(), () {
        expect(style.fontFamilyFallback, kFontFallback);
      });
    }
  });
}
