import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/duration_format.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../core/filters/presentation/session_filter_notifier.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/theme/tokens.dart';
import '../../timer/presentation/providers/today_providers.dart';
import '../domain/day_detail.dart';
import '../domain/stats_result.dart';
import 'providers/day_detail_providers.dart';
import 'widgets/day_session_tile.dart';
import 'widgets/day_subject_bar.dart';

/// Error copy when the Day Detail stream fails.
const String kDayDetailErrorText = "Couldn't load this day.";

/// Empty-state title on a day with no session.
const String kDayDetailEmptyTitle = 'No sessions on this day.';

/// Empty-state subtitle, so a rest day still feels intentional (D13).
const String kDayDetailEmptySubtitle = 'Rest days count too.';

String _countLabel(int count) => count == 1 ? '1 session' : '$count sessions';

/// Day Detail for one study day (ticket T-31).
///
/// The route carries the ISO study date ([date]); an unparsable key falls back
/// to today's study day instead of throwing (D6). The screen is a thin
/// composition over [dayDetailProvider]: total, stacked subject bar and the
/// chronological session list all come from the same read model, so nothing
/// here can disagree with the Stats Day view (D16).
class DayDetailScreen extends ConsumerWidget {
  /// Creates the screen for the route's [date] key.
  const DayDetailScreen({super.key, required this.date});

  /// The `yyyy-MM-dd` study-date key from the route.
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateOnly studyDate = ref.watch(dayDetailDateProvider(date));
    final AsyncValue<DayDetail> async = ref.watch(dayDetailProvider(date));
    final ZoneRules zone = ref.watch(zoneRulesProvider);
    final String? scopeLabel = ref
        .watch(resolvedFilterProvider(FilterTarget.stats))
        .scopeLabel;

    return Scaffold(
      appBar: AppBar(
        title: Text(formatDayDetailDate(studyDate)),
        centerTitle: false,
      ),
      body: async.when(
        data: (DayDetail detail) =>
            _DayDetailBody(detail: detail, zone: zone, scopeLabel: scopeLabel),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => const _DayDetailError(),
      ),
    );
  }
}

class _DayDetailBody extends StatelessWidget {
  const _DayDetailBody({
    required this.detail,
    required this.zone,
    required this.scopeLabel,
  });

  final DayDetail detail;
  final ZoneRules zone;
  final String? scopeLabel;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            kScreenPaddingH,
            kSpace16,
            kScreenPaddingH,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _DayTotal(detail: detail),
                if (scopeLabel != null) ...<Widget>[
                  const SizedBox(height: kSpace8),
                  _DayFilterLabel(label: scopeLabel!),
                ],
                const SizedBox(height: kSpace16),
                if (detail.isEmpty)
                  const _DayDetailEmptyState()
                else
                  DaySubjectBar(
                    segments: detail.barSegments,
                    total: detail.total,
                  ),
              ],
            ),
          ),
        ),
        if (!detail.isEmpty) ...<Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              kScreenPaddingH,
              kSpace16,
              kScreenPaddingH,
              0,
            ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((
                BuildContext context,
                int index,
              ) {
                final DaySessionEntry item = detail.sessions[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: kLogRowGap),
                  child: DaySessionTile(
                    key: ValueKey<String>('day-session-${item.id}'),
                    item: item,
                    zone: zone,
                    onTap: () => context.push(
                      AppRoutes.sessionDetailPath(item.id),
                    ),
                  ),
                );
              }, childCount: detail.sessions.length),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: kSpace32)),
        ],
      ],
    );
  }
}

class _DayTotal extends StatelessWidget {
  const _DayTotal({required this.detail});

  final DayDetail detail;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatDurationShort(detail.total),
            style: AppTextStyles.display.copyWith(color: scheme.tertiary),
          ),
        ),
        const SizedBox(height: kSpace4),
        Text(
          _countLabel(detail.sessionCount),
          style: AppTextStyles.body.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _DayFilterLabel extends StatelessWidget {
  const _DayFilterLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Icon(
          Icons.filter_alt_outlined,
          size: kSpace16,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(width: kSpace4),
        Flexible(
          child: Text(
            'Filtered: $label',
            key: const Key('day_detail_filter_label'),
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _DayDetailEmptyState extends StatelessWidget {
  const _DayDetailEmptyState();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpace32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.event_available_outlined,
              size: kDayEmptyIconSize,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              kDayDetailEmptyTitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: kSpace4),
            Text(
              kDayDetailEmptySubtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.label.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayDetailError extends StatelessWidget {
  const _DayDetailError();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: kDayEmptyIconSize,
              color: scheme.error,
            ),
            const SizedBox(height: kSpace12),
            Text(
              kDayDetailErrorText,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: scheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
