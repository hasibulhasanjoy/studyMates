import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';

/// The sticky-looking header above one study day in the Log list: the date on
/// the left and the completed total for that day on the right.
///
/// [label] is already human-readable (`Today`, `Yesterday`, `Wed, 4 Nov`); the
/// formatting lives in `log_formatters.dart` so the header stays dumb.
class LogDayHeader extends StatelessWidget {
  /// Creates a header for [label] with [total] studied time.
  const LogDayHeader({super.key, required this.label, required this.total});

  /// The visible date label.
  final String label;

  /// The sum of the complete sessions of that day (incomplete ones are not
  /// counted, decision D3).
  final Duration total;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: kSpace24, bottom: kSpace8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: kSpace8),
          Text(
            formatDurationShort(total),
            style: AppTextStyles.label.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
