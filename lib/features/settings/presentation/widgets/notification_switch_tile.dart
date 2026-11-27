import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../../timer/domain/notification_gateway.dart';

/// The Show timer notification row (functional spec §14, FR-SET-9).
///
/// The switch always shows the stored [value]: denying the Android 13+
/// notification permission never changes the setting. On Android 13+ with the
/// permission denied the switch is disabled and the row shows the system
/// settings hint; on Android 12 and below, and when granted, it is enabled.
class NotificationSwitchTile extends StatelessWidget {
  const NotificationSwitchTile({
    super.key,
    required this.value,
    required this.permission,
    required this.onChanged,
  });

  /// The stored `show_timer_notification` value.
  final bool value;

  /// The current permission state; null while it is still unknown
  /// (treated as enabled so a slow platform query does not lock the row).
  final NotificationPermissionStatus? permission;

  /// Called with the new value; never called while the switch is disabled.
  final ValueChanged<bool> onChanged;

  /// Subtitle when the setting can be used.
  static const String normalSubtitle =
      'Pause and stop from the notification bar.';

  /// Subtitle when Android 13+ has denied the permission.
  static const String deniedSubtitle =
      'Allow notifications for StudyMates in system settings to use this.';

  bool get _enabled => permission == null || permission!.switchEnabled;

  bool get _showDeniedHint =>
      permission != null &&
      permission!.runtimePermissionApplies &&
      !permission!.granted;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      minTileHeight: kMinTouchTarget,
      value: value,
      onChanged: _enabled ? onChanged : null,
      title: const Text('Show timer notification'),
      subtitle: Text(_showDeniedHint ? deniedSubtitle : normalSubtitle),
    );
  }
}
