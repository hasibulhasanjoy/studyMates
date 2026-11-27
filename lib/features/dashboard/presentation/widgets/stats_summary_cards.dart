import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/animated_duration_text.dart';
import '../../domain/stats_summary.dart';

final DateFormat _bestDayFormat = DateFormat('EEE d MMM');

/// Summary cards above the Stats breakdown (functional spec FR-DSH-13).
///
/// Day shows the total and the session count, Week shows Total / Daily
/// average / Best day, and Month shows the month total. An empty range keeps
/// the values that always exist (`0m`) and shows an em dash for the ones that
/// need a studied day (A16).
class StatsSummaryCards extends StatelessWidget {
  /// Creates the cards for [summary].
  const StatsSummaryCards({super.key, required this.summary});

  /// The numbers for the visible range.
  final StatsSummary summary;

  @override
  Widget build(BuildContext context) {
    final StatsSummary value = summary;
    return switch (value) {
      DaySummary() => _DayCard(summary: value),
      WeekSummary() => _WeekCards(summary: value),
      MonthSummary() => _MetricCard(
        label: 'Total',
        valueMs: value.total.inMilliseconds,
      ),
    };
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.summary});

  final DaySummary summary;

  String get _countLabel {
    return switch (summary.sessionCount) {
      0 => '—',
      1 => '1 session',
      final int count => '$count sessions',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total',
              style: AppTextStyles.label.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace8),
            AnimatedDurationText(
              durationMs: summary.total.inMilliseconds,
              style: AppTextStyles.headline,
            ),
            const SizedBox(height: kSpace4),
            Text(
              _countLabel,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekCards extends StatelessWidget {
  const _WeekCards({required this.summary});

  final WeekSummary summary;

  @override
  Widget build(BuildContext context) {
    final bool hasStudiedDay = summary.bestDay != null;
    final String bestDay = hasStudiedDay
        ? _bestDayFormat.format(_toDateTime(summary.bestDay!))
        : '—';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _MetricCard(
              label: 'Total',
              valueMs: summary.total.inMilliseconds,
            ),
          ),
          const SizedBox(width: kSpace12),
          Expanded(
            child: hasStudiedDay
                ? _MetricCard(
                    label: 'Daily average',
                    valueMs: summary.dailyAverage.inMilliseconds,
                  )
                : const _MetricCard(label: 'Daily average', value: '—'),
          ),
          const SizedBox(width: kSpace12),
          Expanded(
            child: _MetricCard(
              label: 'Best day',
              value: bestDay,
              detailMs: summary.bestDayTotal?.inMilliseconds,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    this.value,
    this.valueMs,
    this.detailMs,
  }) : assert(value != null || valueMs != null);

  final String label;
  final String? value;
  final int? valueMs;
  final int? detailMs;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: valueMs == null
                  ? Text(value!, style: AppTextStyles.title)
                  : AnimatedDurationText(
                      durationMs: valueMs!,
                      style: AppTextStyles.title,
                    ),
            ),
            if (detailMs != null) ...[
              const SizedBox(height: kSpace4),
              AnimatedDurationText(
                durationMs: detailMs!,
                style: AppTextStyles.label.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

DateTime _toDateTime(DateOnly date) {
  return DateTime(date.year, date.month, date.day);
}
