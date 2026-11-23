import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// Pure presentational mini timer bar.
///
/// Takes plain values and renders the floating card above the bottom nav. No
/// providers, no navigation, no business logic. The connected widget
/// ([MiniTimerBar]) feeds it and owns animation and navigation.
class MiniTimerBarView extends StatelessWidget {
  const MiniTimerBarView({
    super.key,
    required this.label,
    required this.elapsed,
    required this.isPaused,
    required this.onTap,
  });

  /// Already formatted `Plan › Subject` (plan name only when there is no
  /// subject). Single line, ellipsized.
  final String label;

  /// Active (studied) elapsed time, derived from stored segments.
  final Duration elapsed;

  /// Whether the session is paused (frozen, dimmed).
  final bool isPaused;

  /// Called when the user taps anywhere on the bar.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusIcon = isPaused ? Symbols.pause : Symbols.play_arrow;
    final statusColor = isPaused
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.primary;
    final statusText = isPaused ? 'Paused' : 'Studying';
    final timeText = formatDurationClock(elapsed);

    return Semantics(
      button: true,
      label: '$statusText $label. Open timer.',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(kRadiusCard),
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: kPrimaryButtonMinHeight),
            padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(kRadiusCard),
              boxShadow: [
                BoxShadow(
                  color: kShadowColor.withValues(
                    alpha: kPrimaryButtonShadowAlpha / 255,
                  ),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  statusIcon,
                  color: statusColor,
                  size: 20,
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.body.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      const SizedBox(height: kSpace4),
                      Text(
                        statusText,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: kSpace12),
                Text(
                  timeText,
                  style: AppTextStyles.label.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: kSpace8),
                Icon(
                  Symbols.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
