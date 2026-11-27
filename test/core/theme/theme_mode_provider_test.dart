@Timeout(Duration(seconds: 20))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/theme_mode_provider.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/setting_keys.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';

void main() {
  late StreamController<AppSettings> controller;
  late ProviderContainer container;

  setUp(() {
    // Broadcast so closing the controller also completes when a test never
    // attaches a listener (a single-subscription controller would leave
    // `close()` pending and hang the teardown).
    controller = StreamController<AppSettings>.broadcast();
    container = ProviderContainer(
      overrides: [appSettingsProvider.overrideWith((ref) => controller.stream)],
    );
    addTearDown(controller.close);
    addTearDown(container.dispose);
  });

  test('defaults to ThemeMode.system while the settings load', () {
    expect(container.read(themeModeProvider), ThemeMode.system);
  });

  test('follows the theme_mode setting to dark and back to light', () async {
    final List<ThemeMode> emitted = <ThemeMode>[];
    container.listen(themeModeProvider, (_, ThemeMode next) {
      emitted.add(next);
    }, fireImmediately: true);

    controller.add(
      AppSettings.defaults().copyWith(themeMode: AppThemeMode.dark),
    );
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.dark);

    controller.add(
      AppSettings.defaults().copyWith(themeMode: AppThemeMode.light),
    );
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.light);

    expect(emitted, <ThemeMode>[
      ThemeMode.system,
      ThemeMode.dark,
      ThemeMode.light,
    ]);
  });

  test(
    'a stored value that is not system/light/dark falls back to system',
    () async {
      container.listen(themeModeProvider, (_, __) {});
      controller.add(
        AppSettings.fromRows(<String, String>{SettingKeys.themeMode: 'neon'})
            .copyWith(themeMode: AppThemeMode.fromStored('neon')),
      );
      await pumpEventQueue();
      expect(container.read(themeModeProvider), ThemeMode.system);
    },
  );

  test('a settings read error falls back to system', () async {
    container.listen(themeModeProvider, (_, __) {});
    controller.addError(StateError('settings unavailable'));
    await pumpEventQueue();
    expect(container.read(themeModeProvider), ThemeMode.system);
  });

  test('maps every stored mode explicitly', () {
    expect(themeModeFromSetting(AppThemeMode.system), ThemeMode.system);
    expect(themeModeFromSetting(AppThemeMode.light), ThemeMode.light);
    expect(themeModeFromSetting(AppThemeMode.dark), ThemeMode.dark);
  });

  test('maps every ThemeMode back to the stored enum', () {
    expect(appThemeModeFromThemeMode(ThemeMode.system), AppThemeMode.system);
    expect(appThemeModeFromThemeMode(ThemeMode.light), AppThemeMode.light);
    expect(appThemeModeFromThemeMode(ThemeMode.dark), AppThemeMode.dark);
  });
}
