/// Notification action buttons.
///
/// Pure: no I/O, no Flutter, no database. T-18 will reuse `fromActionId`
/// from the background isolate.

library;

/// The three notification action buttons.
enum TimerNotificationAction { pause, resume, stop }

extension on TimerNotificationAction {
  String get id => name;
}

/// Parses an action id into a [TimerNotificationAction].
///
/// Returns `null` for unknown or empty ids.
TimerNotificationAction? fromActionId(String? actionId) {
  if (actionId == null || actionId.isEmpty) return null;
  for (final TimerNotificationAction action in TimerNotificationAction.values) {
    if (action.id == actionId) return action;
  }
  return null;
}
