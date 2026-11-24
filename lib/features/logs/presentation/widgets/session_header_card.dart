import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../plans/domain/subject_color.dart';
import '../log_formatters.dart';
import '../session_detail_formatters.dart';

/// The session header: plan › subject, derived study date and total time.
///
/// The total is read-only and summed from the draft's segments by the
/// caller. Tapping the card opens the Subject picker (decision D16); the
/// caller passes a null [onTap] while the session is read-only.
class SessionHeaderCard extends StatelessWidget {
  /// Creates the header.
  const SessionHeaderCard({
    super.key,
    required this.planName,
    required this.subjectName,
    required this.planColorArgb,
    required this.subjectColorArgb,
    required this.studyDate,
    required this.totalDurationMs,
    this.onTap,
  });

  /// The plan's display name, including archived plans.
  final String planName;

  /// The subject's display name, or null for "No subject".
  final String? subjectName;

  /// The plan color as an ARGB int.
  final int planColorArgb;

  /// The subject's color override, or null to inherit the plan color.
  final int? subjectColorArgb;

  /// The derived study-day date, carried as a wall-clock DateTime.
  final DateTime studyDate;

  /// The auto-summed duration shown read-only.
  final int totalDurationMs;

  /// Opens the Subject picker; null disables the card.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? subject = subjectName;
    final String title = subject == null || subject.isEmpty
        ? '$planName $kLogBreadcrumbSeparator No subject'
        : '$planName $kLogBreadcrumbSeparator $subject';
    final Color dotColor = Color(
      subjectDisplayColor(planColorArgb, subjectColorArgb),
    );
    final String meta =
        '${formatStudyDate(studyDate)} $kLogDetailSeparator '
        '${formatDurationShort(Duration(milliseconds: totalDurationMs))}';

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(kRadiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(kSpace16),
          child: Row(
            children: <Widget>[
              Container(
                width: kLogDotSize,
                height: kLogDotSize,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: kSpace12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: kSpace4),
                    Text(
                      meta,
                      style: AppTextStyles.label.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
