import 'package:flutter/material.dart';

import 'tokens.dart';

/// A [ThemeExtension] that carries semantic colors not present in [ColorScheme].
///
/// Access via [context.appColors]:
/// ```dart
/// final colors = context.appColors;
/// Icon(Icons.check, color: colors.success)
/// ```
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.success,
    required this.warning,
    required this.textSecondary,
    required this.chipBorder,
    required this.chipTonalFill,
    required this.chipTonalLabel,
  });

  final Color success;
  final Color warning;
  final Color textSecondary;

  /// Border of an unselected light-theme chip.
  final Color chipBorder;

  /// Fill of an active-with-value filter chip and a Recent chip.
  final Color chipTonalFill;

  /// Label (and Recent-chip border tint) of the tonal chip styles.
  final Color chipTonalLabel;

  /// Light-theme instance.
  static const AppColors light = AppColors(
    success: kLightSuccess,
    warning: kLightWarning,
    textSecondary: kLightTextSecondary,
    chipBorder: kLightChipBorder,
    chipTonalFill: kLightChipTonalFill,
    chipTonalLabel: kLightChipTonalLabel,
  );

  /// Dark-theme instance.
  static const AppColors dark = AppColors(
    success: kDarkSuccess,
    warning: kDarkWarning,
    textSecondary: kDarkTextSecondary,
    chipBorder: kDarkChipBorder,
    chipTonalFill: kDarkChipTonalFill,
    chipTonalLabel: kDarkChipTonalLabel,
  );

  @override
  AppColors copyWith({
    Color? success,
    Color? warning,
    Color? textSecondary,
    Color? chipBorder,
    Color? chipTonalFill,
    Color? chipTonalLabel,
  }) {
    return AppColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      textSecondary: textSecondary ?? this.textSecondary,
      chipBorder: chipBorder ?? this.chipBorder,
      chipTonalFill: chipTonalFill ?? this.chipTonalFill,
      chipTonalLabel: chipTonalLabel ?? this.chipTonalLabel,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      chipBorder: Color.lerp(chipBorder, other.chipBorder, t)!,
      chipTonalFill: Color.lerp(chipTonalFill, other.chipTonalFill, t)!,
      chipTonalLabel: Color.lerp(chipTonalLabel, other.chipTonalLabel, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppColors &&
          success == other.success &&
          warning == other.warning &&
          textSecondary == other.textSecondary &&
          chipBorder == other.chipBorder &&
          chipTonalFill == other.chipTonalFill &&
          chipTonalLabel == other.chipTonalLabel;

  @override
  int get hashCode => Object.hash(
    success,
    warning,
    textSecondary,
    chipBorder,
    chipTonalFill,
    chipTonalLabel,
  );
}

/// Convenient accessor for [AppColors] from any [BuildContext].
extension AppColorsX on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}
