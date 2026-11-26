import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// Previous arrow, date label and next arrow (functional spec FR-DSH-2).
///
/// Presentational only: the screen resolves the label, the clamp at today and
/// the navigation callbacks. [onNext] is ignored while [canGoNext] is false.
class StatsRangeNavigator extends StatelessWidget {
  /// Creates the navigator.
  const StatsRangeNavigator({
    super.key,
    required this.label,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
  });

  /// The localized date label for the visible range (A15).
  final String label;

  /// False when the range already reaches today (A4).
  final bool canGoNext;

  /// Moves one range back; previous is unlimited.
  final VoidCallback onPrevious;

  /// Moves one range forward; only called when [canGoNext] is true.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: kSpace8),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            tooltip: 'Previous',
            iconSize: kStatsArrowIconSize,
            constraints: const BoxConstraints(
              minWidth: kMinTouchTarget,
              minHeight: kMinTouchTarget,
            ),
            icon: const Icon(Symbols.chevron_left),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpace8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: canGoNext ? onNext : null,
            tooltip: 'Next',
            iconSize: kStatsArrowIconSize,
            constraints: const BoxConstraints(
              minWidth: kMinTouchTarget,
              minHeight: kMinTouchTarget,
            ),
            icon: const Icon(Symbols.chevron_right),
          ),
        ],
      ),
    );
  }
}
