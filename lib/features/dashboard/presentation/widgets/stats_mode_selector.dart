import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_range.dart';

/// Day / Week / Month segmented control (functional spec FR-DSH-1).
///
/// Purely presentational: it reports the tapped kind and lets the screen's
/// selection provider decide whether the choice changes anything.
class StatsModeSelector extends StatelessWidget {
  /// Creates a selector for [selected].
  const StatsModeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  /// The mode currently shown.
  final StatsRangeKind selected;

  /// Called with the tapped mode; also called for the already-selected mode.
  final ValueChanged<StatsRangeKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(kStatsSegmentPadding),
        child: Row(
          children: [
            for (final StatsRangeKind kind in StatsRangeKind.values)
              Expanded(
                child: _StatsModeSegment(
                  kind: kind,
                  isSelected: kind == selected,
                  onTap: () => onChanged(kind),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatsModeSegment extends StatelessWidget {
  const _StatsModeSegment({
    required this.kind,
    required this.isSelected,
    required this.onTap,
  });

  final StatsRangeKind kind;
  final bool isSelected;
  final VoidCallback onTap;

  String get _label => switch (kind) {
    StatsRangeKind.day => 'Day',
    StatsRangeKind.week => 'Week',
    StatsRangeKind.month => 'Month',
  };

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: AnimatedContainer(
          duration: kDurationFast,
          curve: kCurveDefault,
          constraints: const BoxConstraints(minHeight: kStatsSegmentHeight),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: isSelected ? scheme.surface : null,
          ),
          child: Text(
            _label,
            style: AppTextStyles.label.copyWith(
              color: isSelected ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
