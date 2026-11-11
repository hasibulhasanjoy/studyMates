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
  });

  final Color success;
  final Color warning;
  final Color textSecondary;

  /// Light-theme instance.
  static const AppColors light = AppColors(
    success: kLightSuccess,
    warning: kLightWarning,
    textSecondary: kLightTextSecondary,
  );

  /// Dark-theme instance.
  static const AppColors dark = AppColors(
    success: kDarkSuccess,
    warning: kDarkWarning,
    textSecondary: kDarkTextSecondary,
  );

  @override
  AppColors copyWith({
    Color? success,
    Color? warning,
    Color? textSecondary,
  }) {
    return AppColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      textSecondary: textSecondary ?? this.textSecondary,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppColors &&
          success == other.success &&
          warning == other.warning &&
          textSecondary == other.textSecondary;

  @override
  int get hashCode => Object.hash(success, warning, textSecondary);
}

/// Convenient accessor for [AppColors] from any [BuildContext].
extension AppColorsX on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}
