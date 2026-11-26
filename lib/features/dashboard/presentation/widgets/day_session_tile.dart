import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../logs/presentation/log_formatters.dart';
import '../../../logs/presentation/widgets/log_badge.dart';
import '../../../logs/presentation/widgets/log_session_row.dart';
import '../../../plans/domain/subject_color.dart';
import '../../../timer/domain/session.dart';
import '../../domain/stats_result.dart';

/// Exact copy of the Day Detail marker for a session that ends after its
/// study day (UI spec §5.8, ticket T-31).
const String kDayContinuesLabel = 'continues past day end';

/// One session row in the Day view list and on Day Detail (decision D10).
///
/// Presentational only: it reads no providers and performs no business logic,
/// so either screen can place it in a lazy list. The title, time range and
/// duration mirror the Log row (T-20), while the trailing line and badges are
/// limited to what a COMPLETED session can show.
class DaySessionTile extends StatelessWidget {
  /// Creates a row for [item]; [zone] turns stored UTC times into wall clock.
  const DaySessionTile({
    super.key,
    required this.item,
    required this.zone,
    this.onTap,
  });

  /// The session to render.
  final DaySessionEntry item;

  /// Zone used for the time range.
  final ZoneRules zone;

  /// Opens Session Detail; null keeps the row non-interactive.
  final VoidCallback? onTap;

  String get _title => item.subjectName == null
      ? item.planName
      : '${item.planName} $kLogBreadcrumbSeparator ${item.subjectName}';

  String get _range => formatTimeRange(item.startedAtMs, item.endedAtMs, zone);

  String get _duration =>
      formatDurationShort(Duration(milliseconds: item.durationMs));

  String get _semanticsLabel {
    final StringBuffer buffer = StringBuffer(_title)
      ..write(', ')
      ..write(_range)
      ..write(', ')
      ..write(_duration);
    if (item.note != null && item.note!.trim().isNotEmpty) {
      buffer
        ..write(', note: ')
        ..write(item.note);
    }
    if (item.continuesPastDayEnd) {
      buffer
        ..write(', ')
        ..write(kDayContinuesLabel);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color dotColor = Color(
      subjectDisplayColor(item.planColor, item.subjectColor),
    );
    final String? note = item.note?.trim();
    final bool hasNote = note != null && note.isNotEmpty;

    return Semantics(
      button: onTap != null,
      label: _semanticsLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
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
                          _title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.body.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: kSpace4),
                        Text(
                          '$_range $kLogDetailSeparator $_duration',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.label.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (hasNote) ...<Widget>[
                          const SizedBox(height: kSpace4),
                          Text(
                            note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.label.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (item.source == SessionSource.manual ||
                            item.needsReview) ...<Widget>[
                          const SizedBox(height: kSpace8),
                          Wrap(
                            spacing: kSpace4,
                            runSpacing: kSpace4,
                            children: <Widget>[
                              if (item.source == SessionSource.manual)
                                const LogBadge(label: kLogManualBadgeLabel),
                              if (item.needsReview)
                                const LogBadge(
                                  label: kLogNeedsReviewBadgeLabel,
                                ),
                            ],
                          ),
                        ],
                        if (item.continuesPastDayEnd) ...<Widget>[
                          const SizedBox(height: kSpace4),
                          Text(
                            kDayContinuesLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.label.copyWith(
                              color: theme.colorScheme.tertiary,
                              fontWeight: FontWeight.w600,
                            ),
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
      ),
    );
  }
}
