import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'text_styles.dart';
import 'tokens.dart';

// ---------------------------------------------------------------------------
// Color schemes
// ---------------------------------------------------------------------------

const ColorScheme _lightScheme = ColorScheme(
  brightness: Brightness.light,
  // Primary
  primary: kLightPrimary,
  onPrimary: kLightOnPrimary,
  primaryContainer: kLightPrimaryContainer,
  onPrimaryContainer: kLightOnPrimaryContainer, // derived
  // Secondary (reuses primary — derived)
  secondary: kLightSecondary,
  onSecondary: kLightOnSecondary,
  secondaryContainer: kLightSecondaryContainer,
  onSecondaryContainer: kLightOnSecondaryContainer,
  // Tertiary (amber accent)
  tertiary: kLightTertiary,
  onTertiary: kLightOnTertiary, // derived
  tertiaryContainer: kLightPrimaryContainer,
  onTertiaryContainer: kLightOnPrimaryContainer,
  // Error
  error: kLightError,
  onError: kLightOnError, // derived
  errorContainer: kLightErrorContainer,
  onErrorContainer: kLightError,
  // Backgrounds and surfaces
  surface: kLightSurface,
  onSurface: kLightTextPrimary,
  onSurfaceVariant: kLightTextSecondary,
  surfaceContainerHighest: kLightSurfaceVariant,
  // Outline
  outline: kLightOutline,
  outlineVariant: kLightOutline,
  // Inverse
  inverseSurface: kDarkSurface,
  onInverseSurface: kDarkTextPrimary,
  inversePrimary: kDarkPrimary,
  shadow: kShadowColor,
  scrim: kScrimColor,
  surfaceTint: kLightPrimary,
);

const ColorScheme _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  // Primary
  primary: kDarkPrimary,
  onPrimary: kDarkOnPrimary,
  primaryContainer: kDarkPrimaryContainer,
  onPrimaryContainer: kDarkOnPrimaryContainer, // derived
  // Secondary (reuses primary — derived)
  secondary: kDarkSecondary,
  onSecondary: kDarkOnSecondary,
  secondaryContainer: kDarkSecondaryContainer,
  onSecondaryContainer: kDarkOnSecondaryContainer,
  // Tertiary (amber accent)
  tertiary: kDarkTertiary,
  onTertiary: kDarkOnTertiary, // derived
  tertiaryContainer: kDarkPrimaryContainer,
  onTertiaryContainer: kDarkOnPrimaryContainer,
  // Error
  error: kDarkError,
  onError: kDarkOnError, // derived
  errorContainer: kDarkErrorContainer,
  onErrorContainer: kDarkError,
  // Backgrounds and surfaces
  surface: kDarkSurface,
  onSurface: kDarkTextPrimary,
  onSurfaceVariant: kDarkTextSecondary,
  surfaceContainerHighest: kDarkSurfaceVariant,
  // Outline
  outline: kDarkOutline,
  outlineVariant: kDarkOutline,
  // Inverse
  inverseSurface: kLightSurface,
  onInverseSurface: kLightTextPrimary,
  inversePrimary: kLightPrimary,
  shadow: kShadowColor,
  scrim: kScrimColor,
  surfaceTint: kDarkPrimary,
);

// ---------------------------------------------------------------------------
// Text theme
// ---------------------------------------------------------------------------

TextTheme _buildTextTheme(Color defaultColor) {
  return TextTheme(
    displayMedium: AppTextStyles.display.copyWith(color: defaultColor),
    headlineSmall: AppTextStyles.headline.copyWith(color: defaultColor),
    titleMedium: AppTextStyles.title.copyWith(color: defaultColor),
    bodyMedium: AppTextStyles.body.copyWith(color: defaultColor),
    labelLarge: AppTextStyles.label.copyWith(color: defaultColor),
  );
}

// ---------------------------------------------------------------------------
// Shared shape tokens
// ---------------------------------------------------------------------------

const _cardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(kRadiusCard)),
);

const _buttonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
);

/// Primary action button style: stadium pill, ≥64 high, soft shadow, primary
/// colors. Export this for widgets to use directly — no widget is built here.
ButtonStyle primaryActionButtonStyle({required ColorScheme scheme}) {
  return FilledButton.styleFrom(
    backgroundColor: scheme.primary,
    foregroundColor: scheme.onPrimary,
    minimumSize: const Size(double.infinity, kPrimaryButtonMinHeight),
    shape: const StadiumBorder(),
    elevation: 4,
    shadowColor: scheme.primary.withValues(
      alpha: kPrimaryButtonShadowAlpha / 255,
    ),
  );
}

// ---------------------------------------------------------------------------
// Component themes
// ---------------------------------------------------------------------------

