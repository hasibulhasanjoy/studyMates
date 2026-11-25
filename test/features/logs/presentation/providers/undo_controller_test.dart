import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/providers/undo_controller.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../helpers/fake_clock.dart';
import '../../../../support/tz_zone_rules.dart';

class MockSessionEditRepository extends Mock
    implements SessionEditRepository {}

int ms(int hour, int minute) =>
    DateTime.utc(2026, 11, 11, hour, minute).millisecondsSinceEpoch;

SessionSnapshot snapshot() {
  return SessionSnapshot(
    id: 's1',
    planId: 'plan-1',
    subjectId: 'sub-1',
    startedAt: ms(8, 0),
    endedAt: ms(10, 0),
    status: SessionStatus.completed,
    source: SessionSource.timer,
    note: 'original',
    needsReview: true,
    createdAt: ms(7, 0),
    updatedAt: ms(10, 0),
    segments: <SegmentSnapshot>[
      SegmentSnapshot(id: 's1-seg-0', startAt: ms(8, 0), endAt: ms(8, 40)),
      SegmentSnapshot(id: 's1-seg-1', startAt: ms(9, 10), endAt: ms(10, 0)),
    ],
  );
}

EditOutcome restored(SessionSnapshot value) =>
    EditOutcome(previous: value, current: value);

void main() {
  late MockSessionEditRepository repo;
  late ProviderContainer container;
  late UndoController controller;

  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  setUp(() {
    repo = MockSessionEditRepository();
    container = ProviderContainer(
      overrides: [
        sessionEditRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(FakeClock(ms(12, 0)).call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
      ],
    );
    addTearDown(container.dispose);
    controller = container.read(undoControllerProvider.notifier);
  });

  test('starts empty', () {
    expect(container.read(undoControllerProvider), isNull);
    expect(controller.undo(), completion(const UndoNothingPending()));
    verifyNever(() => repo.restoreSession(snapshot()));
  });

  test('register exposes the pending undo with an increasing token', () {
    final SessionSnapshot value = snapshot();
    final int first = controller.register(UndoKind.edited, value);

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending, isNotNull);
    expect(pending!.token, first);
    expect(pending.kind, UndoKind.edited);
    expect(pending.snapshot, value);
    expect(pending.message, 'Session updated');

    final int second = controller.register(UndoKind.deleted, value);
    expect(second, greaterThan(first));
    expect(container.read(undoControllerProvider)!.token, second);
    expect(
      container.read(undoControllerProvider)!.kind,
      UndoKind.deleted,
    );
  });

  test('a new registration makes the older token stale', () {
    final int first = controller.register(UndoKind.edited, snapshot());
    final int second = controller.register(UndoKind.pauseRemoved, snapshot());

    controller.expire(first);
    expect(container.read(undoControllerProvider)!.token, second);

    controller.expire(second);
    expect(container.read(undoControllerProvider), isNull);
    // Expiring again is a no-op.
    controller.expire(second);
    expect(container.read(undoControllerProvider), isNull);
  });

  test('undo restores the snapshot and clears the state first', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.deleted, value);
    final Completer<EditOutcome> completer = Completer<EditOutcome>();
    when(() => repo.restoreSession(value))
        .thenAnswer((_) => completer.future);

    final Future<UndoOutcome> outcome = controller.undo();
    // Cleared before the write completes, so a second tap cannot restore.
    expect(container.read(undoControllerProvider), isNull);
    expect(await controller.undo(), const UndoNothingPending());
    verify(() => repo.restoreSession(value)).called(1);

    completer.complete(restored(value));
    expect(await outcome, const UndoRestored());
    expect(container.read(undoControllerProvider), isNull);
  });

  test('a failed write reports UndoFailedException copy', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.edited, value);
    when(() => repo.restoreSession(value)).thenAnswer(
      (_) async => throw const UndoFailedException(),
    );

    expect(
      await controller.undo(),
      const UndoRejected(kUndoFailedMessage),
    );
    expect(container.read(undoControllerProvider), isNull);
  });

  test('a missing owner maps a custom UndoFailedException message', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.edited, value);
    when(() => repo.restoreSession(value)).thenAnswer(
      (_) async => throw const UndoFailedException('gone'),
    );

    expect(await controller.undo(), const UndoRejected('gone'));
  });

  test('E_ACTIVE_EXISTS keeps the spec message', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.edited, value);
    when(() => repo.restoreSession(value)).thenAnswer(
      (_) async => throw const SessionEditException(
        ValidationCode.eActiveExists,
      ),
    );

    expect(
      await controller.undo(),
      const UndoRejected('Finish or discard your current session first.'),
    );
  });

  test('E_OVERLAP fills the message from its conflict and the zone', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.deleted, value);
    when(() => repo.restoreSession(value)).thenAnswer(
      (_) async => throw SessionEditException(
        ValidationCode.eOverlap,
        conflict: OccupiedRange(
          sessionId: 's2',
          startedAt: ms(9, 0),
          endedAt: ms(9, 30),
        ),
      ),
    );

    expect(
      await controller.undo(),
      const UndoRejected(
        'This overlaps your session on Wed 11 Nov, 9:00 AM-9:30 AM.',
      ),
    );
  });

  test('an unexpected error reports the fixed copy', () async {
    final SessionSnapshot value = snapshot();
    controller.register(UndoKind.edited, value);
    when(() => repo.restoreSession(value)).thenAnswer(
      (_) async => throw StateError('boom'),
    );

    expect(
      await controller.undo(),
      const UndoRejected(kUndoFailedMessage),
    );
  });
}