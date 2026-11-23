import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// The active session card: "Session running/paused · HH:MM:SS · Open".
///
/// Replaces the Start card when a session is RUNNING or PAUSED. The [elapsed]
/// is formatted as HH:MM:SS. Tapping [onOpen] pushes the Focus Screen route.
class ActiveSessionCard extends StatelessWidget {
  const ActiveSessionCard({
    super.key,
    required this.isRunning,
    required this.elapsed,
    required this.onOpen,
  });

  final bool isRunning;
  final Duration elapsed;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusText = isRunning ? 'Session running' : 'Session paused';

    return Container(
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(kRadiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                statusText,
                style: AppTextStyles.title.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Spacer(),
              InkWell(
                key: const Key('active_session_open'),
                onTap: onOpen,
                borderRadius: BorderRadius.circular(kMinTouchTarget / 2),
                child: Container(
                  height: kMinTouchTarget,
                  width: kMinTouchTarget,
                  alignment: Alignment.center,
                  child: Text(
                    'Open',
                    style: AppTextStyles.label.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpace8),
          Text(
            formatDurationClock(elapsed),
            style: AppTextStyles.timer.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
