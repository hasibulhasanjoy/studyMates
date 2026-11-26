import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';

/// Headline when a filter hides every session.
const String kFilteredEmptyTitle = 'No sessions match these filters.';

/// Supporting line under [kFilteredEmptyTitle].
const String kFilteredEmptyBody =
    'Try another plan, subject or date range.';

/// Label of the button that resets the filters.
const String kClearFiltersLabel = 'Clear filters';

/// Shown instead of the normal empty state when the filters match nothing.
///
/// The button resets the same notifier the filter bar edits, so the list or
/// totals come back without the user clearing each chip by hand.
class FilteredEmptyState extends StatelessWidget {
  /// Creates the empty state; [onClear] resets the active filter.
  const FilteredEmptyState({
    super.key,
    required this.onClear,
    this.title = kFilteredEmptyTitle,
    this.body = kFilteredEmptyBody,
  });

  /// Called when the user asks to clear the filters.
  final VoidCallback onClear;

  /// Headline; defaults to [kFilteredEmptyTitle].
  final String title;

  /// Supporting line; defaults to [kFilteredEmptyBody].
  final String body;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.filter_alt_off_outlined,
              size: kSpace32,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              title,
              key: const Key('filtered_empty_title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: kSpace4),
            Text(
              body,
              key: const Key('filtered_empty_body'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace24),
            FilledButton(
              key: const Key('filtered_empty_clear_button'),
              onPressed: onClear,
              child: const Text(kClearFiltersLabel),
            ),
          ],
        ),
      ),
    );
  }
}
