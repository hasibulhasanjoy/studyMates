import 'package:flutter/material.dart';

import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../plans/domain/subject_color.dart';
import '../../domain/log_session_item.dart';
import '../log_formatters.dart';
import 'log_badge.dart';

/// Badge shown on a manual (untracked) session.
const String kLogManualBadgeLabel = 'MANUAL';

/// Badge shown on a session the user still has to review.
const String kLogNeedsReviewBadgeLabel = 'NEEDS REVIEW';

/// Badge shown on an active session or one whose last segment is open.
const String kLogIncompleteBadgeLabel = 'Still running or missing end';

/// One session in the Log list: color dot, plan and subject, time range and
/// duration, plus status badges.
///
/// The row is purely presentational: it never reads providers, so it can be
/// laid out in a `ListView.builder` without extra work. Tapping it is left to
/// the caller (Session Detail, T-21).
class LogSessionRow extends StatelessWidget {
  /// Creates a row for [item] using [zone] for wall-clock times.
  const LogSessionRow({
    super.key,
    required this.item,
    required this.zone,
    this.onTap,
    this.onIncompleteTap,
  });

  /// The session to render.
  final LogSessionItem item;

  /// Zone used to turn the stored UTC timestamps into local times.
  final ZoneRules zone;

  /// Called when the row is tapped.
  final VoidCallback? onTap;

  /// Called when the warning badge is tapped; opens Set end time.
  final VoidCallback? onIncompleteTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color dotColor = Color(
      subjectDisplayColor(item.planColorArgb, item.subjectColorArgb),
    );
    final List<LogBadge> badges = <LogBadge>[
      // MANUAL and NEEDS REVIEW are informational, so they stay quiet; the
      // warning tone is reserved for the unfinished-session badge.
      if (item.isManual) const LogBadge(label: kLogManualBadgeLabel),
      if (item.needsReview) const LogBadge(label: kLogNeedsReviewBadgeLabel),
      if (item.isIncomplete)
        LogBadge(
          label: kLogIncompleteBadgeLabel,
          tone: LogBadgeTone.warning,
          onTap: onIncompleteTap,
        ),
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kLogRowMinHeight),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(kRadiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpace16,
              vertical: kSpace12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: kSpace4),
                  child: Container(
                    width: kLogDotSize,
                    height: kLogDotSize,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        formatRowTitle(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: kSpace4),
                      Text(
                        formatRowSubtitle(item, zone),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (badges.isNotEmpty) ...<Widget>[
                        const SizedBox(height: kSpace8),
                        Wrap(
                          spacing: kSpace4,
                          runSpacing: kSpace4,
                          children: badges,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
