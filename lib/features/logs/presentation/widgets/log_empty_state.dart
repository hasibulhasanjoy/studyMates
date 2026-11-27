import 'package:flutter/material.dart';

import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/empty_state_copy.dart';

/// Shown when there is no session at all, so the Log tab is not a blank page.
///
/// A thin wrapper over [AppEmptyState] so the Log screen owns only the
/// navigation callback, never the visual language.
class LogEmptyState extends StatelessWidget {
  /// Creates the empty state; [onAdd] opens the manual add screen.
  const LogEmptyState({super.key, required this.onAdd});

  /// Called when the user asks to add a session by hand.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      key: const Key('log_empty'),
      icon: Icons.history_edu_outlined,
      message: EmptyStateCopy.logEmpty,
      actionLabel: EmptyStateCopy.addSession,
      onAction: onAdd,
    );
  }
}
