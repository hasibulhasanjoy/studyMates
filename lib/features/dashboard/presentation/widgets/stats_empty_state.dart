import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_range.dart';

/// Friendly empty state for a range with no sessions (functional spec A13).
///
/// Stats-specific on purpose: T-37 will add the shared empty-state widget and
/// this screen can then adopt it without changing its copy or action.
class StatsEmptyState extends StatelessWidget {
  /// Creates the empty state for [mode].
  const StatsEmptyState({
    super.key,
    required this.mode,
    required this.onAddSession,
  });

  /// Selects the range-specific title.
  final StatsRangeKind mode;

  /// Opens the manual Add session form.
  final VoidCallback onAddSession;

  String get _title => switch (mode) {
    StatsRangeKind.day => 'No sessions on this day',
    StatsRangeKind.week => 'No sessions this week',
    StatsRangeKind.month => 'No sessions this month',
  };

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: kScreenPaddingH,
          vertical: kSpace32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Symbols.bar_chart,
              size: kStatsEmptyIconSize,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              _title,
              textAlign: TextAlign.center,
              style: AppTextStyles.title,
            ),
            const SizedBox(height: kSpace8),
            Text(
              'Sessions you finish will show up here.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace24),
            FilledButton.tonalIcon(
              onPressed: onAddSession,
              icon: const Icon(Symbols.add),
              label: const Text('Add session'),
            ),
          ],
        ),
      ),
    );
  }
}
