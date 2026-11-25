import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/presentation/providers/undo_controller.dart';

/// How long the Undo snackbar stays visible (FR-EDT-9: about 5 seconds).
const Duration kUndoSnackBarDuration = Duration(seconds: 5);

/// How long the "couldn't undo" snackbar stays visible.
const Duration kUndoFailureDuration = Duration(seconds: 4);

/// Label of the Undo snackbar action.
const String kUndoActionLabel = 'Undo';

/// Shows the app-wide Undo snackbar for [undoControllerProvider] (T-23).
///
/// Mounted once below `MaterialApp`'s `ScaffoldMessenger` through
/// `MaterialApp.builder`, so the snackbar survives route changes and the app
/// keeps exactly one snackbar for the one pending undo.
final class UndoSnackbarHost extends ConsumerStatefulWidget {
  /// Creates the host around [child].
  const UndoSnackbarHost({required this.child, super.key});

  /// The app below the host (the router's navigator).
  final Widget child;

  @override
  ConsumerState<UndoSnackbarHost> createState() => _UndoSnackbarHostState();
}

final class _UndoSnackbarHostState extends ConsumerState<UndoSnackbarHost> {
  @override
  Widget build(BuildContext context) {
    ref.listen<PendingUndo?>(undoControllerProvider, _onPendingChanged);
    return widget.child;
  }

  void _onPendingChanged(PendingUndo? previous, PendingUndo? next) {
    if (next == null) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text(next.message),
            duration: kUndoSnackBarDuration,
            behavior: SnackBarBehavior.floating,
            // An action makes a snackbar persistent by default; T-23 wants
            // the plain five seconds from FR-EDT-9.
            persist: false,
            action: SnackBarAction(
              label: kUndoActionLabel,
              onPressed: _undo,
            ),
          ),
        )
        .closed
        .then((SnackBarClosedReason reason) {
      if (reason == SnackBarClosedReason.action) return;
      if (!mounted) return;
      ref.read(undoControllerProvider.notifier).expire(next.token);
    });
  }

  /// Undoes the pending change and reports a rejection below the app.
  void _undo() {
    final Future<UndoOutcome> outcome =
        ref.read(undoControllerProvider.notifier).undo();
    outcome.then((UndoOutcome result) {
      if (result is UndoRejected) _showFailure(result.message);
    });
  }

  void _showFailure(String message) {
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: kUndoFailureDuration,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
