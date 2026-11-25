import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'undo_controller.dart';

/// Performs every undoable session write and registers its Undo (T-23).
///
/// The snapshot is read before the write and registered only when the write
/// succeeded, so a rejected save or delete leaves no stale Undo. Failures are
/// rethrown unchanged: the screen still maps §15 codes to its inline errors.
final Provider<SessionActions> sessionActionsProvider =
    Provider<SessionActions>((ref) {
  return SessionActions(
    ref.watch(sessionEditRepositoryProvider),
    ref.read(undoControllerProvider.notifier),
  );
});

/// One editable session's write API backed by the shared Undo controller.
final class SessionActions {
  /// Creates the actions over [edits], registering Undo on [undo].
  SessionActions(this._edits, this._undo);

  final SessionEditRepository _edits;
  final UndoController _undo;

  /// Saves an edit (FR-EDT-5) and offers Undo with "Session updated".
  Future<EditOutcome> saveEdit(SessionEditInput input) {
    return _withUndo(
      sessionId: input.sessionId,
      kind: UndoKind.edited,
      action: () => _edits.saveEditedSession(input),
    );
  }

  /// Deletes a session (FR-EDT-8) and offers Undo with "Session deleted".
  Future<EditOutcome> delete(String sessionId) {
    return _withUndo(
      sessionId: sessionId,
      kind: UndoKind.deleted,
      action: () => _edits.deleteSession(sessionId),
    );
  }

  /// Merges two adjacent segments (FR-EDT-11), undoing as "Pause removed".
  Future<EditOutcome> removePause({
    required String sessionId,
    required int firstSegmentIndex,
  }) {
    return _withUndo(
      sessionId: sessionId,
      kind: UndoKind.pauseRemoved,
      action: () => _edits.mergeAdjacentSegments(
        sessionId: sessionId,
        firstSegmentIndex: firstSegmentIndex,
      ),
    );
  }

  /// Reads the snapshot, runs [action], then registers it for Undo.
  Future<EditOutcome> _withUndo({
    required String sessionId,
    required UndoKind kind,
    required Future<EditOutcome> Function() action,
  }) async {
    final SessionSnapshot? snapshot = await _edits.getSessionSnapshot(
      sessionId,
    );
    final EditOutcome outcome = await action();
    if (snapshot != null) {
      _undo.register(kind, snapshot);
    }
    return outcome;
  }
}
