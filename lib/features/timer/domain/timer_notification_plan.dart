/// What the notification layer should do with the single timer notification.
///
/// Pure decision logic: no I/O, no plugin calls, no Flutter imports. The
/// gateway (or its mapper) turns a [TimerNotificationPlan] into platform
/// calls.
///
/// Order matters: the planner returns the FIRST applicable case, so
/// [CancelNotification] wins over everything.

library;

import 'active_session_view.dart';
import 'session.dart';
import 'session_duration.dart';
import 'notification_constants.dart';
import 'package:studymates/core/domain/time/duration_format.dart';

/// The three possible outcomes for the timer notification.
sealed class TimerNotificationPlan {
  const TimerNotificationPlan._();

  /// Post nothing and cancel any existing notification.
  ///
  /// Returned when there is no active session, when the setting is off, or
  /// when the permission is denied.
  const factory TimerNotificationPlan.cancel() = CancelNotification;

  /// Post the RUNNING state: chronometer on, Pause and Stop actions.
  const factory TimerNotificationPlan.showRunning({
    required String title,
    required String body,
    required int whenMs,
    required List<NotificationAction> actions,
  }) = ShowRunning;

  /// Post the PAUSED state: no chronometer, Resume and Stop actions.
  const factory TimerNotificationPlan.showPaused({
    required String title,
    required String body,
    required List<NotificationAction> actions,
  }) = ShowPaused;
}

/// Post nothing and cancel any existing notification.
final class CancelNotification extends TimerNotificationPlan {
  const CancelNotification() : super._();
}

/// Post the RUNNING state.
final class ShowRunning extends TimerNotificationPlan {
  const ShowRunning({
    required this.title,
    required this.body,
    required this.whenMs,
    required this.actions,
  }) : super._();

  final String title;
  final String body;

  /// `now - elapsedMs`: the timestamp the chronometer starts from.
  final int whenMs;

  final List<NotificationAction> actions;
}

/// Post the PAUSED state.
final class ShowPaused extends TimerNotificationPlan {
  const ShowPaused({
    required this.title,
    required this.body,
    required this.actions,
  }) : super._();

  final String title;
  final String body;

  final List<NotificationAction> actions;
}

/// One notification action button.
final class NotificationAction {
  const NotificationAction({required this.id, required this.label});

  final String id;
  final String label;
}

/// Builds the title for a notification: `Studying: Plan > Subject`, or
/// `Studying: Plan` when there is no subject.
String buildTitle(String planName, [String? subjectName]) {
  if (subjectName == null || subjectName.isEmpty) {
    return 'Studying: $planName';
  }
  return 'Studying: $planName > $subjectName';
}

/// Decides what the timer notification should do right now.
///
/// Order (first match wins):
/// 1. No active session → [CancelNotification].
/// 2. Setting off → [CancelNotification].
/// 3. Permission denied → [CancelNotification].
/// 4. RUNNING → [ShowRunning].
/// 5. PAUSED → [ShowPaused].
TimerNotificationPlan plan({
  required ActiveSessionView? session,
  required bool settingEnabled,
  required bool permissionGranted,
  required int nowMs,
}) {
  if (session == null || !session.hasSession) {
    return const CancelNotification();
  }
  if (!settingEnabled) {
    return const CancelNotification();
  }
  if (!permissionGranted) {
    return const CancelNotification();
  }

  final String title = buildTitle(session.planName, session.subjectName);
  final List<NotificationAction> actions = switch (session.status) {
    SessionStatus.running => const [
      NotificationAction(id: NotificationConstants.actionPause, label: 'Pause'),
      NotificationAction(id: NotificationConstants.actionStop, label: 'Stop'),
    ],
    SessionStatus.paused => const [
      NotificationAction(
        id: NotificationConstants.actionResume,
        label: 'Resume',
      ),
      NotificationAction(id: NotificationConstants.actionStop, label: 'Stop'),
    ],
    SessionStatus.completed => const <NotificationAction>[],
  };

  if (session.isRunning) {
    final Duration elapsed = sessionDuration(session.segments, nowMs);
    final int elapsedMs = elapsed.inMilliseconds < 0
        ? 0
        : elapsed.inMilliseconds;
    return ShowRunning(
      title: title,
      body: 'Running',
      whenMs: nowMs - elapsedMs,
      actions: actions,
    );
  }

  if (session.isPaused) {
    final Duration elapsed = sessionDuration(session.segments, nowMs);
    return ShowPaused(
      title: title,
      body: 'Paused · ${formatDurationClock(elapsed)}',
      actions: actions,
    );
  }

  return const CancelNotification();
}
