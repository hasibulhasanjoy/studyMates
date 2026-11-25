import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/logs/presentation/session_detail_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../helpers/fake_clock.dart';

class MockLogRepository extends Mock implements LogRepository {}

class MockSessionEditRepository extends Mock implements SessionEditRepository {}

int ms(int hour, int minute, {int day = 10}) =>
    DateTime(2026, 11, day, hour, minute).millisecondsSinceEpoch;

LogSessionItem itemFor({
  String id = 's1',
  String planId = 'p1',
  String? subjectId = 'sub1',
  String? note = 'original',
  SessionStatus status = SessionStatus.completed,
  int? endedAt = 0,
  List<(int, int?)> segments = const <(int, int?)>[
    (0, 0),
  ],
}) {
  final List<Segment> mapped = <Segment>[
    for (int i = 0; i < segments.length; i++)
      Segment(
        id: '$id-seg-$i',
        startAt: segments[i].$1,
        endAt: segments[i].$2,
      ),
  ];
  return LogSessionItem(
    session: Session(
      id: id,
      planId: planId,
      subjectId: subjectId,
      startedAt: mapped.isEmpty ? ms(8, 0) : mapped.first.startAt,
      endedAt: status == SessionStatus.completed ? endedAt : null,
      status: status,
      source: SessionSource.timer,
      note: note,
      needsReview: false,
      createdAt: ms(8, 0),
      updatedAt: ms(10, 0),
      segments: mapped,
    ),
    planName: 'General',
    planColorArgb: 0xFF5B5BD6,
    subjectName: subjectId == null ? null : 'English',
    subjectColorArgb: subjectId == null ? null : 0xFFF2705E,
  );
}

