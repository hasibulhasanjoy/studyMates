import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/empty_state_copy.dart';
import '../../../dashboard/domain/stats_session.dart';
import '../../../dashboard/presentation/providers/entity_totals_providers.dart';
import '../../../logs/presentation/log_formatters.dart';
import '../../../timer/presentation/providers/today_providers.dart';

/// `Wed 11 Nov` — the day prefix of a recent-session row.
final DateFormat _recentDayFormat = DateFormat('EEE d MMM');

/// One Subject Detail recent-session line, for example
/// `Wed 11 Nov · 8:00 AM – 10:15 AM · 1h 40m`.
///
/// The 12-hour clock comes from the shared [formatTimeRange] formatter so
/// Subject Detail and Log rows never disagree on the time range.
String formatRecentSessionLine(StatsSession session, ZoneRules zone) {
  final String day = _recentDayFormat.format(
    zone.toWallClock(session.startedAtMs),
  );
  final String range = formatTimeRange(
    session.startedAtMs,
    session.endedAtMs,
    zone,
  );
  final String duration = formatDurationShort(
    Duration(milliseconds: session.durationMs),
  );
  return '$day $kLogDetailSeparator $range '
      '$kLogDetailSeparator $duration';
}

/// The last few COMPLETED sessions of one subject (UI spec §5.10).
///
/// At most ten rows, newest first, straight from the
/// StatsCalculator repository stream. An empty subject keeps the friendly
/// empty line; each row opens Session Detail.
class RecentSessionsSection extends ConsumerWidget {
  const RecentSessionsSection({super.key, required this.subjectId});

  /// The subject whose sessions are listed.
  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final AsyncValue<List<StatsSession>> sessions = ref.watch(
      subjectRecentSessionsProvider(subjectId),
    );
    final ZoneRules zone = ref.watch(zoneRulesProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recent sessions', style: theme.textTheme.titleMedium),
            const SizedBox(height: kSpace8),
            sessions.when(
              loading: () => const AppLoading(compact: true),
              error: (error, stackTrace) => AppErrorState(
                error: error,
                stackTrace: stackTrace,
                compact: true,
                onRetry: () =>
                    ref.invalidate(subjectRecentSessionsProvider(subjectId)),
              ),
              data: (list) => list.isEmpty
                  ? const AppEmptyState(
                      icon: Icons.hourglass_empty,
                      message: EmptyStateCopy.subjectNoSessions,
                      compact: true,
                      bottomInset: 0,
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < list.length; i++) ...[
                          if (i > 0) const Divider(height: kSpace16),
                          _RecentSessionRow(session: list[i], zone: zone),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentSessionRow extends StatelessWidget {
  const _RecentSessionRow({required this.session, required this.zone});

  final StatsSession session;
  final ZoneRules zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      key: ValueKey<String>('recent_session_${session.id}'),
      onTap: () => context.push(AppRoutes.sessionDetailPath(session.id)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kLogRowMinHeight),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            formatRecentSessionLine(session, zone),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}
