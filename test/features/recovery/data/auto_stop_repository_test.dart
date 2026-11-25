@Timeout(Duration(seconds: 30))
library;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/logs/data/session_edit_repository_impl.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/data/drift_recovery_repository.dart';
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/db/db_test_utils.dart';
import '../../../helpers/fake_clock.dart';
import '../../../support/session_seed.dart';
import '../../../support/test_timeouts.dart' as timeouts;
import '../../../support/tz_zone_rules.dart';

/// Tuesday 10 November 2026, UTC; [day] 11 is the morning after.
int at(int day, int hour, [int minute = 0, int second = 0, int milli = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
    milli,
  ).millisecondsSinceEpoch;
}

/// 07:00 on 11 November 2026: the launch after the dry-run night.
final int launchNow = at(11, 7);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepositoryImpl settings;
  late DriftRecoveryRepository repo;
  late String planId;

  setUp(() async {
    db = openMemoryDb();
    planId = await defaultPlanId(db);
    clock = FakeClock(launchNow);
    settings = SettingsRepositoryImpl(db);
    await settings.setAutoStopHours(3);
    repo = DriftRecoveryRepository(
      db,
      settings,
      clock.call,
      zone: TzZoneRules(tz.UTC),
    );
  });

  tearDown(() async {
    await db.close();
  });

  void useNow(int nowMs) {
    clock = FakeClock(nowMs);
    repo = DriftRecoveryRepository(
      db,
      settings,
      clock.call,
      zone: TzZoneRules(tz.UTC),
    );
  }

  Future<void> seedDryRun() async {
    await seedSubject(db, id: 'sub1', planId: planId);
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      subjectId: 'sub1',
      startedAt: at(10, 20),
      status: dbconv.SessionStatus.running,
      note: 'chapter 1',
      segments: <(int, int?)>[
        (at(10, 20), at(10, 20, 40)),
        (at(10, 21), null),
      ],
    );
    await seedSession(
      db,
      id: 'other',
      planId: planId,
      startedAt: at(9, 7),
      endedAt: at(9, 8),
      segments: <(int, int?)>[(at(9, 7), at(9, 8))],
    );
  }

  Future<SessionRow> row(String id) =>
      (db.select(db.sessions)..where((r) => r.id.equals(id))).getSingle();

  Future<List<SegmentRow>> segmentsOf(String id) async {
    return (db.select(db.sessionSegments)
          ..where((r) => r.sessionId.equals(id))
          ..orderBy([
            (SessionSegments r) => OrderingTerm.asc(r.startAt),
          ]))
        .get();
  }

  Future<void> expectNotAppliedAndUnchanged(
    Future<AutoStopResult> Function() call,
  ) async {
    final Map<String, List<String>> before = await snapshotDatabase(db);
    final AutoStopResult result = await timeouts.within(call());
    expect(result, const AutoStopNotApplied());
    expect(await snapshotDatabase(db), before);
  }

  test('dry run A: stops at open start + 4h and marks needs review', () async {
    await seedDryRun();
    final Map<String, List<String>> before = await snapshotDatabase(db);

    final AutoStopResult result = await timeouts.within(
      repo.autoStopExpiredSession(autoStopHours: 4),
    );

    expect(result, isA<AutoStopApplied>());
    final AutoStopApplied applied = result as AutoStopApplied;
    expect(applied.sessionId, 's1');
    expect(applied.endedAtMs, at(11, 1));

    final SessionRow session = await row('s1');
    expect(session.status, dbconv.SessionStatus.completed);
    expect(session.endedAt, at(11, 1));
    expect(session.needsReview, isTrue);
    expect(session.updatedAt, launchNow);
    // Everything else on the header is untouched.
    expect(session.startedAt, at(10, 20));
    expect(session.planId, planId);
    expect(session.subjectId, 'sub1');
    expect(session.note, 'chapter 1');
    expect(session.source, dbconv.SessionSource.timer);
    expect(session.createdAt, at(10, 20));

    final List<SegmentRow> segments = await segmentsOf('s1');
    expect(segments, hasLength(2));
    expect(segments.first.endAt, at(10, 20, 40));
    expect(segments.first.updatedAt, at(10, 20));
    expect(segments.last.startAt, at(10, 21));
    expect(segments.last.endAt, at(11, 1));
    expect(segments.last.updatedAt, launchNow);
    final int duration = segments.fold<int>(
      0,
      (int sum, SegmentRow s) => sum + (s.endAt! - s.startAt),
    );
    expect(duration, const Duration(hours: 4, minutes: 40).inMilliseconds);
    // I4: ended_at equals the last segment's end.
    expect(session.endedAt, segments.last.endAt);

    final Map<String, List<String>> after = await snapshotDatabase(db);
    for (final String table in <String>['settings', 'plans', 'subjects']) {
      expect(after[table], before[table], reason: table);
    }
    expect(
      after['sessions']!.where((String r) => r.startsWith('other|')),
      before['sessions']!.where((String r) => r.startsWith('other|')),
    );
    expect(
      after['segments']!.where((String r) => r.startsWith('other-seg-0|')),
      before['segments']!.where((String r) => r.startsWith('other-seg-0|')),
    );
  });

  test('dry run B: exactly at the limit changes nothing', () async {
    await seedDryRun();
    useNow(at(11, 1));
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 4),
    );
  });

  test('dry run C: one millisecond past the limit stops at the limit', () async {
    await seedDryRun();
    useNow(at(11, 1) + 1);
    final AutoStopResult result = await timeouts.within(
      repo.autoStopExpiredSession(autoStopHours: 4),
    );
    expect(result, isA<AutoStopApplied>());
    expect((result as AutoStopApplied).endedAtMs, at(11, 1));
    expect((await segmentsOf('s1')).last.endAt, at(11, 1));
  });

  test('dry run D: a limit above the open age changes nothing', () async {
    await seedDryRun();
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 12),
    );
  });

  test('dry run E: a zero limit (auto-stop off) changes nothing', () async {
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      startedAt: at(9, 22),
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[(at(9, 22), null)],
    );
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 0),
    );
  });

  test('dry run F: a PAUSED session is never auto-stopped', () async {
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      startedAt: at(9, 0),
      status: dbconv.SessionStatus.paused,
      segments: <(int, int?)>[(at(9, 0), at(9, 1))],
    );
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 4),
    );
  });

  test('dry run G: a fresh RUNNING session changes nothing', () async {
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      startedAt: at(11, 6, 50),
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[(at(11, 6, 50), null)],
    );
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 4),
    );
  });

  test('dry run I: no active session changes nothing', () async {
    await seedSession(
      db,
      id: 'done',
      planId: planId,
      startedAt: at(9, 7),
      endedAt: at(9, 8),
      segments: <(int, int?)>[(at(9, 7), at(9, 8))],
    );
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 4),
    );
  });

  test('is idempotent: a second call is a no-op', () async {
    await seedDryRun();
    await timeouts.within(repo.autoStopExpiredSession(autoStopHours: 4));
    await expectNotAppliedAndUnchanged(
      () => repo.autoStopExpiredSession(autoStopHours: 4),
    );
  });

  test('uses the open segment start, not the session start (D2)', () async {
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      startedAt: at(10, 8),
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[
        (at(10, 8), at(10, 8, 30)),
        (at(10, 9), at(10, 9, 30)),
        (at(10, 10), null),
      ],
    );
    useNow(at(10, 15));
    final AutoStopResult result = await timeouts.within(
      repo.autoStopExpiredSession(autoStopHours: 4),
    );
    expect(result, isA<AutoStopApplied>());
    expect((result as AutoStopApplied).endedAtMs, at(10, 14));
  });

  test('a stop that won the race is not overwritten (D10)', () async {
    await seedDryRun();
    final DriftTimerRepository timer = DriftTimerRepository(
      db,
      settings,
      () => at(11, 6),
    );
    await timeouts.within(timer.stop(stopAtMs: at(11, 6)));
    final Map<String, List<String>> stopped = await snapshotDatabase(db);

    final AutoStopResult result = await timeouts.within(
      repo.autoStopExpiredSession(autoStopHours: 4),
    );

    expect(result, const AutoStopNotApplied());
    expect(await snapshotDatabase(db), stopped);
    final SessionRow session = await row('s1');
    expect(session.endedAt, at(11, 6));
    expect(session.needsReview, isFalse);
  });

  test('a new session can start after auto-stop leaves no active row', () async {
    await seedDryRun();
    await timeouts.within(repo.autoStopExpiredSession(autoStopHours: 4));
    int nextId = 0;
    final DriftTimerRepository timer = DriftTimerRepository(
      db,
      settings,
      clock.call,
      idGenerator: () => 'new-${nextId++}',
    );
    final session = await timeouts.within(timer.start(planId: planId));
    expect(session.id, 'new-0');
    expect((await row('s1')).status, dbconv.SessionStatus.completed);
  });

  test('an invariant violation rolls the whole write back', () async {
    await seedDryRun();
    // Corrupt the seed: an existing completed session overlaps the range the
    // auto-stopped session would occupy, so the post-write I6 re-check fails.
    await seedSession(
      db,
      id: 'overlap',
      planId: planId,
      startedAt: at(10, 21, 30),
      endedAt: at(10, 22),
      segments: <(int, int?)>[(at(10, 21, 30), at(10, 22))],
    );
    final Map<String, List<String>> before = await snapshotDatabase(db);

    await expectLater(
      timeouts.within(repo.autoStopExpiredSession(autoStopHours: 4)),
      throwsA(isA<StateError>()),
    );

    expect(await snapshotDatabase(db), before);
  });

  test('D14: the auto-stopped session can still be edited afterwards', () async {
    await seedDryRun();
    await timeouts.within(repo.autoStopExpiredSession(autoStopHours: 4));
    final DriftSessionEditRepository edits = DriftSessionEditRepository(
      db,
      clock.call,
    );
    final outcome = await timeouts.within(
      edits.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: planId,
          subjectId: 'sub1',
          note: 'edited',
          segments: <EditedSegment>[
            EditedSegment(
              id: 's1-seg-0',
              startAt: at(10, 20),
              endAt: at(10, 20, 30),
            ),
          ],
        ),
      ),
    );
    expect(outcome.current, isNotNull);
    expect(outcome.current!.id, 's1');
    final SessionRow session = await row('s1');
    expect(session.status, dbconv.SessionStatus.completed);
    expect(session.note, 'edited');
    // T-20's save clears needs_review (existing edit behavior); T-26 adds no
    // dedicated clear action and does not change that behavior (D14).
    expect(session.needsReview, isFalse);
  });
}