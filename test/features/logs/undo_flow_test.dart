@Timeout(Duration(seconds: 30))
library;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/providers/session_actions.dart';
import 'package:studymates/features/logs/presentation/providers/undo_controller.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../helpers/fake_clock.dart';
import '../../support/tz_zone_rules.dart';

int ms(int hour, int minute) =>
    DateTime.utc(2026, 11, 11, hour, minute).millisecondsSinceEpoch;

Future<String> generalPlanId(AppDatabase db) async {
  final PlanRow row =
      await (db.select(db.plans)..where((Plans p) => p.isDefault.equals(true)))
          .getSingle();
  return row.id;
}

Future<void> seedSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
}) {
  return db.into(db.subjects).insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> seedSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  String? note,
  bool needsReview = false,
  required List<(int, int?)> segments,
  int? createdAt,
  int? updatedAt,
}) async {
  await db.transaction(() async {
    await db.into(db.sessions).insert(
          SessionsCompanion.insert(
            id: id,
            planId: planId,
            subjectId: Value<String?>(subjectId),
            startedAt: startedAt,
            endedAt: Value<int?>(endedAt),
            status: dbconv.SessionStatus.completed,
            source: dbconv.SessionSource.timer,
            note: Value<String?>(note),
            needsReview: Value<bool>(needsReview),
            createdAt: createdAt ?? startedAt,
            updatedAt: updatedAt ?? endedAt ?? startedAt,
          ),
        );
    for (int i = 0; i < segments.length; i++) {
      final (int start, int? end) = segments[i];
      await db.into(db.sessionSegments).insert(
            SessionSegmentsCompanion.insert(
              id: '$id-seg-$i',
              sessionId: id,
              startAt: start,
              endAt: Value<int?>(end),
              createdAt: createdAt ?? startedAt,
              updatedAt: createdAt ?? startedAt,
            ),
          );
    }
  });
}

Duration durationOf(SessionSnapshot snapshot, int nowMs) {
  return sessionDuration(
    <Segment>[
      for (final SegmentSnapshot segment in snapshot.segments)
        Segment(
          id: segment.id,
          startAt: segment.startAt,
          endAt: segment.endAt,
        ),
    ],
    nowMs,
  );
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late ProviderContainer container;
  late SessionEditRepository repo;
  late SessionActions actions;
  late UndoController undo;
  late String general;

  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    general = await generalPlanId(db);
    await seedSubject(db, id: 'sub-1', planId: general, name: 'English');
    clock = FakeClock(ms(12, 0));
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
      ],
    );
    addTearDown(container.dispose);
    repo = container.read(sessionEditRepositoryProvider);
    actions = container.read(sessionActionsProvider);
    undo = container.read(undoControllerProvider.notifier);
    await seedSession(
      db,
      id: 's1',
      planId: general,
      subjectId: 'sub-1',
      startedAt: ms(8, 0),
      endedAt: ms(10, 0),
      note: 'original',
      needsReview: true,
      createdAt: ms(7, 0),
      updatedAt: ms(10, 0),
      segments: <(int, int?)>[
        (ms(8, 0), ms(8, 40)),
        (ms(9, 10), ms(10, 0)),
      ],
    );
  });

  SessionEditInput editOf(SessionSnapshot snapshot) {
    return SessionEditInput(
      sessionId: 's1',
      planId: snapshot.planId,
      subjectId: snapshot.subjectId,
      note: 'edited',
      segments: <EditedSegment>[
        for (final SegmentSnapshot segment in snapshot.segments)
          if (segment.endAt != null)
            EditedSegment(
              id: segment.id,
              startAt: segment.startAt,
              endAt: segment.endAt!,
            ),
      ],
    );
  }

  test('U1 delete then Undo restores the exact session and segments', () async {
    final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;

    await actions.delete('s1');
    expect(await repo.getSessionSnapshot('s1'), isNull);
    expect(container.read(undoControllerProvider)!.kind, UndoKind.deleted);

    expect(await undo.undo(), const UndoRestored());
    final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;

    expect(after, before);
    expect(after.segments.map((SegmentSnapshot s) => s.id).toList(),
        <String>['s1-seg-0', 's1-seg-1']);
    expect(after.createdAt, ms(7, 0));
    expect(after.updatedAt, ms(10, 0));
    expect(after.needsReview, isTrue);
    expect(durationOf(after, clock.now), const Duration(minutes: 90));
    expect(container.read(undoControllerProvider), isNull);
  });

  test('U2 edit then Undo restores the note, the time and updated_at', () async {
    final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;

    await actions.saveEdit(editOf(before));
    final SessionSnapshot edited = (await repo.getSessionSnapshot('s1'))!;
    expect(edited.note, 'edited');
    expect(edited.updatedAt, clock.now);
    expect(container.read(undoControllerProvider)!.kind, UndoKind.edited);

    expect(await undo.undo(), const UndoRestored());
    final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;

    expect(after, before);
    expect(after.note, 'original');
    expect(after.updatedAt, ms(10, 0));
    expect(durationOf(after, clock.now), const Duration(minutes: 90));
  });

  test('U3 a new session over the old range rejects the Undo with E_OVERLAP',
      () async {
    await actions.delete('s1');
    await seedSession(
      db,
      id: 's3',
      planId: general,
      startedAt: ms(9, 0),
      endedAt: ms(9, 30),
      segments: <(int, int?)>[(ms(9, 0), ms(9, 30))],
    );

    expect(
      await undo.undo(),
      const UndoRejected(
        'This overlaps your session on Wed 11 Nov, 9:00 AM-9:30 AM.',
      ),
    );
    expect(await repo.getSessionSnapshot('s1'), isNull);
    expect(await repo.getSessionSnapshot('s3'), isNotNull);
    expect(container.read(undoControllerProvider), isNull);
  });

  test('U4 two changes in a row make only the latest change undoable', () async {
    final SessionSnapshot first = (await repo.getSessionSnapshot('s1'))!;
    await seedSession(
      db,
      id: 's2',
      planId: general,
      startedAt: ms(10, 30),
      endedAt: ms(11, 0),
      note: 'second',
      segments: <(int, int?)>[(ms(10, 30), ms(11, 0))],
    );

    await actions.saveEdit(editOf(first));
    final SessionSnapshot second = (await repo.getSessionSnapshot('s2'))!;
    await actions.delete('s2');
    expect(container.read(undoControllerProvider)!.kind, UndoKind.deleted);

    expect(await undo.undo(), const UndoRestored());
    expect(await repo.getSessionSnapshot('s2'), second);
    final SessionSnapshot stillEdited = (await repo.getSessionSnapshot('s1'))!;
    expect(stillEdited.note, 'edited');
  });

  test('U5 Undo with nothing pending writes nothing', () async {
    expect(await undo.undo(), const UndoNothingPending());
    expect(await repo.getSessionSnapshot('s1'), isNotNull);
  });
}
