import 'package:flutter/material.dart';

import '../theme/text_styles.dart';
import '../theme/tokens.dart';

/// The shared, friendly empty state used across the app (T-37).
///
/// A calm illustration, one short line, an optional title and an optional
/// action. The widget never scrolls inside another scroll view: it only adds
/// its own [SingleChildScrollView] when the incoming height is bounded, which
/// keeps it usable on short screens and in sheets without nesting scrollables.
class AppEmptyState extends StatelessWidget {
  /// Creates an empty state.
  ///
  /// [actionLabel] and [onAction] must both be set or both be null.
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    this.bottomInset = kEmptyStateBottomInset,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel and onAction must be provided together',
       );

  /// Icon shown inside the illustration circle.
  final IconData icon;

  /// The short, friendly line under the optional title.
  final String message;

  /// Optional headline above [message].
  final String? title;

  /// Optional action button label; requires [onAction].
  final String? actionLabel;

  /// Optional action callback; requires [actionLabel].
  final VoidCallback? onAction;

  /// Uses the smaller illustration for cards and sheets.
  final bool compact;

  /// Bottom padding, increased where a FAB or mini timer bar overlaps.
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final Widget content = _content(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Widget centered = Center(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              kScreenPaddingH,
              compact ? kSpace16 : kSpace32,
              kScreenPaddingH,
              bottomInset,
            ),
            child: content,
          ),
        );

        // Inside a ListView or SingleChildScrollView the height is unbounded;
        // adding another scroll view there would be a layout error.
        if (!constraints.hasBoundedHeight) return centered;

        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: centered,
          ),
        );
      },
    );
  }

  Widget _content(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: kEmptyStateMaxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Illustration(icon: icon, compact: compact),
          SizedBox(height: compact ? kSpace12 : kSpace16),
          Semantics(
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.title.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: kSpace4),
                ],
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null) ...<Widget>[
            SizedBox(height: compact ? kSpace16 : kSpace24),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.icon, required this.compact});

  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final double size = compact
        ? kEmptyIllustrationCompactSize
        : kEmptyIllustrationSize;
    final double iconSize = compact
        ? kEmptyIllustrationCompactIconSize
        : kEmptyIllustrationIconSize;
    final double dotSize = compact
        ? kEmptyIllustrationCompactDotSize
        : kEmptyIllustrationDotSize;
    final double dotInset = compact ? kSpace4 : kEmptyIllustrationDotInset;

    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              key: const Key('empty_state_illustration'),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: iconSize, color: colors.primary),
            ),
            Positioned(
              top: dotInset,
              right: dotInset,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: colors.tertiary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
