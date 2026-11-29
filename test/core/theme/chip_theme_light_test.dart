import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/core/theme/tokens.dart';

/// WCAG relative luminance of a single sRGB channel (0..1).
double _linearize(double channel) {
  if (channel <= 0.03928) return channel / 12.92;
  return math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  return 0.2126 * _linearize(color.r) +
      0.7152 * _linearize(color.g) +
      0.0722 * _linearize(color.b);
}

/// WCAG contrast ratio between two opaque colors.
double contrastRatio(Color a, Color b) {
  final double la = _relativeLuminance(a);
  final double lb = _relativeLuminance(b);
  final double lighter = math.max(la, lb);
  final double darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

Color? _labelColor(ThemeData theme, Set<WidgetState> states) {
  return WidgetStateProperty.resolveAs<Color?>(
    theme.chipTheme.labelStyle?.color,
    states,
  );
}

BorderSide? _side(ThemeData theme, Set<WidgetState> states) {
  return WidgetStateProperty.resolveAs<BorderSide?>(
    theme.chipTheme.side,
    states,
  );
}

void main() {
  group('light chip contrast', () {
    test('unselected border vs surface is at least 3.0', () {
      expect(
        contrastRatio(kLightChipBorder, kLightSurface),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('unselected label vs surface is at least 7.0', () {
      expect(
        contrastRatio(kLightTextPrimary, kLightSurface),
        greaterThanOrEqualTo(7.0),
      );
    });

    test('selected label vs primary is at least 4.5', () {
      expect(
        contrastRatio(kLightOnPrimary, kLightPrimary),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('tonal label vs tonal fill is at least 4.5', () {
      expect(
        contrastRatio(kLightChipTonalLabel, kLightChipTonalFill),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('light chip theme', () {
    late ChipThemeData chip;

    setUp(() {
      chip = lightTheme.chipTheme;
    });

    test('unselected fill is surface and selected fill is primary', () {
      expect(chip.backgroundColor, kLightSurface);
      expect(chip.selectedColor, kLightPrimary);
    });

    test('unselected chip is outlined with a dark label', () {
      expect(_side(lightTheme, <WidgetState>{}), BorderSide(color: kLightChipBorder));
      expect(_labelColor(lightTheme, <WidgetState>{}), kLightTextPrimary);
    });

    test('selected chip is filled with a white label', () {
      expect(
        _side(lightTheme, <WidgetState>{WidgetState.selected}),
        BorderSide(color: kLightPrimary),
      );
      expect(
        _labelColor(lightTheme, <WidgetState>{WidgetState.selected}),
        kLightOnPrimary,
      );
      expect(chip.checkmarkColor, kLightOnPrimary);
    });

    test('disabled chip uses the quiet light colors', () {
      expect(chip.disabledColor, kLightBackground);
      expect(
        _side(lightTheme, <WidgetState>{WidgetState.disabled}),
        BorderSide(color: kLightOutline),
      );
      expect(
        _labelColor(lightTheme, <WidgetState>{WidgetState.disabled}),
        kLightChipDisabledLabel,
      );
    });
  });

  group('dark chip theme regression', () {
    test('chip theme values are the pre-change dark values', () {
      final ChipThemeData chip = darkTheme.chipTheme;
      expect(chip.backgroundColor, const Color(0xFF232640));
      // The dark theme never set a selected color; Material 3 resolves it
      // to secondaryContainer (#3A3A9E), exactly as before this change.
      expect(chip.selectedColor, isNull);
      expect(darkTheme.colorScheme.secondaryContainer, const Color(0xFF3A3A9E));
      expect(chip.side, BorderSide.none);
      // No explicit label color, exactly as before this change.
      expect(chip.labelStyle, AppTextStyles.label);
    });

    testWidgets('a selected dark chip still paints #3A3A9E with no border', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: Center(
              child: FilterChip(
                label: const Text('Plan'),
                selected: true,
                showCheckmark: false,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      final Ink ink = tester.widget<Ink>(
        find
            .descendant(
              of: find.byType(FilterChip),
              matching: find.byType(Ink),
            )
            .first,
      );
      final ShapeDecoration decoration = ink.decoration! as ShapeDecoration;
      expect(decoration.color, const Color(0xFF3A3A9E));
      expect(
        (decoration.shape as OutlinedBorder).side.style,
        BorderStyle.none,
      );
    });
  });
}