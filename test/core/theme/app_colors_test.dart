import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/tokens.dart';

void main() {
  group('AppColors light instance', () {
    test('success matches kLightSuccess', () {
      expect(AppColors.light.success, kLightSuccess);
    });
    test('warning matches kLightWarning', () {
      expect(AppColors.light.warning, kLightWarning);
    });
    test('textSecondary matches kLightTextSecondary', () {
      expect(AppColors.light.textSecondary, kLightTextSecondary);
    });
  });

  group('AppColors dark instance', () {
    test('success matches kDarkSuccess', () {
      expect(AppColors.dark.success, kDarkSuccess);
    });
    test('warning matches kDarkWarning', () {
      expect(AppColors.dark.warning, kDarkWarning);
    });
    test('textSecondary matches kDarkTextSecondary', () {
      expect(AppColors.dark.textSecondary, kDarkTextSecondary);
    });
  });

  group('copyWith', () {
    test('copies all fields unchanged when no args', () {
      final original = AppColors.light;
      final copy = original.copyWith();
      expect(copy, original);
    });

    test('overrides success when provided', () {
      final original = AppColors.light;
      final copy = original.copyWith(success: Colors.red);
      expect(copy.success, Colors.red);
      expect(copy.warning, original.warning);
      expect(copy.textSecondary, original.textSecondary);
    });

    test('overrides warning when provided', () {
      final original = AppColors.light;
      final copy = original.copyWith(warning: Colors.orange);
      expect(copy.warning, Colors.orange);
      expect(copy.success, original.success);
      expect(copy.textSecondary, original.textSecondary);
    });

    test('overrides textSecondary when provided', () {
      final original = AppColors.light;
      final copy = original.copyWith(textSecondary: Colors.grey);
      expect(copy.textSecondary, Colors.grey);
      expect(copy.success, original.success);
      expect(copy.warning, original.warning);
    });
  });

  group('lerp', () {
    test('lerps success between light and dark', () {
      final result = AppColors.light.lerp(AppColors.dark, 0.5);
      expect(result.success, Color.lerp(kLightSuccess, kDarkSuccess, 0.5));
    });

    test('lerps warning between light and dark', () {
      final result = AppColors.light.lerp(AppColors.dark, 0.5);
      expect(result.warning, Color.lerp(kLightWarning, kDarkWarning, 0.5));
    });

    test('lerps textSecondary between light and dark', () {
      final result = AppColors.light.lerp(AppColors.dark, 0.5);
      expect(
        result.textSecondary,
        Color.lerp(kLightTextSecondary, kDarkTextSecondary, 0.5),
      );
    });

    test('returns self when other is null', () {
      expect(AppColors.light.lerp(null, 0.5), AppColors.light);
    });
  });

  group('equality', () {
    test('light instances are equal', () {
      expect(AppColors.light, AppColors.light);
    });
    test('dark instances are equal', () {
      expect(AppColors.dark, AppColors.dark);
    });
    test('light and dark are not equal', () {
      expect(AppColors.light, isNot(AppColors.dark));
    });
  });
}
