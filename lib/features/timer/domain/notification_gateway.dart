/// Gateway to the platform notification system.
///
/// This is a pure Dart interface (no Flutter imports) so it can be faked in
/// tests and so the background isolate (T-18) can be given a real
/// implementation without dragging Flutter into the domain layer.
///
/// The real adapter lives in `data/flutter_local_notifications_gateway.dart`;
/// that is the ONLY file allowed to import `flutter_local_notifications` and
/// `device_info_plus`.

library;

import 'timer_notification_plan.dart';

/// A notification event delivered to the app: either a content tap or an
/// action button press.
final class NotificationEvent {
  const NotificationEvent({this.actionId, this.payload});

  /// The action id that was pressed (`pause`, `resume`, `stop`), or `null`
  /// when the user tapped the notification body.
  final String? actionId;

  /// The payload string attached to the notification, or `null`.
  final String? payload;
}

/// Permission state as seen by the app.
final class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.granted,
    required this.runtimePermissionApplies,
  });

  /// Whether the platform reports notifications are currently enabled for
  /// this app.
  final bool granted;

  /// Whether the Android 13+ runtime `POST_NOTIFICATIONS` permission applies
  /// on this device. False on Android 12 and below, where the permission is
  /// always granted implicitly.
  final bool runtimePermissionApplies;

  /// True when a notification may be posted: either the runtime permission is
  /// granted, or no runtime permission is needed (Android 12 and below).
  bool get switchEnabled => granted || !runtimePermissionApplies;
}

/// Abstract notification gateway.
abstract interface class NotificationGateway {
  /// Creates the notification channel and wires the `onEvent` callback.
  Future<void> initialize({
    required void Function(NotificationEvent) onEvent,
  });

  /// Posts or updates the single timer notification from a [plan].
  Future<void> show(TimerNotificationPlan plan);

  /// Cancels the timer notification if one is showing.
  Future<void> cancel();

  /// Current permission state.
  Future<NotificationPermissionStatus> getPermissionStatus();

  /// Requests the Android 13+ `POST_NOTIFICATIONS` runtime permission.
  ///
  /// On Android 12 and below this is a no-op that returns `true`.
  Future<bool> requestPermission();

  /// The notification event (tap or action) that cold-started the app, if any.
  Future<NotificationEvent?> getLaunchEvent();
}