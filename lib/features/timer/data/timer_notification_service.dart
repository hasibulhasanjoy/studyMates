/// The single shared function that posts, updates or cancels the timer
/// notification.
///
/// T-18 will call [sync] from a background isolate with its own database
/// connection, so:
/// - It takes its database as a parameter (no global singletons).
/// - It reads `show_timer_notification` from the database on every call and
///   never caches it.
/// - It never throws into its caller.
library;

import 'dart:async';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/data/timer_notification_setting_reader.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/domain/active_session_view.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/core/time/clock.dart';

/// Builds a [TimerRepository] from a plain [AppDatabase] so a background
/// isolate can pass its own connection.
TimerRepository buildTimerRepository(AppDatabase db) {
  final settings = SettingsRepositoryImpl(db);
  return DriftTimerRepository(db, settings, systemClock);
}

/// The shared notification service.
class TimerNotificationService {
  TimerNotificationService({
    required NotificationGateway gateway,
    int Function()? now,
  }) : this._(gateway, now ?? systemClock);

  TimerNotificationService._(this._gateway, this._now);

  final NotificationGateway _gateway;
  final int Function() _now;

  /// Serializes calls so an older call can never overwrite a newer state.
  Future<void> _chain = Future<void>.value();

  /// The ONLY place that posts, updates or cancels the notification.
  ///
  /// 1. Enqueue on the internal chain so calls run one at a time, in order.
  /// 2. Inside: read the setting fresh, read the active session view, read
  ///    permission, call the planner, then `show` or `cancel`.
  /// 3. Wrap the body in try/catch. Log and swallow.
  Future<void> sync(AppDatabase db) async {
    final completer = Completer<void>();
    _chain = _chain.then((_) async {
      try {
        await _syncBody(db);
      } catch (e, st) {
        // A notification failure must never break tracking, and a failed run
        // must not block the queue.
        // ignore: avoid_print
        print('TimerNotificationService.sync failed: $e\n$st');
      } finally {
        completer.complete();
      }
    });
    return completer.future;
  }

  Future<void> _syncBody(AppDatabase db) async {
    final bool settingEnabled = await readShowTimerNotificationOnce(db);
    final ActiveSessionView? session = await _readActiveSessionView(db);
    final NotificationPermissionStatus permission = await _gateway
        .getPermissionStatus();
    final int nowMs = _now();

    final TimerNotificationPlan plan = timerNotificationPlan(
      session: session,
      settingEnabled: settingEnabled,
      permissionGranted: permission.granted,
      nowMs: nowMs,
    );

    if (plan is CancelNotification) {
      await _gateway.cancel();
    } else {
      await _gateway.show(plan);
    }
  }

  Future<ActiveSessionView?> _readActiveSessionView(AppDatabase db) async {
    final repo = buildTimerRepository(db);
    final Session? session = await repo.watchActiveSession().first;
    if (session == null) return null;

    final planName = await _planName(db, session.planId);
    final subjectId = session.subjectId;
    final subjectName = subjectId == null
        ? null
        : await _subjectName(db, subjectId);
    return ActiveSessionView(
      status: session.status,
      planName: planName,
      subjectName: subjectName,
      segments: session.segments,
    );
  }

  Future<String> _planName(AppDatabase db, String planId) async {
    final row = await (db.select(
      db.plans,
    )..where((p) => p.id.equals(planId))).getSingleOrNull();
    return row?.name ?? planId;
  }

  Future<String?> _subjectName(AppDatabase db, String subjectId) async {
    final row = await (db.select(
      db.subjects,
    )..where((s) => s.id.equals(subjectId))).getSingleOrNull();
    return row?.name;
  }
}

/// Convenience alias for the planner function.
TimerNotificationPlan timerNotificationPlan({
  required ActiveSessionView? session,
  required bool settingEnabled,
  required bool permissionGranted,
  required int nowMs,
}) => plan(
  session: session,
  settingEnabled: settingEnabled,
  permissionGranted: permissionGranted,
  nowMs: nowMs,
);
