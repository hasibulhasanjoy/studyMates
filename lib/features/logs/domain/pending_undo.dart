import 'edit_models.dart';

/// The change a pending Undo reverses (ticket T-23).
enum UndoKind {
  /// The session was saved with new segments, times or note.
  edited,

  /// The session was deleted.
  deleted,

  /// Two adjacent segments were merged, so a pause became studied time.
  pauseRemoved,
}

/// Shown when Undo cannot put the snapshot back.
///
/// This is deliberately not a spec §15 code: the snapshot itself is valid,
/// the world around it changed (the plan or subject disappeared, or the
/// database failed).
const String kUndoFailedMessage =
    "Couldn't undo. Your logs were left as they are.";

/// One undoable change: its token, its kind and the exact state to restore.
///
/// [token] is assigned by `UndoController` and increases with every
/// registration, so a late snackbar callback can never clear a newer undo.
final class PendingUndo {
  /// Creates a pending undo.
  const PendingUndo({
    required this.token,
    required this.kind,
    required this.snapshot,
  });

  /// Identifier assigned by the controller.
  final int token;

  /// What kind of change this undoes.
  final UndoKind kind;

  /// The stored state before the change, restored verbatim.
  final SessionSnapshot snapshot;

  /// Snackbar copy for [kind].
  String get message => switch (kind) {
    UndoKind.edited => 'Session updated',
    UndoKind.deleted => 'Session deleted',
    UndoKind.pauseRemoved => 'Pause removed',
  };

  @override
  bool operator ==(Object other) =>
      other is PendingUndo &&
      token == other.token &&
      kind == other.kind &&
      snapshot == other.snapshot;

  @override
  int get hashCode => Object.hash(token, kind, snapshot);

  @override
  String toString() => 'PendingUndo($token, ${kind.name}, "$message")';
}

/// Result of `UndoController.undo()`, consumed by the snackbar host.
sealed class UndoOutcome {
  /// Creates an outcome.
  const UndoOutcome();
}

/// The snapshot was restored; no toast is shown (Drift streams update).
final class UndoRestored extends UndoOutcome {
  /// Creates the success outcome.
  const UndoRestored();

  @override
  bool operator ==(Object other) => other is UndoRestored;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'UndoRestored()';
}

/// Undo failed; [message] is shown without an Undo action.
final class UndoRejected extends UndoOutcome {
  /// Creates a rejection with the user-facing [message].
  const UndoRejected(this.message);

  /// The exact message to show.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is UndoRejected && other.message == message;

  @override
  int get hashCode => Object.hash(UndoRejected, message);

  @override
  String toString() => 'UndoRejected("$message")';
}

/// There was nothing pending (for example a second tap on Undo).
final class UndoNothingPending extends UndoOutcome {
  /// Creates the empty outcome.
  const UndoNothingPending();

  @override
  bool operator ==(Object other) => other is UndoNothingPending;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'UndoNothingPending()';
}

/// Thrown by `restoreSession` when the snapshot cannot be put back.
///
/// Covers a missing or mismatched plan/subject (I7) and any database failure
/// that is not the §15 overlap/active-session rejection.
final class UndoFailedException implements Exception {
  /// Creates the exception; [message] defaults to [kUndoFailedMessage].
  const UndoFailedException([this.message = kUndoFailedMessage]);

  /// The user-facing message.
  final String message;

  @override
  String toString() => 'UndoFailedException("$message")';
}
