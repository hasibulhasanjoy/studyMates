import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// Visual tone of a [LogBadge].
enum LogBadgeTone {
  /// Quiet, secondary information (MANUAL, NEEDS REVIEW).
  neutral,

  /// Something the user should look at (an unfinished session).
  warning,
}

/// A small pill label on a Log row.
///
/// The badge is purely informational: the warning badge explains why a row
/// has no duration yet, and tapping it does nothing (editing arrives in
/// T-25).
class LogBadge extends StatelessWidget {
  /// Creates a badge showing [label] in [tone].
  const LogBadge({
    super.key,
    required this.label,
    this.tone = LogBadgeTone.neutral,
  });

  /// The visible text.
  final String label;

  /// The color treatment.
  final LogBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color foreground = switch (tone) {
      LogBadgeTone.neutral => theme.colorScheme.onSurfaceVariant,
      LogBadgeTone.warning => context.appColors.warning,
    };
    final Color background = switch (tone) {
      LogBadgeTone.neutral => theme.colorScheme.surfaceContainerHighest,
      LogBadgeTone.warning => context.appColors.warning.withValues(
        alpha: kWarningBadgeBackgroundAlpha / 255,
      ),
    };

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: background,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kBadgePaddingH,
          vertical: kBadgePaddingV,
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.label.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
