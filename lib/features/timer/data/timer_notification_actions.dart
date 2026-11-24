/// Maps a notification action button press into a timer command.
///
/// Each function calls the repository, then re-syncs the notification so the
/// button press is reflected in the notification itself (e.g. after Pause,
/// the notification switches to the PAUSED state).
///
/// Pure Dart: no Flutter, no Riverpod. T-18 will call these from the
/// background isolate.
library;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/timer_notification_service.dart';
import 'package:studymates/features/timer/domain/timer_notification_action.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';

/// Builds a [TimerRepository] from a plain [AppDatabase].
TimerRepository buildTimerRepository(AppDatabase db, {int Function()? now}) {
  final settings = SettingsRepositoryImpl(db);
  return DriftTimerRepository(db, settings, now ?? systemClock);
}

/// Handles the three notification action buttons.
class TimerNotificationActions {
  TimerNotificationActions({
    required TimerNotificationService service,
    int Function()? now,
  }) : this._(service, now ?? systemClock);

  TimerNotificationActions._(this._service, this._now);

  final TimerNotificationService _service;
  final int Function() _now;

  /// Pause the active session and re-sync the notification.
  Future<void> pause(AppDatabase db) async {
    final repo = buildTimerRepository(db, now: _now);
    await repo.pause();
    await _service.sync(db);
  }

  /// Resume the active session and re-sync the notification.
  Future<void> resume(AppDatabase db) async {
    final repo = buildTimerRepository(db, now: _now);
    await repo.resume();
    await _service.sync(db);
  }

  /// Stop the active session and re-sync the notification.
  Future<void> stop(AppDatabase db) async {
    final repo = buildTimerRepository(db, now: _now);
    final active = await repo.watchActiveSession().first;
    if (active == null) return;
    await repo.stop(stopAt: _now());
    await _service.sync(db);
  }

  /// Dispatches a [TimerNotificationAction] to its handler.
  ///
  /// Returns `false` when the action is unknown or there is no active
  /// session to act on.
  Future<bool> dispatch(TimerNotificationAction? action, AppDatabase db) async {
    switch (action) {
      case TimerNotificationAction.pause:
        await pause(db);
        return true;
      case TimerNotificationAction.resume:
        await resume(db);
        return true;
      case TimerNotificationAction.stop:
        await stop(db);
        return true;
      case null:
        return false;
    }
  }
}