CardThemeData _cardTheme(ColorScheme scheme) => CardThemeData(
  color: scheme.surface,
  elevation: 0,
  shape: _cardShape,
  margin: EdgeInsets.zero,
);

ChipThemeData _chipTheme(ColorScheme scheme, AppColors appColors) {
  // Dark chips keep their pre-change look exactly: the Material 3 defaults
  // still supply the selected fill and the label color.
  if (scheme.brightness == Brightness.dark) {
    return ChipThemeData(
      backgroundColor: scheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      labelStyle: AppTextStyles.label,
      side: BorderSide.none,
    );
  }

  final TextStyle labelStyle = AppTextStyles.label.copyWith(
    color: WidgetStateColor.resolveWith((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return kLightChipDisabledLabel;
      }
      if (states.contains(WidgetState.selected)) {
        return scheme.onPrimary;
      }
      return scheme.onSurface;
    }),
  );

  return ChipThemeData(
    backgroundColor: scheme.surface,
    selectedColor: scheme.primary,
    disabledColor: kLightBackground,
    checkmarkColor: scheme.onPrimary,
    shape: const StadiumBorder(),
    labelStyle: labelStyle,
    deleteIconColor: labelStyle.color,
    side: WidgetStateBorderSide.resolveWith((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return BorderSide(color: scheme.outline);
      }
      if (states.contains(WidgetState.selected)) {
        return BorderSide(color: scheme.primary);
      }
      return BorderSide(color: appColors.chipBorder);
    }),
  );
}

BottomSheetThemeData _bottomSheetTheme(ColorScheme scheme) =>
    BottomSheetThemeData(
      backgroundColor: scheme.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(kRadiusBottomSheet),
          topRight: Radius.circular(kRadiusBottomSheet),
        ),
      ),
    );

FilledButtonThemeData _filledButtonTheme(ColorScheme scheme) =>
    FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, kMinTouchTarget),
        shape: _buttonShape,
      ),
    );

OutlinedButtonThemeData _outlinedButtonTheme(ColorScheme scheme) =>
    OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, kMinTouchTarget),
        shape: _buttonShape,
      ),
    );

TextButtonThemeData _textButtonTheme(ColorScheme scheme) => TextButtonThemeData(
  style: TextButton.styleFrom(
    minimumSize: const Size(0, kMinTouchTarget),
    shape: _buttonShape,
  ),
);

InputDecorationTheme _inputTheme(ColorScheme scheme) => InputDecorationTheme(
  filled: true,
  fillColor: scheme.surfaceContainerHighest,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
    borderSide: BorderSide.none,
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
    borderSide: BorderSide.none,
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
    borderSide: BorderSide(color: scheme.primary),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
    borderSide: BorderSide(color: scheme.error),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(kRadiusButton)),
    borderSide: BorderSide(color: scheme.error),
  ),
);

SnackBarThemeData _snackBarTheme(ColorScheme scheme) => SnackBarThemeData(
  behavior: SnackBarBehavior.floating,
  backgroundColor: scheme.inverseSurface,
  contentTextStyle: AppTextStyles.body.copyWith(
    color: scheme.onInverseSurface,
  ),
  actionTextColor: scheme.inversePrimary,
  shape: _buttonShape,
);

NavigationBarThemeData _navBarTheme(ColorScheme scheme) =>
    NavigationBarThemeData(
      backgroundColor: scheme.surface,
      elevation: 0,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.all(AppTextStyles.label),
    );

// ---------------------------------------------------------------------------
// Public theme instances
// ---------------------------------------------------------------------------

/// The light [ThemeData] built entirely from design tokens.
final ThemeData lightTheme = _build(Brightness.light);

/// The dark [ThemeData] built entirely from design tokens.
final ThemeData darkTheme = _build(Brightness.dark);

ThemeData _build(Brightness brightness) {
  final scheme = brightness == Brightness.light ? _lightScheme : _darkScheme;
  final appColors = brightness == Brightness.light
      ? AppColors.light
      : AppColors.dark;
  final textColor = brightness == Brightness.light
      ? kLightTextPrimary
      : kDarkTextPrimary;
  final background = brightness == Brightness.light
      ? kLightBackground
      : kDarkBackground;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    textTheme: _buildTextTheme(textColor),
    extensions: [appColors],
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    cardTheme: _cardTheme(scheme),
    chipTheme: _chipTheme(scheme, appColors),
    bottomSheetTheme: _bottomSheetTheme(scheme),
    filledButtonTheme: _filledButtonTheme(scheme),
    outlinedButtonTheme: _outlinedButtonTheme(scheme),
    textButtonTheme: _textButtonTheme(scheme),
    inputDecorationTheme: _inputTheme(scheme),
    navigationBarTheme: _navBarTheme(scheme),
    snackBarTheme: _snackBarTheme(scheme),
  );
}
