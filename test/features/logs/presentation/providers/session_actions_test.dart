import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/providers/session_actions.dart';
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

SessionSnapshot snapshot({String id = 's1'}) {
  return SessionSnapshot(
    id: id,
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

SessionEditInput input() {
  return SessionEditInput(
    sessionId: 's1',
    planId: 'plan-1',
    subjectId: 'sub-1',
    note: 'edited',
    segments: <EditedSegment>[
      EditedSegment(id: 's1-seg-0', startAt: ms(8, 0), endAt: ms(8, 40)),
    ],
  );
}

void main() {
  late MockSessionEditRepository repo;
  late ProviderContainer container;
  late SessionActions actions;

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
    actions = container.read(sessionActionsProvider);
  });

  test('saveEdit snapshots before the write and registers edited', () async {
    final SessionSnapshot before = snapshot();
    final SessionEditInput value = input();
    final EditOutcome outcome = EditOutcome(
      previous: before,
      current: before,
    );
    when(() => repo.getSessionSnapshot('s1'))
        .thenAnswer((_) async => before);
    when(() => repo.saveEditedSession(value))
        .thenAnswer((_) async => outcome);

    expect(await actions.saveEdit(value), outcome);
    verifyInOrder([
      () => repo.getSessionSnapshot('s1'),
      () => repo.saveEditedSession(value),
    ]);

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending, isNotNull);
    expect(pending!.kind, UndoKind.edited);
    expect(pending.snapshot, before);
    expect(pending.message, 'Session updated');
  });

  test('delete snapshots before the write and registers deleted', () async {
    final SessionSnapshot before = snapshot();
    when(() => repo.getSessionSnapshot('s1'))
        .thenAnswer((_) async => before);
    when(() => repo.deleteSession('s1'))
        .thenAnswer((_) async => EditOutcome(previous: before));

    final EditOutcome outcome = await actions.delete('s1');
    expect(outcome.current, isNull);
    verifyInOrder([
      () => repo.getSessionSnapshot('s1'),
      () => repo.deleteSession('s1'),
    ]);

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending!.kind, UndoKind.deleted);
    expect(pending.snapshot, before);
    expect(pending.message, 'Session deleted');
  });

  test('removePause registers pauseRemoved', () async {
    final SessionSnapshot before = snapshot();
    when(() => repo.getSessionSnapshot('s1'))
        .thenAnswer((_) async => before);
    when(
      () => repo.mergeAdjacentSegments(
        sessionId: 's1',
        firstSegmentIndex: 0,
      ),
    ).thenAnswer((_) async => EditOutcome(previous: before, current: before));

    await actions.removePause(sessionId: 's1', firstSegmentIndex: 0);
    verify(
      () => repo.mergeAdjacentSegments(
        sessionId: 's1',
        firstSegmentIndex: 0,
      ),
    ).called(1);

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending!.kind, UndoKind.pauseRemoved);
    expect(pending.message, 'Pause removed');
  });

  test('a rejected write registers nothing and rethrows', () async {
    final SessionSnapshot before = snapshot();
    final SessionEditInput value = input();
    when(() => repo.getSessionSnapshot('s1'))
        .thenAnswer((_) async => before);
    when(() => repo.saveEditedSession(value)).thenAnswer(
      (_) async => throw const SessionEditException(ValidationCode.eFuture),
    );

    await expectLater(
      actions.saveEdit(value),
      throwsA(isA<SessionEditException>()),
    );
    expect(container.read(undoControllerProvider), isNull);
  });

  test('a missing snapshot runs the write but offers no Undo', () async {
    final SessionEditInput value = input();
    when(() => repo.getSessionSnapshot('s1')).thenAnswer((_) async => null);
    when(() => repo.saveEditedSession(value)).thenAnswer(
      (_) async => const EditOutcome(),
    );

    await actions.saveEdit(value);
    verify(() => repo.saveEditedSession(value)).called(1);
    expect(container.read(undoControllerProvider), isNull);
  });

  test('a later action replaces the earlier pending Undo', () async {
    final SessionSnapshot first = snapshot(id: 's1');
    final SessionSnapshot second = snapshot(id: 's2');
    when(() => repo.getSessionSnapshot('s1'))
        .thenAnswer((_) async => first);
    when(() => repo.getSessionSnapshot('s2'))
        .thenAnswer((_) async => second);
    when(() => repo.deleteSession('s1'))
        .thenAnswer((_) async => EditOutcome(previous: first));
    when(() => repo.deleteSession('s2'))
        .thenAnswer((_) async => EditOutcome(previous: second));

    await actions.delete('s1');
    final int firstToken = container.read(undoControllerProvider)!.token;
    await actions.delete('s2');
    final PendingUndo pending = container.read(undoControllerProvider)!;
    expect(pending.snapshot, second);
    expect(pending.token, greaterThan(firstToken));

    container.read(undoControllerProvider.notifier).expire(firstToken);
    expect(container.read(undoControllerProvider)!.token, pending.token);
  });
}
