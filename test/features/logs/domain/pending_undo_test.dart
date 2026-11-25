import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/timer/domain/session.dart';

SessionSnapshot snapshot({String id = 'session-1'}) {
  return SessionSnapshot(
    id: id,
    planId: 'plan-1',
    subjectId: 'sub-1',
    startedAt: 100,
    endedAt: 400,
    status: SessionStatus.completed,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 50,
    updatedAt: 150,
    segments: const <SegmentSnapshot>[
      SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200),
      SegmentSnapshot(id: 'seg-2', startAt: 250, endAt: 400),
    ],
  );
}

PendingUndo pending({
  int token = 1,
  UndoKind kind = UndoKind.edited,
  SessionSnapshot? value,
}) {
  return PendingUndo(
    token: token,
    kind: kind,
    snapshot: value ?? snapshot(),
  );
}

void main() {
  group('PendingUndo', () {
    test('shows the copy for each kind', () {
      expect(pending(kind: UndoKind.edited).message, 'Session updated');
      expect(pending(kind: UndoKind.deleted).message, 'Session deleted');
      expect(
        pending(kind: UndoKind.pauseRemoved).message,
        'Pause removed',
      );
      expect(UndoKind.values, hasLength(3));
    });

    test('token, kind and snapshot all participate in equality', () {
      expect(pending(), equals(pending()));
      expect(pending().hashCode, equals(pending().hashCode));
      expect(pending(), isNot(pending(token: 2)));
      expect(pending(), isNot(pending(kind: UndoKind.deleted)));
      expect(pending(), isNot(pending(value: snapshot(id: 'session-2'))));
    });

    test('toString names the token, kind and message', () {
      expect(
        pending(kind: UndoKind.deleted).toString(),
        'PendingUndo(1, deleted, "Session deleted")',
      );
    });
  });

  group('UndoOutcome', () {
    test('success and nothing-pending outcomes are value objects', () {
      expect(const UndoRestored(), equals(const UndoRestored()));
      expect(const UndoRestored().hashCode, const UndoRestored().hashCode);
      expect(
        const UndoNothingPending(),
        equals(const UndoNothingPending()),
      );
      expect(const UndoRestored(), isNot(const UndoNothingPending()));
      expect(const UndoRestored().toString(), 'UndoRestored()');
      expect(const UndoNothingPending().toString(), 'UndoNothingPending()');
    });

    test('a rejection carries the exact message', () {
      expect(
        const UndoRejected('Could not undo.').message,
        'Could not undo.',
      );
      expect(
        const UndoRejected('a'),
        equals(const UndoRejected('a')),
      );
      expect(
        const UndoRejected('a').hashCode,
        const UndoRejected('a').hashCode,
      );
      expect(
        const UndoRejected('a'),
        isNot(const UndoRejected('b')),
      );
      expect(
        const UndoRejected('a').toString(),
        'UndoRejected("a")',
      );
    });
  });

  group('UndoFailedException', () {
    test('defaults to the spec copy', () {
      const UndoFailedException error = UndoFailedException();
      expect(
        error.message,
        "Couldn't undo. Your logs were left as they are.",
      );
      expect(kUndoFailedMessage, error.message);
      expect(
        error.toString(),
        'UndoFailedException("Couldn\'t undo. Your logs were left as they are.")',
      );
    });

    test('keeps a custom message', () {
      const UndoFailedException error = UndoFailedException('custom');
      expect(error.message, 'custom');
      expect(error, isA<Exception>());
    });
  });
}
