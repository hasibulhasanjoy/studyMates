/// Colour helpers for subjects (functional spec FR-SUB-7, UI §2.2).
library;

///
/// A [Plan] owns a colour. A [Subject] inherits its plan's colour by default
/// (a lighter or darker shade) and may override it with its own.
///
/// Pure arithmetic: no Flutter imports, so it can be unit-tested directly.

/// Returns the display colour of a subject.
///
/// When [subjectColor] is set it wins; otherwise the plan colour is shaded:
/// a dark plan colour is lightened, a light one is darkened, so the subject
/// always reads against its plan.
int subjectDisplayColor(int? planColor, int? subjectColor) {
  if (subjectColor != null) return subjectColor;
  if (planColor == null) return 0xFF5B5BD6; // Indigo, same as the default plan
  return _shade(planColor);
}

/// Shades [color]: lightens a dark colour, darkens a light one.
///
/// Scales each channel toward the opposite end of the luminance range so the
/// hue is preserved and the result stays readable next to its plan colour in
/// both themes.
int _shade(int color) {
  final r = (color >> 16) & 0xFF;
  final g = (color >> 8) & 0xFF;
  final b = color & 0xFF;
  final max = [r, g, b].reduce((a, b) => a > b ? a : b);
  final luminance = max / 255.0;

  // Shift toward the opposite end of the luminance range.
  final target = luminance > 0.5 ? 0.35 : 0.75;
  final scale = target / luminance;

  return (0xFF << 24) |
      ((r * scale).round().clamp(0, 255) << 16) |
      ((g * scale).round().clamp(0, 255) << 8) |
      ((b * scale).round().clamp(0, 255));
}
