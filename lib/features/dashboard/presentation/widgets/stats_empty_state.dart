import 'package:flutter/material.dart';

import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/empty_state_copy.dart';
import '../../domain/stats_range.dart';

/// Friendly empty state for a range with no sessions (functional spec A13).
///
/// A thin wrapper over [AppEmptyState]: the copy depends on the range and on
/// whether today is inside it, while the action itself is decided by the
/// screen (start a session today, or jump back to today).
class StatsEmptyState extends StatelessWidget {
  /// Creates the empty state for [mode].
  const StatsEmptyState({
    super.key,
    required this.mode,
    required this.containsToday,
    required this.onAction,
  });

  /// Selects the range-specific copy.
  final StatsRangeKind mode;

  /// Whether the visible range includes the current study day.
  final bool containsToday;

  /// Starts a session (today in range) or returns to today.
  final VoidCallback onAction;

  String get _message => switch (mode) {
    StatsRangeKind.day =>
      containsToday
          ? EmptyStateCopy.statsDayToday
          : EmptyStateCopy.statsDayOther,
    StatsRangeKind.week => EmptyStateCopy.statsWeek,
    StatsRangeKind.month => EmptyStateCopy.statsMonth,
  };

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      key: const Key('stats_empty'),
      icon: mode == StatsRangeKind.month
          ? Icons.calendar_month
          : Icons.bar_chart,
      message: _message,
      actionLabel: containsToday
          ? EmptyStateCopy.startStudying
          : EmptyStateCopy.goToToday,
      onAction: onAction,
    );
  }
}
