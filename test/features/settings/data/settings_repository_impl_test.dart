import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/invalid_setting_exception.dart';
import 'package:studymates/features/settings/domain/setting_keys.dart';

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

    test('setLastUsed with null subject keeps the project', () async {
      final db = _freshDb();
      addTearDown(db.close);
      final repo = SettingsRepositoryImpl(db);
      await db.doWhenOpened((_) async {});

      await repo.setLastUsed(projectId: 'p1', subjectId: 's1');
      expect((await repo.read()).lastProjectId, 'p1');
      expect((await repo.read()).lastSubjectId, 's1');

      await repo.setLastUsed(projectId: 'p2', subjectId: null);
      expect((await repo.read()).lastProjectId, 'p2');
      expect((await repo.read()).lastSubjectId, isNull);
    });

    test(
      'setLastUsed(subjectId: null) removes the last_subject_id row',
      () async {
        final db = _freshDb();
        addTearDown(db.close);
        final repo = SettingsRepositoryImpl(db);
        await db.doWhenOpened((_) async {});

        await repo.setLastUsed(projectId: 'p1', subjectId: 's1');
        await repo.setLastUsed(projectId: 'p1', subjectId: null);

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
        await repo.setLastUsed(projectId: 'proj-1', subjectId: 'sub-1');
        await repo.setThemeMode(AppThemeMode.dark);
        await repo.setKeepScreenOn(false);
        await repo.setOnboardingDone(true);

        final settings = await repo.read();
        expect(settings.dayStartMinutes, 300);
        expect(settings.unfinishedThresholdHours, 10);
        expect(settings.autoStopHours, 2);
        expect(settings.minSessionSeconds, 90);
        expect(settings.lastProjectId, 'proj-1');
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

        await repo.setLastUsed(projectId: 'proj-1', subjectId: 'sub-1');
        await Future<void>.delayed(Duration.zero);

        expect(emissions.length, 1);
        expect(emissions.first.lastProjectId, 'proj-1');
        expect(emissions.first.lastSubjectId, 'sub-1');
      },
    );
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
        await repo1.setLastUsed(projectId: 'p2', subjectId: 's2');
        await db1.close();

        final db2 = AppDatabase(NativeDatabase(file));
        await db2.doWhenOpened((_) async {});
        try {
          final repo2 = SettingsRepositoryImpl(db2);
          final settings = await repo2.read();

          expect(settings.dayStartMinutes, 240);
          expect(settings.unfinishedThresholdHours, 5);
          expect(settings.keepScreenOn, isFalse);
          expect(settings.lastProjectId, 'p2');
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
