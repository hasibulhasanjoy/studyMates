import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/domain/app_theme_mode.dart';
import '../../features/settings/presentation/settings_providers.dart';

/// Maps the stored [AppThemeMode] to Flutter's [ThemeMode].
///
/// Unknown stored strings were already normalised to
/// [AppThemeMode.system] by `AppThemeMode.fromStored`, so this mapping is
/// total.
ThemeMode themeModeFromSetting(AppThemeMode mode) {
  return switch (mode) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };
}

/// Maps Flutter's [ThemeMode] back to the stored [AppThemeMode] when the
/// Settings screen reports a new Theme selection.
AppThemeMode appThemeModeFromThemeMode(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.system => AppThemeMode.system,
    ThemeMode.light => AppThemeMode.light,
    ThemeMode.dark => AppThemeMode.dark,
  };
}

/// The current [ThemeMode], derived from the `theme_mode` setting stream
/// (T-34).
///
/// While the settings load, or when reading them fails, the app stays on
/// [ThemeMode.system]. `MaterialApp` watches this provider, so changing the
/// Theme row applies immediately app-wide.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return themeModeFromSetting(ref.watch(appThemeModeProvider));
});
