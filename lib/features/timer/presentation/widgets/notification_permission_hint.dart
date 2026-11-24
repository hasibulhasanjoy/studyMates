/// One-time hint card shown on Today when the notification permission is
/// denied on Android 13+ and `show_timer_notification` is on.
///
/// Dismissing it sets `notification_hint_dismissed` to true so it never shows
/// again. [notificationHintShouldShowProvider] owns the full visibility rule.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';

/// The hint card, or nothing when it should not be shown.
class NotificationPermissionHint extends ConsumerWidget {
  const NotificationPermissionHint({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shouldShow = ref.watch(notificationHintShouldShowProvider);
    if (!shouldShow) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.all(Radius.circular(kRadiusCard)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enable notifications',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: kSpace4),
                Text(
                  'Allow notifications for StudyMates in system settings to '
                  'see the timer in your notification bar.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: kSpace12),
          TextButton(
            onPressed: () {
              ref
                  .read(settingsRepositoryProvider)
                  .setNotificationHintDismissed(true);
            },
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
