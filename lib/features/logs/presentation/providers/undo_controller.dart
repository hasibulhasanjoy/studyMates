import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

/// The one pending Undo of the app (ticket T-23, decision D5).
///
/// Not auto-disposed: the snackbar host listens to it from the root of the
/// app, so it must survive every route change while the snackbar is visible.
final NotifierProvider<UndoController, PendingUndo?> undoControllerProvider =
    NotifierProvider<UndoController, PendingUndo?>(UndoController.new);

/// Owns the single pending Undo and performs it.
///
/// [register] replaces any previous pending undo (one at a time), [expire]
/// clears only the token it was given (a late snackbar callback must not
/// clear a newer undo) and [undo] clears the state before awaiting, so a
/// double tap can never restore twice.
final class UndoController extends Notifier<PendingUndo?> {
  late final SessionEditRepository _edits;
  late final Clock _clock;
  late final ZoneRules _zone;
  int _nextToken = 1;

  @override
  PendingUndo? build() {
    _edits = ref.read(sessionEditRepositoryProvider);
    _clock = ref.read(clockProvider);
    _zone = ref.read(zoneRulesProvider);
    return null;
  }

  /// Makes [snapshot] the pending undo and returns its token.
  ///
  /// A newer registration invalidates every earlier token and replaces the
  /// previous pending undo.
  int register(UndoKind kind, SessionSnapshot snapshot) {
    final int token = _nextToken;
    _nextToken += 1;
    state = PendingUndo(token: token, kind: kind, snapshot: snapshot);
    return token;
  }

  /// Restores the pending snapshot, if any.
  ///
  /// The pending undo is cleared first: a second tap returns
  /// [UndoNothingPending] and never writes twice.
  Future<UndoOutcome> undo() async {
    final PendingUndo? pending = state;
    if (pending == null) return const UndoNothingPending();
    state = null;
    try {
      await _edits.restoreSession(pending.snapshot);
      return const UndoRestored();
    } on SessionEditException catch (error) {
      return UndoRejected(_messageFor(error));
    } on UndoFailedException catch (error) {
      return UndoRejected(error.message);
    } catch (_) {
      return const UndoRejected(kUndoFailedMessage);
    }
  }

  /// Clears the pending undo only when [token] is still the current one.
  void expire(int token) {
    if (state?.token == token) state = null;
  }

  /// The §15 message for [error]; `E_OVERLAP` needs its zone-filled copy.
  String _messageFor(SessionEditException error) {
    final OccupiedRange? conflict = error.conflict;
    if (error.code == ValidationCode.eOverlap && conflict != null) {
      return buildOverlapIssue(
        conflict,
        nowMs: _clock(),
        zone: _zone,
      ).message;
    }
    return error.message;
  }
}
