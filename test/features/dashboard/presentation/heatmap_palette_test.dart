@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/dashboard/presentation/heatmap_palette.dart';

double distance(Color a, Color b) {
  return (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
}

void expectScheme(ColorScheme scheme, String name) {
  final Color base = scheme.surfaceContainerHighest;

  expect(
    heatmapCellColor(scheme, 0),
    base,
    reason: '$name level 0 must be the base colour exactly',
  );
  expect(
    heatmapCellColor(scheme, 4),
    scheme.primary,
    reason: '$name level 4 must be the primary colour exactly',
  );

  double previous = distance(heatmapCellColor(scheme, 0), base);
  for (int level = 1; level <= 4; level++) {
    final double current = distance(heatmapCellColor(scheme, level), base);
    expect(
      current,
      greaterThan(previous),
      reason: '$name level $level must move further from the base colour',
    );
    previous = current;
  }

  for (int level = 0; level <= 2; level++) {
    expect(
      heatmapTextColor(scheme, level),
      scheme.onSurface,
      reason: '$name text colour at level $level',
    );
  }
  for (int level = 3; level <= 4; level++) {
    expect(
      heatmapTextColor(scheme, level),
      scheme.onPrimary,
      reason: '$name text colour at level $level',
    );
  }

  expect(heatmapCellColor(scheme, -1), heatmapCellColor(scheme, 0));
  expect(heatmapCellColor(scheme, 9), heatmapCellColor(scheme, 4));
  expect(heatmapTextColor(scheme, -1), heatmapTextColor(scheme, 0));
  expect(heatmapTextColor(scheme, 9), heatmapTextColor(scheme, 4));
}

void main() {
  test('light theme levels blend from the base colour to primary', () {
    final ColorScheme scheme = lightTheme.colorScheme;
    expect(scheme.brightness, Brightness.light);
    expectScheme(scheme, 'light');
  });

  test('dark theme levels blend from the base colour to primary', () {
    final ColorScheme scheme = darkTheme.colorScheme;
    expect(scheme.brightness, Brightness.dark);
    expectScheme(scheme, 'dark');
  });

  test('level 0 is the exact surface token used by chips and inputs', () {
    expect(
      heatmapCellColor(lightTheme.colorScheme, 0),
      lightTheme.colorScheme.surfaceContainerHighest,
    );
    expect(
      heatmapCellColor(darkTheme.colorScheme, 0),
      darkTheme.colorScheme.surfaceContainerHighest,
    );
  });
}
