import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';

class FocusControls extends StatelessWidget {
  const FocusControls({
    super.key,
    required this.isPaused,
    required this.isBusy,
    required this.onPrimary,
    required this.onStop,
  });

  final bool isPaused;
  final bool isBusy;
  final VoidCallback onPrimary;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: kPrimaryButtonMinHeight,
            child: FilledButton.icon(
              onPressed: isBusy ? null : onPrimary,
              style: primaryActionButtonStyle(scheme: theme.colorScheme),
              icon: Icon(isPaused ? Symbols.play_arrow : Symbols.pause),
              label: Text(isPaused ? 'Resume' : 'Pause'),
            ),
          ),
        ),
        const SizedBox(width: kSpace12),
        Expanded(
          child: SizedBox(
            height: kPrimaryButtonMinHeight,
            child: OutlinedButton.icon(
              onPressed: isBusy ? null : onStop,
              icon: const Icon(Symbols.stop),
              label: const Text('Stop'),
            ),
          ),
        ),
      ],
    );
  }
}
