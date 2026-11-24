import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// Banner copy for a running session (UI spec §5.7).
const String kRunningMissingEndMessage =
    'This session has no end time. Set it to update your log.';

/// Banner copy for a paused session (decision D2).
const String kPausedMissingEndMessage =
    'This session is paused. Finish it to update your log.';

/// The action that opens the Set end time flow (T-25).
const String kSetEndTimeLabel = 'Set end time';

/// Warning banner shown above the editor while a session is active.
///
/// It explains why the values cannot be edited yet and offers the only
/// action that can help: finishing the session in the Set end time flow.
class MissingEndBanner extends StatelessWidget {
  /// Creates the banner with [message] and an optional action.
  const MissingEndBanner({
    super.key,
    required this.message,
    this.onSetEndTime,
  });

  /// The explanatory copy.
  final String message;

  /// Called when "Set end time" is tapped; the action is hidden when null.
  final VoidCallback? onSetEndTime;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color warning = context.appColors.warning;

    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: warning.withValues(
            alpha: kSessionBannerBackgroundAlpha / 255,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kRadiusCard),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(kSpace16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline,
                    size: kSessionBannerIconSize,
                    color: warning,
                  ),
                  const SizedBox(width: kSpace12),
                  Expanded(
                    child: Text(
                      message,
                      style: AppTextStyles.body.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              if (onSetEndTime != null) ...<Widget>[
                const SizedBox(height: kSpace8),
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kSessionInlineActionMinHeight,
                    ),
                    child: TextButton(
                      onPressed: onSetEndTime,
                      child: const Text(kSetEndTimeLabel),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
