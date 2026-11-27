import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// The Theme row of the Settings screen (UI spec §5.11).
///
/// Shows the current [ThemeMode] in a three-way segmented control and reports
/// a change through [onChanged]. The screen saves it; this widget only
/// renders and reports.
class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key, required this.mode, required this.onChanged});

  /// The mode currently applied app-wide.
  final ThemeMode mode;

  /// Called with the newly picked mode.
  final ValueChanged<ThemeMode> onChanged;

  static const List<ButtonSegment<ThemeMode>> _segments =
      <ButtonSegment<ThemeMode>>[
        ButtonSegment<ThemeMode>(
          value: ThemeMode.system,
          label: Text('System'),
        ),
        ButtonSegment<ThemeMode>(value: ThemeMode.light, label: Text('Light')),
        ButtonSegment<ThemeMode>(value: ThemeMode.dark, label: Text('Dark')),
      ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpace16,
        vertical: kSpace8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Theme', style: theme.textTheme.bodyLarge),
          const SizedBox(height: kSpace8),
          SegmentedButton<ThemeMode>(
            key: const Key('theme_mode_segmented_button'),
            segments: _segments,
            selected: <ThemeMode>{mode},
            showSelectedIcon: false,
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll<Size>(
                Size(kMinTouchTarget, kMinTouchTarget),
              ),
            ),
            onSelectionChanged: (Set<ThemeMode> selection) {
              onChanged(selection.single);
            },
          ),
        ],
      ),
    );
  }
}
