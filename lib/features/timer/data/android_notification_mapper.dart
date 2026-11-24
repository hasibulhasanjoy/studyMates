// Compatibility shim for the pure plan-to-Android details mapper.
//
// The mapper moved into `flutter_local_notifications_gateway.dart` so that the
// gateway is the only file that directly imports the notification plugin.
// Existing imports and tests keep resolving through this re-export.
export 'flutter_local_notifications_gateway.dart'
    show buildAndroidDetails, kTimerNotificationIcon;
