import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_empty_state.dart';
import 'empty_state_copy.dart';

/// The shared, calm error state used when an async read fails (T-37).
///
/// The raw error is never shown to the user. In debug builds it is written to
/// the console so a developer can still see what happened; release users only
/// see one friendly line and a retry button.
class AppErrorState extends StatelessWidget {
  /// Creates an error state that calls [onRetry] when the button is tapped.
  const AppErrorState({
    super.key,
    required this.onRetry,
    this.error,
    this.stackTrace,
    this.compact = false,
  });

  /// Called when the user taps `Try again`.
  final VoidCallback onRetry;

  /// The caught error, logged in debug builds only.
  final Object? error;

  /// The caught stack trace, logged in debug builds only.
  final StackTrace? stackTrace;

  /// Uses the smaller illustration for cards and sheets.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (kDebugMode && error != null) {
      debugPrint('AppErrorState: $error');
      if (stackTrace != null) {
        debugPrintStack(stackTrace: stackTrace, maxFrames: 6);
      }
    }

    return AppEmptyState(
      icon: Icons.error_outline,
      message: EmptyStateCopy.errorGeneric,
      actionLabel: EmptyStateCopy.tryAgain,
      onAction: onRetry,
      compact: compact,
    );
  }
}
