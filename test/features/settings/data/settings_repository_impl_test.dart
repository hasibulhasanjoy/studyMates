import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/invalid_setting_exception.dart';
import 'package:studymates/features/settings/domain/setting_keys.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';

import '../../../support/session_seed.dart';

AppDatabase _freshDb() {
  final db = AppDatabase(NativeDatabase.memory());
  return db;
}

void main() {
  group('C. Fresh DB', () {
    test('read() returns all defaults', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      final settings = await repo.read();
      expect(settings, AppSettings.defaults());
    });

    test('the settings table is still empty after read()', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.read();
      final rows = await db.select(db.settings).get();
      expect(rows, isEmpty);
    });
  });

  group('D. Round trip', () {
    test('setDayStartMinutes writes and read() returns it', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(240);
      expect((await repo.read()).dayStartMinutes, 240);
    });

    test('day start boundaries 0 and 1439 are accepted', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(0);
      expect((await repo.read()).dayStartMinutes, 0);

      await repo.setDayStartMinutes(1439);
      expect((await repo.read()).dayStartMinutes, 1439);
    });

    test('setUnfinishedThresholdHours round trips', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setUnfinishedThresholdHours(12);
      expect((await repo.read()).unfinishedThresholdHours, 12);
    });

    test('setAutoStopHours round trips', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setAutoStopHours(4);
      expect((await repo.read()).autoStopHours, 4);
    });

    test('setMinSessionSeconds round trips', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setMinSessionSeconds(0);
      expect((await repo.read()).minSessionSeconds, 0);
    });

    test('setThemeMode round trips all modes', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setThemeMode(AppThemeMode.dark);
      expect((await repo.read()).themeMode, AppThemeMode.dark);

      await repo.setThemeMode(AppThemeMode.light);
      expect((await repo.read()).themeMode, AppThemeMode.light);

      await repo.setThemeMode(AppThemeMode.system);
      expect((await repo.read()).themeMode, AppThemeMode.system);
    });

    test('setKeepScreenOn round trips', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setKeepScreenOn(false);
      expect((await repo.read()).keepScreenOn, isFalse);
    });

    test('setOnboardingDone round trips', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setOnboardingDone(true);
      expect((await repo.read()).onboardingDone, isTrue);
    });

    test('setLastUsed with null subject keeps the plan', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setLastUsed(planId: 'p1', subjectId: 's1');
      expect((await repo.read()).lastPlanId, 'p1');
      expect((await repo.read()).lastSubjectId, 's1');

      await repo.setLastUsed(planId: 'p2', subjectId: null);
      expect((await repo.read()).lastPlanId, 'p2');
      expect((await repo.read()).lastSubjectId, isNull);
    });

    test(
      'setLastUsed(subjectId: null) removes the last_subject_id row',
      () async {
        final db = _freshDb();
        addTearDown(db.close);
        final repo = SettingsRepositoryImpl(db);
        await db.doWhenOpened((_) async {});

        await repo.setLastUsed(planId: 'p1', subjectId: 's1');
        await repo.setLastUsed(planId: 'p1', subjectId: null);

        final rows = await db.select(db.settings).get();
        final lastSubjectRows = rows
            .where((r) => r.key == SettingKeys.lastSubjectId)
            .toList();
        expect(
          lastSubjectRows,
          isEmpty,
          reason: 'last_subject_id row must be deleted',
        );
        expect((await repo.read()).lastSubjectId, isNull);
      },
    );

    test(
      'all setters together: only the set values differ from defaults',
      () async {
        final db = _freshDb();
        addTearDown(db.close);
        final repo = SettingsRepositoryImpl(db);
        await db.doWhenOpened((_) async {});

        await repo.setDayStartMinutes(300);
        await repo.setUnfinishedThresholdHours(10);
        await repo.setAutoStopHours(2);
        await repo.setMinSessionSeconds(90);
        await repo.setLastUsed(planId: 'proj-1', subjectId: 'sub-1');
        await repo.setThemeMode(AppThemeMode.dark);
        await repo.setKeepScreenOn(false);
        await repo.setOnboardingDone(true);

        final settings = await repo.read();
        expect(settings.dayStartMinutes, 300);
        expect(settings.unfinishedThresholdHours, 10);
        expect(settings.autoStopHours, 2);
        expect(settings.minSessionSeconds, 90);
        expect(settings.lastPlanId, 'proj-1');
        expect(settings.lastSubjectId, 'sub-1');
        expect(settings.themeMode, AppThemeMode.dark);
        expect(settings.keepScreenOn, isFalse);
        expect(settings.onboardingDone, isTrue);
      },
    );
  });

  group('E. Validation', () {
    test('day start -1 throws and leaves the stored value unchanged', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(240);
      expect(
        () => repo.setDayStartMinutes(-1),
        throwsA(isA<InvalidSettingException>()),
      );
      expect((await repo.read()).dayStartMinutes, 240);
    });

    test(
      'day start 1440 throws and leaves the stored value unchanged',
      () async {
        final db = _freshDb();
        addTearDown(db.close);
        final repo = SettingsRepositoryImpl(db);
        await db.doWhenOpened((_) async {});

        await repo.setDayStartMinutes(240);
        expect(
          () => repo.setDayStartMinutes(1440),
          throwsA(isA<InvalidSettingException>()),
        );
        expect((await repo.read()).dayStartMinutes, 240);
      },
    );

    test('unfinished threshold 0 throws', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      expect(
        () => repo.setUnfinishedThresholdHours(0),
        throwsA(isA<InvalidSettingException>()),
      );
    });

    test('negative unfinished threshold throws', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      expect(
        () => repo.setUnfinishedThresholdHours(-3),
        throwsA(isA<InvalidSettingException>()),
      );
    });

    test('negative auto-stop hours throws', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      expect(
        () => repo.setAutoStopHours(-1),
        throwsA(isA<InvalidSettingException>()),
      );
    });

    test('negative min session seconds throws', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      expect(
        () => repo.setMinSessionSeconds(-5),
        throwsA(isA<InvalidSettingException>()),
      );
    });

    test('exception message mentions the key and the valid range', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      try {
        await repo.setDayStartMinutes(-1);
        fail('expected InvalidSettingException');
      } on InvalidSettingException catch (e) {
        expect(e.key, SettingKeys.dayStartMinutes);
        expect(e.message, contains('0'));
        expect(e.message, contains('1439'));
      }
    });
  });

  group('F. Streams', () {
    test('watch() emits defaults first', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      final emissions = <AppSettings>[];
      repo.watch().listen(emissions.add);
      await Future<void>.delayed(Duration.zero);

      expect(emissions.length, 1);
      expect(emissions.first, AppSettings.defaults());
    });

    test('watch() emits after setDayStartMinutes', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      final emissions = <AppSettings>[];
      repo.watch().listen(emissions.add);
      await Future<void>.delayed(Duration.zero);
      emissions.clear();

      await repo.setDayStartMinutes(240);
      await Future<void>.delayed(Duration.zero);

      expect(emissions.length, 1);
      expect(emissions.first.dayStartMinutes, 240);
    });

    test('watch() does not emit duplicate for the same value', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      final emissions = <AppSettings>[];
      repo.watch().listen(emissions.add);
      await Future<void>.delayed(Duration.zero);
      emissions.clear();

      // Write two distinct values
      await repo.setDayStartMinutes(300);
      await repo.setDayStartMinutes(300); // same value again
      await Future<void>.delayed(Duration.zero);

      // distinct() collapses the duplicate: only one emission for 300
      expect(emissions.length, 1);
      expect(emissions.first.dayStartMinutes, 300);
    });

    test(
      'watch() emits only once after setLastUsed (one transaction)',
      () async {
        final db = _freshDb();
        addTearDown(db.close);
        final repo = SettingsRepositoryImpl(db);
        await db.doWhenOpened((_) async {});

        final emissions = <AppSettings>[];
        repo.watch().listen(emissions.add);
        await Future<void>.delayed(Duration.zero);
        emissions.clear();

        await repo.setLastUsed(planId: 'proj-1', subjectId: 'sub-1');
        await Future<void>.delayed(Duration.zero);

        expect(emissions.length, 1);
        expect(emissions.first.lastPlanId, 'proj-1');
        expect(emissions.first.lastSubjectId, 'sub-1');
      },
    );
  });

  group('G. Restore defaults', () {
    test('returns all seven resettable accessors to their defaults', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(240);
      await repo.setThemeMode(AppThemeMode.dark);
      await repo.setKeepScreenOn(false);
      await repo.setShowTimerNotification(false);
      await repo.setUnfinishedThresholdHours(16);
      await repo.setAutoStopHours(4);
      await repo.setMinSessionSeconds(120);
      expect(appSettingsAtDefaults(await repo.read()), isFalse);

      await repo.restoreDefaults();

      expect(await repo.read(), AppSettings.defaults());
      final List<SettingRow> rows = await db.select(db.settings).get();
      expect(
        rows.where((SettingRow r) => kResettableSettingKeys.contains(r.key)),
        isEmpty,
        reason:
            'restore deletes the resettable rows instead of writing defaults',
      );
    });

    test('excluded keys keep their values and timestamps', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(240);
      await repo.setLastUsed(planId: 'plan-1', subjectId: 'subject-1');
      await repo.setOnboardingDone(true);
      await repo.setNotificationPermissionAsked(true);
      await repo.setNotificationHintDismissed(true);

      final List<SettingRow> before = await db.select(db.settings).get();
      final Map<String, SettingRow> excludedBefore = <String, SettingRow>{
        for (final SettingRow row in before)
          if (!kResettableSettingKeys.contains(row.key)) row.key: row,
      };

      await repo.restoreDefaults();

      final List<SettingRow> after = await db.select(db.settings).get();
      final Map<String, SettingRow> excludedAfter = <String, SettingRow>{
        for (final SettingRow row in after)
          if (!kResettableSettingKeys.contains(row.key)) row.key: row,
      };
      expect(excludedAfter, excludedBefore);
      expect(excludedAfter[SettingKeys.lastPlanId]?.value, 'plan-1');
      expect(excludedAfter[SettingKeys.lastSubjectId]?.value, 'subject-1');
      expect(excludedAfter[SettingKeys.onboardingDone]?.value, 'true');
      expect(appSettingsAtDefaults(await repo.read()), isTrue);
    });

    test('plans, subjects, sessions and segments are untouched', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});
      final String planId = await defaultPlanId(db);
      await seedPlan(db, id: 'extra-plan', name: 'Interview Prep');
      await seedSubject(db, id: 'subject-1', planId: planId);
      await seedSession(
        db,
        id: 'session-1',
        planId: planId,
        subjectId: 'subject-1',
        startedAt: 1000,
        endedAt: 2000,
        segments: <(int, int?)>[(1000, 2000)],
      );

      final Map<String, List<String>> before = await snapshotDatabase(db);
      before.remove('settings');
      await repo.setDayStartMinutes(240);

      await repo.restoreDefaults();

      final Map<String, List<String>> after = await snapshotDatabase(db);
      after.remove('settings');
      expect(after, before);
      expect((await db.select(db.plans).get()).length, 2);
      expect((await db.select(db.subjects).get()).length, 1);
      expect((await db.select(db.sessions).get()).length, 1);
      expect((await db.select(db.sessionSegments).get()).length, 1);
    });

    test('the settings streams emit the defaults after the restore', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      final List<AppSettings> settingsEmissions = <AppSettings>[];
      final List<bool> showEmissions = <bool>[];
      final StreamSubscription<AppSettings> settingsSub = repo.watch().listen(
        settingsEmissions.add,
      );
      final StreamSubscription<bool> showSub = repo
          .watchShowTimerNotification()
          .listen(showEmissions.add);
      addTearDown(settingsSub.cancel);
      addTearDown(showSub.cancel);
      await Future<void>.delayed(Duration.zero);

      await repo.setDayStartMinutes(240);
      await repo.setThemeMode(AppThemeMode.dark);
      await repo.setKeepScreenOn(false);
      await repo.setShowTimerNotification(false);
      await repo.setUnfinishedThresholdHours(16);
      await repo.setAutoStopHours(4);
      await repo.setMinSessionSeconds(120);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      settingsEmissions.clear();

      await repo.restoreDefaults();
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 5));
      while (settingsEmissions.isEmpty || showEmissions.last != true) {
        if (DateTime.now().isAfter(deadline)) {
          fail('streams did not emit the defaults after the restore');
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      final AppSettings last = settingsEmissions.last;
      expect(last.dayStartMinutes, SettingDefaults.dayStartMinutes);
      expect(last.themeMode, SettingDefaults.themeMode);
      expect(last.keepScreenOn, SettingDefaults.keepScreenOn);
      expect(last.showTimerNotification, SettingDefaults.showTimerNotification);
      expect(
        last.unfinishedThresholdHours,
        SettingDefaults.unfinishedThresholdHours,
      );
      expect(last.autoStopHours, SettingDefaults.autoStopHours);
      expect(last.minSessionSeconds, SettingDefaults.minSessionSeconds);
      expect(showEmissions.last, isTrue);
    });

    test('calling restoreDefaults twice is safe', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setDayStartMinutes(240);
      await repo.setThemeMode(AppThemeMode.dark);
      await repo.restoreDefaults();
      await repo.restoreDefaults();

      expect(await repo.read(), AppSettings.defaults());
      expect(await db.select(db.settings).get(), isEmpty);
    });

    test('defaults remain after reopening the database', () async {
      final Directory dir = await Directory.systemTemp.createTemp(
        'studymates_t34b',
      );
      final File file = File('${dir.path}${Platform.pathSeparator}test.db');

      try {
        final AppDatabase db1 = AppDatabase(NativeDatabase(file));
        await db1.doWhenOpened((_) async {});
        final SettingsRepositoryImpl repo1 = SettingsRepositoryImpl(db1);
        await repo1.setDayStartMinutes(240);
        await repo1.setThemeMode(AppThemeMode.dark);
        await repo1.setKeepScreenOn(false);
        await repo1.setShowTimerNotification(false);
        await repo1.setUnfinishedThresholdHours(16);
        await repo1.setAutoStopHours(4);
        await repo1.setMinSessionSeconds(120);
        await repo1.restoreDefaults();
        await db1.close();

        final AppDatabase db2 = AppDatabase(NativeDatabase(file));
        await db2.doWhenOpened((_) async {});
        try {
          final SettingsRepositoryImpl repo2 = SettingsRepositoryImpl(db2);
          expect(await repo2.read(), AppSettings.defaults());
        } finally {
          await db2.close();
        }
      } finally {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        }
      }
    });

    test('appSettingsAtDefaults tracks one change at a time', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      expect(appSettingsAtDefaults(await repo.read()), isTrue);

      Future<void> changedThenRestored(Future<void> Function() change) async {
        await change();
        expect(appSettingsAtDefaults(await repo.read()), isFalse);
        await repo.restoreDefaults();
        expect(appSettingsAtDefaults(await repo.read()), isTrue);
      }

      await changedThenRestored(() => repo.setDayStartMinutes(1));
      await changedThenRestored(() => repo.setThemeMode(AppThemeMode.light));
      await changedThenRestored(() => repo.setKeepScreenOn(false));
      await changedThenRestored(() => repo.setShowTimerNotification(false));
      await changedThenRestored(() => repo.setUnfinishedThresholdHours(9));
      await changedThenRestored(() => repo.setAutoStopHours(1));
      await changedThenRestored(() => repo.setMinSessionSeconds(61));

      await repo.setLastUsed(planId: 'plan-1', subjectId: 'subject-1');
      await repo.setOnboardingDone(true);
      expect(
        appSettingsAtDefaults(await repo.read()),
        isTrue,
        reason: 'excluded keys do not make the settings non-default',
      );
    });
  });
  group('H. Restart persistence', () {
    test('values survive a database restart (temp file)', () async {
      final dir = await Directory.systemTemp.createTemp('studymates_t06');
      final file = File('${dir.path}${Platform.pathSeparator}test.db');

      try {
        final db1 = AppDatabase(NativeDatabase(file));
        await db1.doWhenOpened((_) async {});
        final repo1 = SettingsRepositoryImpl(db1);

        await repo1.setDayStartMinutes(240);
        await repo1.setUnfinishedThresholdHours(5);
        await repo1.setKeepScreenOn(false);
        await repo1.setLastUsed(planId: 'p2', subjectId: 's2');
        await db1.close();

        final db2 = AppDatabase(NativeDatabase(file));
        await db2.doWhenOpened((_) async {});
        try {
          final repo2 = SettingsRepositoryImpl(db2);
          final settings = await repo2.read();

          expect(settings.dayStartMinutes, 240);
          expect(settings.unfinishedThresholdHours, 5);
          expect(settings.keepScreenOn, isFalse);
          expect(settings.lastPlanId, 'p2');
          expect(settings.lastSubjectId, 's2');
        } finally {
          await db2.close();
        }
      } finally {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        }
      }
    });
  });
}
