import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

class FocusRing extends StatelessWidget {
  const FocusRing({super.key, required this.isPaused});

  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isPaused ? primary.withValues(alpha: 0.35) : primary,
            width: kSpace4,
          ),
        ),
      ),
    );
  }
}
