import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/tokens.dart';

/// A small section heading on the Settings screen (UI spec §5.11).
///
/// Uses the Label text style and the theme's Text Secondary colour, so it
/// follows both themes without a hard-coded colour.
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.title, {super.key});

  /// The section name shown above its rows.
  final String title;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: kSpace24, bottom: kSpace4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: context.appColors.textSecondary,
        ),
      ),
    );
  }
}
