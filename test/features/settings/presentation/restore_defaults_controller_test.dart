@Timeout(Duration(seconds: 20))
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/restore_defaults_controller.dart';

class MockSettingsRepository extends Mock implements SettingsRepository {}

void main() {
  late MockSettingsRepository repo;
  late RestoreDefaultsController controller;

  setUp(() {
    repo = MockSettingsRepository();
    controller = RestoreDefaultsController(repo);
  });

  test(
    'a fully default snapshot reports alreadyDefault without confirming',
    () async {
      int confirmations = 0;
      final RestoreDefaultsOutcome? outcome = await controller.restore(
        AppSettings.defaults(),
        confirm: ({required bool dayStartDiffers}) async {
          confirmations += 1;
          return true;
        },
      );

      expect(outcome, RestoreDefaultsOutcome.alreadyDefault);
      expect(confirmations, 0);
      expect(controller.isRunning, isFalse);
      verifyNever(() => repo.restoreDefaults());
    },
  );

  test('excluded keys do not make the snapshot non-default', () async {
    final AppSettings withHistory = AppSettings.defaults().copyWith(
      onboardingDone: true,
      lastPlanId: 'plan-1',
      lastSubjectId: 'subject-1',
    );

    final RestoreDefaultsOutcome? outcome = await controller.restore(
      withHistory,
      confirm: ({required bool dayStartDiffers}) async => true,
    );

    expect(outcome, RestoreDefaultsOutcome.alreadyDefault);
    verifyNever(() => repo.restoreDefaults());
  });

  test('a changed setting and a confirmation restores once', () async {
    when(() => repo.restoreDefaults()).thenAnswer((_) async {});
    bool? sawDayStartDiffers;

    final RestoreDefaultsOutcome? outcome = await controller.restore(
      AppSettings.defaults().copyWith(dayStartMinutes: 240),
      confirm: ({required bool dayStartDiffers}) async {
        sawDayStartDiffers = dayStartDiffers;
        return true;
      },
    );

    expect(sawDayStartDiffers, isTrue);
    expect(outcome, RestoreDefaultsOutcome.restored);
    expect(controller.isRunning, isFalse);
    verify(() => repo.restoreDefaults()).called(1);
  });

  test(
    'a changed non-day-start setting passes dayStartDiffers false',
    () async {
      when(() => repo.restoreDefaults()).thenAnswer((_) async {});
      bool? sawDayStartDiffers;

      final RestoreDefaultsOutcome? outcome = await controller.restore(
        AppSettings.defaults().copyWith(themeMode: AppThemeMode.dark),
        confirm: ({required bool dayStartDiffers}) async {
          sawDayStartDiffers = dayStartDiffers;
          return true;
        },
      );

      expect(sawDayStartDiffers, isFalse);
      expect(outcome, RestoreDefaultsOutcome.restored);
    },
  );

  test('cancel returns null and writes nothing', () async {
    final RestoreDefaultsOutcome? outcome = await controller.restore(
      AppSettings.defaults().copyWith(dayStartMinutes: 240),
      confirm: ({required bool dayStartDiffers}) async => false,
    );

    expect(outcome, isNull);
    expect(controller.isRunning, isFalse);
    verifyNever(() => repo.restoreDefaults());
  });

  test(
    'a throwing repository reports failed and writes nothing else',
    () async {
      when(() => repo.restoreDefaults())
          .thenThrow(StateError('database is locked'));

      final RestoreDefaultsOutcome? outcome = await controller.restore(
        AppSettings.defaults().copyWith(autoStopHours: 4),
        confirm: ({required bool dayStartDiffers}) async => true,
      );

      expect(outcome, RestoreDefaultsOutcome.failed);
      expect(controller.isRunning, isFalse);
      verify(() => repo.restoreDefaults()).called(1);
    },
  );

  test('a second attempt while the dialog is open is ignored', () async {
    when(() => repo.restoreDefaults()).thenAnswer((_) async {});
    final Completer<bool?> dialog = Completer<bool?>();
    int confirmations = 0;

    final Future<RestoreDefaultsOutcome?> first = controller.restore(
      AppSettings.defaults().copyWith(dayStartMinutes: 240),
      confirm: ({required bool dayStartDiffers}) {
        confirmations += 1;
        return dialog.future;
      },
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.isRunning, isTrue);

    final RestoreDefaultsOutcome? second = await controller.restore(
      AppSettings.defaults().copyWith(dayStartMinutes: 240),
      confirm: ({required bool dayStartDiffers}) async {
        confirmations += 1;
        return true;
      },
    );
    expect(second, isNull);
    expect(confirmations, 1);
    verifyNever(() => repo.restoreDefaults());

    dialog.complete(true);
    expect(await first, RestoreDefaultsOutcome.restored);
    verify(() => repo.restoreDefaults()).called(1);
    expect(controller.isRunning, isFalse);
  });
}
