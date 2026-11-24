/// Notification channel, ids and action payloads (functional spec §14).
///
/// All values are plain strings; nothing here imports Flutter so the domain
/// layer and the background isolate can use them without a platform context.

library;

/// The single Android notification channel used by the timer notification.
final class NotificationConstants {
  const NotificationConstants._();

  /// Channel id (functional spec §14).
  static const String channelId = 'study_timer';

  /// Channel name shown in system settings.
  static const String channelName = 'Study timer';

  /// Fixed notification id. One notification only.
  static const int notificationId = 1001;

  /// Action ids used by the notification buttons.
  static const String actionPause = 'pause';
  static const String actionResume = 'resume';
  static const String actionStop = 'stop';

  /// Payload string attached to the notification content tap.
  static const String payloadOpenTimer = 'open_timer';
}