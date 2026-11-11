/// How the app picks light or dark mode (functional spec §9.7 FR-SET-7,
/// UI spec §2.6).
///
/// Deliberately not Flutter's `ThemeMode`: the domain layer must stay free of
/// Flutter imports (functional spec §6). The tiny mapper to `ThemeMode` lives
/// in `presentation/` (T-34 wires it into `MaterialApp`).
enum AppThemeMode {
  system('system'),
  light('light'),
  dark('dark');

  const AppThemeMode(this.storedValue);

  /// The string stored in the `theme_mode` settings row.
  final String storedValue;

  /// Parses a stored string, or returns [system] for anything unknown.
  static AppThemeMode fromStored(String value) {
    for (final AppThemeMode mode in values) {
      if (mode.storedValue == value) return mode;
    }
    return AppThemeMode.system;
  }
}
