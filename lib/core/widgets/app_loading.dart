import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The shared centered progress indicator for async reads (T-37).
///
/// Use [compact] inside cards and sheets; the full-size version is for a
/// screen body. Tests should use [WidgetTester.pump] rather than
/// `pumpAndSettle`, because the indicator animates until it is removed.
class AppLoading extends StatelessWidget {
  /// Creates a loading indicator.
  const AppLoading({super.key, this.compact = false});

  /// Uses the smaller diameter and stroke for cards and sheets.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double size = compact
        ? kLoadingIndicatorCompactSize
        : kLoadingIndicatorSize;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? kSpace16 : kSpace32),
        child: SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            strokeWidth: compact
                ? kLoadingCompactStrokeWidth
                : kLoadingStrokeWidth,
          ),
        ),
      ),
    );
  }
}
