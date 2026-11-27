import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';

void main() {
  group('G. Providers', () {
    test(
      'keepScreenOnProvider does NOT notify when theme_mode changes',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await db.doWhenOpened((_) async {});

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        // Prime the dependency chain by reading once (this makes providers
        // actually watch their dependencies instead of lazily reading).
        // ignore: unused_local_variable
        final _ = container.read(appSettingsProvider);

        final keepNotifications = <int>[];
        final themeNotifications = <int>[];

        container.listen(
          keepScreenOnProvider,
          (_, __) => keepNotifications.add(1),
        );
        container.listen(
          appThemeModeProvider,
          (_, __) => themeNotifications.add(1),
        );

        // Seed initial values so both start at non-default
        await container.read(settingsRepositoryProvider).setKeepScreenOn(false);
        await container
            .read(settingsRepositoryProvider)
            .setThemeMode(AppThemeMode.dark);

        // Wait for streams to emit
        await Future<void>.delayed(const Duration(milliseconds: 50));

        keepNotifications.clear();
        themeNotifications.clear();

        // Change ONLY theme_mode
        await container
            .read(settingsRepositoryProvider)
            .setThemeMode(AppThemeMode.light);

        await Future<void>.delayed(const Duration(milliseconds: 50));

        // keepScreenOn must NOT have been notified
        expect(
          keepNotifications,
          isEmpty,
          reason: 'keepScreenOn should not rebuild when theme changes',
        );
        // themeMode MUST have been notified
        expect(
          themeNotifications.isNotEmpty,
          isTrue,
          reason: 'themeMode should rebuild when it changes',
        );
      },
    );

    test('onboardingDoneOrNullProvider tracks the stored flag', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.doWhenOpened((_) async {});

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // ignore: unused_local_variable
      final _ = container.read(appSettingsProvider);

      bool? value;
      container.listen(
        onboardingDoneOrNullProvider,
        (_, next) => value = next,
        fireImmediately: true,
      );

      await container.read(settingsRepositoryProvider).setOnboardingDone(true);
      for (int i = 0; i < 100; i++) {
        if (value == true) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(value, isTrue);
    });

    test('keepScreenOnProvider DOES notify when its own key changes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.doWhenOpened((_) async {});

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      // Prime the dependency chain
      // ignore: unused_local_variable
      final _ = container.read(appSettingsProvider);

      final notifications = <int>[];
      container.listen(keepScreenOnProvider, (_, __) => notifications.add(1));

      await container.read(settingsRepositoryProvider).setKeepScreenOn(false);
      await container
          .read(settingsRepositoryProvider)
          .setThemeMode(AppThemeMode.dark);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      notifications.clear();

      await container.read(settingsRepositoryProvider).setKeepScreenOn(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        notifications.isNotEmpty,
        isTrue,
        reason: 'keepScreenOn should rebuild when it changes',
      );
    });
  });
}
