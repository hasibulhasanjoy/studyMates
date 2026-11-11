import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/setting_keys.dart';

void main() {
  group('AppSettings.defaults', () {
    test('equals the settings table of the contract', () {
      const AppSettings expected = AppSettings(
        dayStartMinutes: 0,
        unfinishedThresholdHours: 8,
        autoStopHours: 0,
        minSessionSeconds: 60,
        lastProjectId: null,
        lastSubjectId: null,
        themeMode: AppThemeMode.system,
        keepScreenOn: true,
        onboardingDone: false,
      );
      expect(AppSettings.defaults(), expected);
    });

    test('matches SettingDefaults for every field', () {
      final AppSettings settings = AppSettings.defaults();
      expect(settings.dayStartMinutes, SettingDefaults.dayStartMinutes);
      expect(
        settings.unfinishedThresholdHours,
        SettingDefaults.unfinishedThresholdHours,
      );
      expect(settings.autoStopHours, SettingDefaults.autoStopHours);
      expect(settings.minSessionSeconds, SettingDefaults.minSessionSeconds);
      expect(settings.lastProjectId, SettingDefaults.lastProjectId);
      expect(settings.lastSubjectId, SettingDefaults.lastSubjectId);
      expect(settings.themeMode, SettingDefaults.themeMode);
      expect(settings.keepScreenOn, SettingDefaults.keepScreenOn);
      expect(settings.onboardingDone, SettingDefaults.onboardingDone);
    });

    test('keys are the ones of the contract', () {
      expect(SettingKeys.dayStartMinutes, 'day_start_minutes');
      expect(
        SettingKeys.unfinishedThresholdHours,
        'unfinished_threshold_hours',
      );
      expect(SettingKeys.autoStopHours, 'auto_stop_hours');
      expect(SettingKeys.minSessionSeconds, 'min_session_seconds');
      expect(SettingKeys.lastProjectId, 'last_project_id');
      expect(SettingKeys.lastSubjectId, 'last_subject_id');
      expect(SettingKeys.themeMode, 'theme_mode');
      expect(SettingKeys.keepScreenOn, 'keep_screen_on');
      expect(SettingKeys.onboardingDone, 'onboarding_done');
    });
  });

  group('AppSettings.fromRows', () {
    test('no rows gives every default', () {
      expect(AppSettings.fromRows(<String, String>{}), AppSettings.defaults());
    });

    test('reads every key', () {
      final AppSettings settings = AppSettings.fromRows(<String, String>{
        SettingKeys.dayStartMinutes: '240',
        SettingKeys.unfinishedThresholdHours: '12',
        SettingKeys.autoStopHours: '2',
        SettingKeys.minSessionSeconds: '90',
        SettingKeys.lastProjectId: 'project-1',
        SettingKeys.lastSubjectId: 'subject-1',
        SettingKeys.themeMode: 'dark',
        SettingKeys.keepScreenOn: 'false',
        SettingKeys.onboardingDone: 'true',
      });

      expect(settings.dayStartMinutes, 240);
      expect(settings.unfinishedThresholdHours, 12);
      expect(settings.autoStopHours, 2);
      expect(settings.minSessionSeconds, 90);
      expect(settings.lastProjectId, 'project-1');
      expect(settings.lastSubjectId, 'subject-1');
      expect(settings.themeMode, AppThemeMode.dark);
      expect(settings.keepScreenOn, isFalse);
      expect(settings.onboardingDone, isTrue);
    });

    test("malformed int falls back to that key's default", () {
      final AppSettings settings = AppSettings.fromRows(<String, String>{
        SettingKeys.dayStartMinutes: 'abc',
        SettingKeys.unfinishedThresholdHours: 'eight',
        SettingKeys.autoStopHours: '1.5',
        SettingKeys.minSessionSeconds: '',
      });

      expect(settings.dayStartMinutes, 0);
      expect(settings.unfinishedThresholdHours, 8);
      expect(settings.autoStopHours, 0);
      expect(settings.minSessionSeconds, 60);
    });

    test('out-of-range day start falls back to default', () {
      for (final String stored in <String>['1440', '-5', '99999']) {
        final AppSettings settings = AppSettings.fromRows(<String, String>{
          SettingKeys.dayStartMinutes: stored,
        });
        expect(settings.dayStartMinutes, 0, reason: 'stored "$stored"');
      }
    });

    test('day start boundaries 0 and 1439 are kept', () {
      expect(
        AppSettings.fromRows(<String, String>{SettingKeys.dayStartMinutes: '0'})
            .dayStartMinutes,
        0,
      );
      expect(
        AppSettings.fromRows(<String, String>{
          SettingKeys.dayStartMinutes: '1439',
        }).dayStartMinutes,
        1439,
      );
    });

    test('out-of-range threshold falls back to default', () {
      for (final String stored in <String>['0', '-3']) {
        final AppSettings settings = AppSettings.fromRows(<String, String>{
          SettingKeys.unfinishedThresholdHours: stored,
        });
        expect(
          settings.unfinishedThresholdHours,
          8,
          reason: 'stored "$stored"',
        );
      }
    });

    test('malformed bool and theme fall back to default', () {
      final AppSettings settings = AppSettings.fromRows(<String, String>{
        SettingKeys.keepScreenOn: 'maybe',
        SettingKeys.onboardingDone: 'TRUE',
        SettingKeys.themeMode: 'dark2',
      });

      expect(settings.keepScreenOn, isTrue);
      expect(settings.onboardingDone, isFalse);
      expect(settings.themeMode, AppThemeMode.system);
    });

    test('each valid theme mode is read', () {
      for (final AppThemeMode mode in AppThemeMode.values) {
        final AppSettings settings = AppSettings.fromRows(<String, String>{
          SettingKeys.themeMode: mode.storedValue,
        });
        expect(settings.themeMode, mode);
      }
    });

    test('unknown rows are ignored', () {
      final AppSettings settings = AppSettings.fromRows(<String, String>{
        'something_else': 'ignored',
      });
      expect(settings, AppSettings.defaults());
    });
  });

  group('copyWith', () {
    const AppSettings original = AppSettings(
      dayStartMinutes: 0,
      unfinishedThresholdHours: 8,
      autoStopHours: 0,
      minSessionSeconds: 60,
      lastProjectId: 'p1',
      lastSubjectId: 's1',
      themeMode: AppThemeMode.system,
      keepScreenOn: true,
      onboardingDone: false,
    );

    test('no arguments returns an equal copy', () {
      expect(original.copyWith(), original);
    });

    test('changes only the given field', () {
      final AppSettings changed = original.copyWith(dayStartMinutes: 240);
      expect(changed.dayStartMinutes, 240);
      expect(changed.unfinishedThresholdHours, 8);
      expect(changed.lastProjectId, 'p1');
    });

    test('a nullable field can be set back to null', () {
      expect(original.copyWith(lastSubjectId: null).lastSubjectId, isNull);
      expect(original.copyWith(lastSubjectId: null).lastProjectId, 'p1');
    });

    test('all fields can change at once', () {
      final AppSettings changed = original.copyWith(
        dayStartMinutes: 60,
        unfinishedThresholdHours: 1,
        autoStopHours: 4,
        minSessionSeconds: 0,
        lastProjectId: 'p2',
        lastSubjectId: null,
        themeMode: AppThemeMode.dark,
        keepScreenOn: false,
        onboardingDone: true,
      );
      expect(
        changed,
        const AppSettings(
          dayStartMinutes: 60,
          unfinishedThresholdHours: 1,
          autoStopHours: 4,
          minSessionSeconds: 0,
          lastProjectId: 'p2',
          lastSubjectId: null,
          themeMode: AppThemeMode.dark,
          keepScreenOn: false,
          onboardingDone: true,
        ),
      );
    });
  });

  group('equality', () {
    test('equal settings have the same hash code', () {
      final AppSettings a = AppSettings.fromRows(<String, String>{
        SettingKeys.dayStartMinutes: '240',
      });
      final AppSettings b = AppSettings.fromRows(<String, String>{
        SettingKeys.dayStartMinutes: '240',
      });
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('a different field makes settings unequal', () {
      final AppSettings base = AppSettings.defaults();
      expect(base == base.copyWith(dayStartMinutes: 1), isFalse);
      expect(base == base.copyWith(keepScreenOn: false), isFalse);
      expect(base == base.copyWith(themeMode: AppThemeMode.light), isFalse);
      expect(base == base.copyWith(lastProjectId: 'p1'), isFalse);
    });

    test('a different runtime type is not equal', () {
      // ignore: unrelated_type_equality_checks
      expect(AppSettings.defaults() == Object(), isFalse);
      expect(AppSettings.defaults().toString(), isA<String>());
    });
  });
}