/// The default two-segment session: 8:00-8:40 and 9:10-10:00.
LogSessionItem defaultItem({SessionStatus status = SessionStatus.completed}) {
  return itemFor(
    status: status,
    endedAt: ms(10, 0),
    segments: <(int, int?)>[
      (ms(8, 0), ms(8, 40)),
      (ms(9, 10), ms(10, 0)),
    ],
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      SessionEditInput(
        sessionId: 'fallback',
        planId: 'fallback',
        subjectId: null,
        note: null,
        segments: const <EditedSegment>[],
      ),
    );
  });

  late MockLogRepository logs;
  late MockSessionEditRepository edits;
  late FakeClock clock;
  late ProviderContainer container;

  SessionDetailController controllerFor([SessionDetailArgs? args]) {
    final SessionDetailArgs resolved = args ?? const SessionDetailArgs('s1');
    return container.read(
      sessionDetailControllerProvider(resolved).notifier,
    );
  }

  SessionDetailState stateFor([SessionDetailArgs? args]) {
    final SessionDetailArgs resolved = args ?? const SessionDetailArgs('s1');
    return container.read(sessionDetailControllerProvider(resolved));
  }

  setUp(() {
    logs = MockLogRepository();
    edits = MockSessionEditRepository();
    clock = FakeClock(ms(12, 0));
    when(
      () => edits.findOverlappingSession(
        sessionId: any(named: 'sessionId'),
        startMs: any(named: 'startMs'),
        endMs: any(named: 'endMs'),
        nowMs: any(named: 'nowMs'),
      ),
    ).thenAnswer((_) async => null);
    // SessionActions snapshots before every undoable write (T-23).
    when(() => edits.getSessionSnapshot(any()))
        .thenAnswer((_) async => null);
    container = ProviderContainer(
      overrides: [
        logRepositoryProvider.overrideWithValue(logs),
        sessionEditRepositoryProvider.overrideWithValue(edits),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(const DeviceZone()),
        dayStartMinutesProvider.overrideWithValue(4 * 60),
      ],
    );
    addTearDown(container.dispose);
  });

  /// Keeps an auto-dispose provider alive for the duration of one test.
  void hold([SessionDetailArgs? args]) {
    final ProviderSubscription<SessionDetailState> subscription =
        container.listen<SessionDetailState>(
          sessionDetailControllerProvider(
            args ?? const SessionDetailArgs('s1'),
          ),
          (SessionDetailState? previous, SessionDetailState next) {},
        );
    addTearDown(subscription.close);
  }

  Future<SessionDetailController> loaded([
    LogSessionItem? item,
    SessionDetailArgs? args,
  ]) async {
    when(() => logs.getSession(any())).thenAnswer(
      (_) async => item ?? defaultItem(),
    );
    hold(args);
    final SessionDetailController controller = controllerFor(args);
    await controller.load();
    await pumpEventQueue();
    return controller;
  }

  group('load', () {
    test('loads a completed session and finishes the overlap check', () async {
      await loaded();
      final SessionDetailState state = stateFor();

      expect(state.status, SessionDetailStatus.ready);
      expect(state.original?.id, 's1');
      expect(state.draft?.segments, hasLength(2));
      expect(state.originalDraft, state.draft);
      expect(state.issues, isEmpty);
      expect(state.isReadOnly, isFalse);
      expect(state.isCheckingOverlap, isFalse);
      expect(state.isDirty, isFalse);
      expect(state.canSave, isFalse);
    });

    test('a missing session becomes notFound with the §15 message', () async {
      when(() => logs.getSession('gone')).thenAnswer((_) async => null);
      hold(const SessionDetailArgs('gone'));
      final SessionDetailController controller = controllerFor(
        const SessionDetailArgs('gone'),
      );
      await controller.load();

      final SessionDetailState state = stateFor(
        const SessionDetailArgs('gone'),
      );
      expect(state.status, SessionDetailStatus.notFound);
      expect(state.errorMessage, 'This item no longer exists.');
    });

    test('a repository failure becomes an error state', () async {
      when(() => logs.getSession('s1')).thenThrow(Exception('boom'));
      hold();
      final SessionDetailController controller = controllerFor();
      await controller.load();

      expect(stateFor().status, SessionDetailStatus.error);
      expect(stateFor().errorMessage, isNotNull);
    });

    test('a second load after ready does not query again', () async {
      final SessionDetailController controller = await loaded();
      await controller.load();
      verify(() => logs.getSession('s1')).called(1);
    });

    test('RUNNING is read-only and closes the open segment at now', () async {
      await loaded(
        itemFor(
          status: SessionStatus.running,
          segments: <(int, int?)>[(ms(11, 0), null)],
        ),
      );
      final SessionDetailState state = stateFor();

      expect(state.isReadOnly, isTrue);
      expect(state.draft?.segments.single.endMs, clock.now);
      expect(state.canSave, isFalse);
      expect(state.canDelete, isFalse);
    });

    test('PAUSED is read-only too', () async {
      await loaded(
        itemFor(
          status: SessionStatus.paused,
          segments: <(int, int?)>[(ms(11, 0), ms(11, 10))],
        ),
      );
      expect(stateFor().isReadOnly, isTrue);
      expect(stateFor().canSave, isFalse);
    });

    test('the injected draft factory is used and can start empty', () async {
      final SessionDetailArgs args = SessionDetailArgs(
        's1',
        draftFactory: (Session session, int nowMs) => SessionDraft(
          sessionId: session.id,
          planId: session.planId,
          subjectId: session.subjectId,
          note: session.note,
          segments: const <DraftSegment>[],
        ),
      );
      await loaded(defaultItem(), args);

      final SessionDetailState state = stateFor(args);
      expect(state.draft?.segments, isEmpty);
      expect(
        state.issues.single.code,
        ValidationCode.eNoTime.code,
      );
    });
  });

  group('editing', () {
    test('setNote marks dirty and re-validates synchronously', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('new note');
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.draft?.note, 'new note');
      expect(state.isDirty, isTrue);
      expect(state.canSave, isTrue);
      // Note edits do not re-run the overlap query.
      verify(() => edits.findOverlappingSession(
        sessionId: 's1',
        startMs: ms(8, 0),
        endMs: ms(10, 0),
        nowMs: clock.now,
      )).called(1);
    });

    test('a note over 280 characters blocks Save', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('x' * 281);
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.issues.single.code, ValidationCode.eNoteTooLong.code);
      expect(state.issues.single.segmentKey, isNull);
      expect(state.sessionIssues, hasLength(1));
      expect(state.canSave, isFalse);
    });

    test('a whitespace-only note stays raw and is dirty against the original',
        () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('   ');
      expect(stateFor().draft?.note, '   ');
      expect(stateFor().isDirty, isTrue);
      expect(stateFor().canSave, isTrue);
    });

    test('updateSegment applies new times and sorts the list', () async {
      final SessionDetailController controller = await loaded();
      controller.updateSegment(
        DraftSegment(key: 's1-seg-1', startMs: ms(7, 0), endMs: ms(7, 30)),
      );
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.draft?.segments.first.key, 's1-seg-1');
      expect(state.draft?.segments.first.startMs, ms(7, 0));
      expect(state.isDirty, isTrue);
      expect(state.canSave, isTrue);
    });

    test('end before start is a segment-level issue and skips the query',
        () async {
      final SessionDetailController controller = await loaded();
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(8, 40), endMs: ms(8, 0)),
      );
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.issues.single.segmentKey, 's1-seg-0');
      expect(state.issues.single.code, ValidationCode.eEndBeforeStart.code);
      expect(state.issueFor('s1-seg-0')?.message,
          'End time must be after start time.');
      expect(state.canSave, isFalse);
    });

    test('a past overlap becomes a session-level §15 issue', () async {
      when(() => edits.findOverlappingSession(
        sessionId: 's1',
        startMs: ms(7, 0),
        endMs: ms(10, 0),
        nowMs: clock.now,
      )).thenAnswer(
        (_) async => OccupiedRange(
          sessionId: 'other',
          startedAt: ms(7, 10),
          endedAt: ms(7, 20),
        ),
      );
      final SessionDetailController controller = await loaded();
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(7, 0), endMs: ms(7, 30)),
      );
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.issues.single.code, ValidationCode.eOverlap.code);
      expect(state.issues.single.segmentKey, isNull);
      expect(state.issues.single.message,
          'This overlaps your session on Tue 10 Nov, 7:10 AM-7:20 AM.');
      expect(state.canSave, isFalse);
    });

    test('a stale overlap result is ignored', () async {
      final List<Completer<OccupiedRange?>> pending =
          <Completer<OccupiedRange?>>[];
      when(() => edits.findOverlappingSession(
        sessionId: any(named: 'sessionId'),
        startMs: any(named: 'startMs'),
        endMs: any(named: 'endMs'),
        nowMs: any(named: 'nowMs'),
      )).thenAnswer((_) {
        final Completer<OccupiedRange?> completer =
            Completer<OccupiedRange?>();
        pending.add(completer);
        return completer.future;
      });

      final SessionDetailController controller = await loaded();
      expect(pending, hasLength(1));

      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(7, 0), endMs: ms(7, 30)),
      );
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(6, 0), endMs: ms(6, 30)),
      );
      expect(pending, hasLength(3));

      pending[2].complete(
        OccupiedRange(
          sessionId: 'latest',
          startedAt: ms(6, 10),
          endedAt: ms(6, 20),
        ),
      );
      await pumpEventQueue();
      pending[1].complete(null);
      pending[0].complete(null);
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.issues.single.message, contains('6:10 AM-6:20 AM'));
      expect(state.isCheckingOverlap, isFalse);
    });

    test('add, remove and merge update the draft', () async {
      final SessionDetailController controller = await loaded();
      final DraftSegment added = DraftSegment(
        key: 'new',
        startMs: ms(10, 0),
        endMs: ms(10, 30),
      );
      controller.addSegment(added);
      await pumpEventQueue();
      expect(stateFor().draft?.segments, hasLength(3));
      expect(stateFor().issueFor('new'), isNull);

      controller.removeSegment('new');
      expect(stateFor().draft?.segments, hasLength(2));

      controller.mergeWithNext('s1-seg-0');
      expect(stateFor().draft?.segments, hasLength(1));
      expect(stateFor().draft?.segments.single.startMs, ms(8, 0));
      expect(stateFor().draft?.segments.single.endMs, ms(10, 0));
    });

    test('the last segment cannot be removed', () async {
      final SessionDetailController controller = await loaded();
      controller.removeSegment('s1-seg-0');
      controller.removeSegment('s1-seg-1');
      expect(stateFor().draft?.segments, hasLength(1));
      expect(stateFor().draft?.canRemoveSegment, isFalse);
    });

    test('setSubjectSelection changes plan and subject and marks dirty',
        () async {
      final SessionDetailController controller = await loaded();
      controller.setSubjectSelection(
        const SubjectSelection(planId: 'p2', subjectId: 'sub2'),
      );
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.draft?.planId, 'p2');
      expect(state.draft?.subjectId, 'sub2');
      expect(state.isDirty, isTrue);
      expect(state.canSave, isTrue);
    });

    test('newSegmentDraft starts at the last end and lasts 15 minutes',
        () async {
      final SessionDetailController controller = await loaded();
      final DraftSegment segment = controller.newSegmentDraft();
      expect(segment.startMs, ms(10, 0));
      expect(segment.endMs, ms(10, 15));
    });

    test('newSegmentDraft clamps the end to now', () async {
      clock.now = ms(10, 5);
      final SessionDetailController controller = await loaded();
      final DraftSegment segment = controller.newSegmentDraft();
      expect(segment.startMs, ms(10, 0));
      expect(segment.endMs, ms(10, 5));
    });

    test('newSegmentDraft falls back to now-15m..now for an empty draft',
        () async {
      final SessionDetailArgs args = SessionDetailArgs(
        's1',
        draftFactory: (Session session, int nowMs) => SessionDraft(
          sessionId: session.id,
          planId: session.planId,
          subjectId: session.subjectId,
          segments: const <DraftSegment>[],
        ),
      );
      final SessionDetailController controller = await loaded(defaultItem(), args);
      final DraftSegment segment = controller.newSegmentDraft();
      expect(segment.startMs, ms(11, 45));
      expect(segment.endMs, ms(12, 0));
    });

    test('an invalid session stays read-only for every edit method', () async {
      final SessionDetailController controller = await loaded(
        itemFor(
          status: SessionStatus.running,
          segments: <(int, int?)>[(ms(11, 0), null)],
        ),
      );
      final SessionDraft before = stateFor().draft!;
      controller.setNote('x');
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(11, 0), endMs: ms(11, 30)),
      );
      controller.addSegment(
        DraftSegment(key: 'new', startMs: ms(11, 30), endMs: ms(11, 40)),
      );
      controller.removeSegment('s1-seg-0');
      controller.mergeWithNext('s1-seg-0');
      controller.setSubjectSelection(
        const SubjectSelection(planId: 'p2'),
      );
      await pumpEventQueue();
      expect(stateFor().draft, before);
    });

    test('discardChanges restores the baseline and clears issues', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('changed');
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(8, 40), endMs: ms(8, 0)),
      );
      await pumpEventQueue();
      expect(stateFor().isDirty, isTrue);

      controller.discardChanges();
      await pumpEventQueue();

      final SessionDetailState state = stateFor();
      expect(state.draft, state.originalDraft);
      expect(state.isDirty, isFalse);
      expect(state.issues, isEmpty);
      expect(state.studyDayShift, isNull);
    });
  });

  group('study day shift', () {
    test('moving the first start before 04:00 shifts the study day', () async {
      final SessionDetailController controller = await loaded();
      clock.now = ms(12, 0);
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(3, 0), endMs: ms(3, 40)),
      );
      await pumpEventQueue();

      expect(
        stateFor().studyDayShift,
        DateTime.utc(2026, 11, 9),
      );
    });

    test('moving within the same study day has no note', () async {
      final SessionDetailController controller = await loaded();
      controller.updateSegment(
        DraftSegment(key: 's1-seg-0', startMs: ms(5, 0), endMs: ms(5, 40)),
      );
      await pumpEventQueue();
      expect(stateFor().studyDayShift, isNull);
    });
  });

  group('save', () {
    test('a valid save sends the draft and ends in saved', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('  new note  ');
      await pumpEventQueue();
      when(() => edits.saveEditedSession(any())).thenAnswer(
        (_) async => const EditOutcome(previous: null, current: null),
      );

      await controller.save();

      expect(stateFor().status, SessionDetailStatus.saved);
      final SessionEditInput input =
          verify(() => edits.saveEditedSession(captureAny()))
              .captured
              .single as SessionEditInput;
      expect(input.sessionId, 's1');
      expect(input.segments, hasLength(2));
      expect(input.note, '  new note  ');
    });

    test('a §15 rejection keeps the screen ready with the message', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('changed');
      await pumpEventQueue();
      when(() => edits.saveEditedSession(any())).thenThrow(
        SessionEditException(ValidationCode.eFuture),
      );

      await controller.save();

      final SessionDetailState state = stateFor();
      expect(state.status, SessionDetailStatus.ready);
      expect(state.isSaving, isFalse);
      expect(state.issues.single.code, ValidationCode.eFuture.code);
      expect(state.issues.single.message, 'Time cannot be in the future.');
      expect(state.canSave, isFalse);
    });

    test('an overlap rejection carries the conflict message', () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('changed');
      await pumpEventQueue();
      when(() => edits.saveEditedSession(any())).thenThrow(
        SessionEditException(
          ValidationCode.eOverlap,
          conflict: OccupiedRange(
            sessionId: 'other',
            startedAt: ms(9, 0),
            endedAt: ms(9, 30),
          ),
        ),
      );

      await controller.save();

      expect(stateFor().issues.single.code, ValidationCode.eOverlap.code);
      expect(
        stateFor().issues.single.message,
        'This overlaps your session on Tue 10 Nov, 9:00 AM-9:30 AM.',
      );
    });

    test('cannot save while not dirty or while saving', () async {
      final SessionDetailController controller = await loaded();
      await controller.save();
      verifyNever(() => edits.saveEditedSession(any()));

      controller.setNote('x');
      await pumpEventQueue();
      final Completer<EditOutcome> pending = Completer<EditOutcome>();
      when(() => edits.saveEditedSession(any()))
          .thenAnswer((_) => pending.future);
      final Future<void> first = controller.save();
      expect(stateFor().isSaving, isTrue);
      expect(stateFor().canSave, isFalse);
      await controller.save();
      verify(() => edits.saveEditedSession(any())).called(1);

      pending.complete(EditOutcome(previous: null, current: null));
      await first;
    });

    test('an unexpected save failure shows a message and stays ready',
        () async {
      final SessionDetailController controller = await loaded();
      controller.setNote('x');
      await pumpEventQueue();
      when(() => edits.saveEditedSession(any()))
          .thenThrow(Exception('disk full'));

      await controller.save();

      final SessionDetailState state = stateFor();
      expect(state.status, SessionDetailStatus.ready);
      expect(state.isSaving, isFalse);
      expect(state.errorMessage, contains('Could not save'));
      expect(state.canSave, isTrue);
    });
  });

  group('delete', () {
    test('deleting ends in deleted', () async {
      final SessionDetailController controller = await loaded();
      when(() => edits.deleteSession('s1')).thenAnswer(
        (_) async => const EditOutcome(previous: null, current: null),
      );

      await controller.deleteSession();

      expect(stateFor().status, SessionDetailStatus.deleted);
      verify(() => edits.deleteSession('s1')).called(1);
    });

    test('a rejected delete shows the §15 message and stays ready', () async {
      final SessionDetailController controller = await loaded();
      when(() => edits.deleteSession('s1')).thenThrow(
        SessionEditException(ValidationCode.eSessionNotCompleted),
      );

      await controller.deleteSession();

      final SessionDetailState state = stateFor();
      expect(state.status, SessionDetailStatus.ready);
      expect(state.isDeleting, isFalse);
      expect(state.errorMessage, 'Finish this session before editing it.');
    });
  });
}
