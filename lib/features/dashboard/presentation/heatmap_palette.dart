/// Month heatmap palette (ticket T-30, UI spec §5.8 Month).
///
/// The only place that maps an intensity level to a colour. Pure functions
/// over a [ColorScheme], so the rules are unit-testable and the widget stays
/// free of colour logic.
library;

import 'package:flutter/material.dart';

/// Blend steps for levels 0..4 from the base cell colour to the active one.
const List<double> kHeatmapLevelSteps = <double>[0.0, 0.25, 0.5, 0.75, 1.0];

/// The highest heatmap level.
const int kHeatmapMaxLevel = 4;

int _clampLevel(int level) {
  if (level < 0) return 0;
  if (level > kHeatmapMaxLevel) return kHeatmapMaxLevel;
  return level;
}

/// Background colour of a heatmap cell at [level] (0..4).
///
/// Level 0 is exactly the base surface colour (an empty day); level 4 is
/// exactly the primary colour (the busiest day). Intermediate levels blend
/// between them, which is darker indigo in light mode and brighter indigo in
/// dark mode. Out-of-range levels are clamped.
Color heatmapCellColor(ColorScheme scheme, int level) {
  final Color base = scheme.surfaceContainerHighest;
  final int clamped = _clampLevel(level);
  if (clamped == 0) return base;
  if (clamped == kHeatmapMaxLevel) return scheme.primary;
  return Color.lerp(base, scheme.primary, kHeatmapLevelSteps[clamped]) ?? base;
}

/// Text colour for the day number at [level] (0..4).
///
/// Levels 3 and 4 use `onPrimary`, the lighter levels use `onSurface`.
Color heatmapTextColor(ColorScheme scheme, int level) {
  return _clampLevel(level) >= 3 ? scheme.onPrimary : scheme.onSurface;
}
