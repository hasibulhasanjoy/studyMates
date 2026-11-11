import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/theme/app_theme.dart';

void main() {
  group('light palette via ThemeData', () {
    late ColorScheme s;

    setUp(() {
      s = lightTheme.colorScheme;
    });

    test('primary roles match spec §2.1', () {
      expect(s.primary, kLightPrimary);
      expect(s.onPrimary, kLightOnPrimary);
      expect(s.primaryContainer, kLightPrimaryContainer);
      expect(s.onPrimaryContainer, kLightOnPrimaryContainer);
    });

    test('tertiary / accent matches spec §2.1', () {
      expect(s.tertiary, kLightTertiary);
      expect(s.onTertiary, kLightOnTertiary);
    });

    test('background and surface roles match spec §2.1', () {
      expect(s.surface, kLightSurface);
      expect(s.surfaceContainerHighest, kLightSurfaceVariant);
    });

    test('text roles match spec §2.1', () {
      expect(s.onSurface, kLightTextPrimary);
      expect(s.onSurfaceVariant, kLightTextSecondary);
    });

    test('outline roles match spec §2.1', () {
      expect(s.outline, kLightOutline);
      expect(s.outlineVariant, kLightOutline);
    });

    test('brightness is light', () {
      expect(s.brightness, Brightness.light);
    });
  });

  group('dark palette via ThemeData', () {
    late ColorScheme s;

    setUp(() {
      s = darkTheme.colorScheme;
    });

    test('primary roles match spec §2.1', () {
      expect(s.primary, kDarkPrimary);
      expect(s.onPrimary, kDarkOnPrimary);
      expect(s.primaryContainer, kDarkPrimaryContainer);
      expect(s.onPrimaryContainer, kDarkOnPrimaryContainer);
    });

    test('tertiary / accent matches spec §2.1', () {
      expect(s.tertiary, kDarkTertiary);
      expect(s.onTertiary, kDarkOnTertiary);
    });

    test('background and surface roles match spec §2.1', () {
      expect(s.surface, kDarkSurface);
      expect(s.surfaceContainerHighest, kDarkSurfaceVariant);
    });

    test('text roles match spec §2.1', () {
      expect(s.onSurface, kDarkTextPrimary);
      expect(s.onSurfaceVariant, kDarkTextSecondary);
    });

    test('outline roles match spec §2.1', () {
      expect(s.outline, kDarkOutline);
      expect(s.outlineVariant, kDarkOutline);
    });

    test('brightness is dark', () {
      expect(s.brightness, Brightness.dark);
    });
  });

  group('secondary reuses primary', () {
    test('light', () {
      final s = lightTheme.colorScheme;
      expect(s.secondary, s.primary);
      expect(s.onSecondary, s.onPrimary);
      expect(s.secondaryContainer, s.primaryContainer);
      expect(s.onSecondaryContainer, s.onPrimaryContainer);
    });
    test('dark', () {
      final s = darkTheme.colorScheme;
      expect(s.secondary, s.primary);
      expect(s.onSecondary, s.onPrimary);
      expect(s.secondaryContainer, s.primaryContainer);
      expect(s.onSecondaryContainer, s.onPrimaryContainer);
    });
  });
}
