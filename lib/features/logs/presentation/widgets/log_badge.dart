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
/// The warning badge explains why a row has no duration yet; when [onTap] is
/// set it opens the Set end time screen through a full 48dp target.
class LogBadge extends StatelessWidget {
  /// Creates a badge showing [label] in [tone].
  const LogBadge({
    super.key,
    required this.label,
    this.tone = LogBadgeTone.neutral,
    this.onTap,
  });

  /// The visible text.
  final String label;

  /// The color treatment.
  final LogBadgeTone tone;

  /// Called when the badge is tapped; null leaves it informational.
  final VoidCallback? onTap;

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

    final Widget pill = DecoratedBox(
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

    if (onTap == null) return pill;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kMinTouchTarget,
            minHeight: kMinTouchTarget,
          ),
          child: Align(widthFactor: 1, heightFactor: 1, child: pill),
        ),
      ),
    );
  }
}
