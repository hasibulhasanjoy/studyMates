@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/entity_totals.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_range_selection.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';

/// T-32 step 10: the Library totals and the Stats screen must agree.
///
/// Library cards, the Plan Detail header and both sparklines read
/// [entityTotalsProvider], which derives its numbers from the whole
/// COMPLETED session stream. The Stats screen reads [statsResultProvider],
/// which asks the StatsCalculator about one range. This file proves both
/// paths produce identical numbers when the range covers every session,
/// and that they keep agreeing after an edit and after a delete.
late AppDatabase db;
late TzZoneRules dhaka;

int dhakaAt(int year, int month, int day, int hour, [int minute = 0]) =>
    dhaka.fromWallClock(DateOnly(year, month, day), hour * 60 + minute);

int mins(int value) => Duration(minutes: value).inMilliseconds;

/// A Month range wide enough to contain every session these tests seed.
const StatsSelection november = StatsSelection(
  kind: StatsRangeKind.month,
  selectedDate: DateOnly(2026, 11, 15),
);

ProviderContainer makeContainer({required int nowMs}) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      zoneRulesProvider.overrideWithValue(dhaka),
      dayStartMinutesProvider.overrideWithValue(0),
      clockProvider.overrideWithValue(() => nowMs),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Waits until [provider] emits a value satisfying [test].
Future<T> awaitStreamValue<T>(
  ProviderContainer container,
  StreamProvider<T> provider,
  bool Function(T value) test,
) {
  final Completer<T> completer = Completer<T>();
  final ProviderSubscription<AsyncValue<T>> subscription = container
      .listen<AsyncValue<T>>(provider, (_, AsyncValue<T> next) {
        final T? value = next.value;
        if (!completer.isCompleted && value != null && test(value)) {
          completer.complete(value);
        }
      }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

Future<EntityTotals> awaitTotals(
  ProviderContainer container,
  bool Function(EntityTotals totals) test,
) {
  final Completer<EntityTotals> completer = Completer<EntityTotals>();
  final ProviderSubscription<AsyncValue<EntityTotals>> subscription = container
      .listen<AsyncValue<EntityTotals>>(entityTotalsProvider, (
        _,
        AsyncValue<EntityTotals> next,
      ) {
        final EntityTotals? value = next.value;
        if (!completer.isCompleted && value != null && test(value)) {
          completer.complete(value);
        }
      }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

Future<StatsResult> awaitStats(
  ProviderContainer container, {
  bool Function(StatsResult result) test = _anyStats,
}) {
  return awaitStreamValue<StatsResult>(
    container,
    statsResultProvider(november),
    test,
  );
}

bool _anyStats(StatsResult result) => true;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.doWhenOpened((_) async {});
  });

  tearDown(() async {
    await db.close();
  });

  test('Library totals equal StatsCalculator for a covering month', () async {
    final ProviderContainer container = makeContainer(
      nowMs: dhakaAt(2026, 11, 9, 12),
    );
    await seedPlan(db, id: 'p1');
    await seedPlan(db, id: 'p2', name: 'IELTS', color: 0xFFF2705E);
    await seedSubject(db, id: 's1', planId: 'p1');
    await seedSubject(db, id: 's2', planId: 'p2', name: 'Math');

    // p1 / English: 90 minutes.
    await seedSession(
      db,
      id: 'a',
      planId: 'p1',
      subjectId: 's1',
      startedAt: dhakaAt(2026, 11, 5, 8),
      endedAt: dhakaAt(2026, 11, 5, 9, 30),
      segments: [(dhakaAt(2026, 11, 5, 8), dhakaAt(2026, 11, 5, 9, 30))],
    );
    // p1 / No subject: 30 minutes.
    await seedSession(
      db,
      id: 'b',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 6, 9),
      endedAt: dhakaAt(2026, 11, 6, 9, 30),
      segments: [(dhakaAt(2026, 11, 6, 9), dhakaAt(2026, 11, 6, 9, 30))],
    );
    // p2 / Math: 45 minutes.
    await seedSession(
      db,
      id: 'c',
      planId: 'p2',
      subjectId: 's2',
      startedAt: dhakaAt(2026, 11, 7, 10),
      endedAt: dhakaAt(2026, 11, 7, 10, 45),
      segments: [(dhakaAt(2026, 11, 7, 10), dhakaAt(2026, 11, 7, 10, 45))],
    );
    // p1 / English: 20 flagged minutes still count (FR-EDT-7).
    await seedSession(
      db,
      id: 'd',
      planId: 'p1',
      subjectId: 's1',
      needsReview: true,
      startedAt: dhakaAt(2026, 11, 8, 11),
      endedAt: dhakaAt(2026, 11, 8, 11, 20),
      segments: [(dhakaAt(2026, 11, 8, 11), dhakaAt(2026, 11, 8, 11, 20))],
    );
    // p2 / Math: two segments totalling 15 minutes (pauses are not time).
    await seedSession(
      db,
      id: 'e',
      planId: 'p2',
      subjectId: 's2',
      startedAt: dhakaAt(2026, 11, 9, 8),
      endedAt: dhakaAt(2026, 11, 9, 8, 25),
      segments: [
        (dhakaAt(2026, 11, 9, 8), dhakaAt(2026, 11, 9, 8, 10)),
        (dhakaAt(2026, 11, 9, 8, 20), dhakaAt(2026, 11, 9, 8, 25)),
      ],
    );
    // Active sessions never contribute.
    await seedSession(
      db,
      id: 'running',
      planId: 'p1',
      subjectId: 's1',
      status: dbconv.SessionStatus.running,
      startedAt: dhakaAt(2026, 11, 9, 9),
      segments: [(dhakaAt(2026, 11, 9, 9), null)],
    );
    await seedSession(
      db,
      id: 'paused',
      planId: 'p2',
      subjectId: 's2',
      status: dbconv.SessionStatus.paused,
      startedAt: dhakaAt(2026, 11, 9, 10),
      segments: [(dhakaAt(2026, 11, 9, 10), null)],
    );

    final EntityTotals library = await awaitTotals(
      container,
      (EntityTotals totals) => totals.allTimeMs > 0,
    );
    final StatsResult stats = await awaitStats(container);

    expect(library.planTotal('p1'), mins(140));
    expect(library.planTotal('p2'), mins(60));
    expect(library.subjectTotal('s1'), mins(110));
    expect(library.subjectTotal('s2'), mins(60));
    expect(library.noSubjectTotal('p1'), mins(30));
    expect(library.allTimeMs, mins(200));

    expect(library, EntityTotals.fromStats(stats));
    expect(stats.totalMs, library.allTimeMs);
    for (final PlanTotal plan in stats.plans) {
      expect(
        library.planTotal(plan.planId),
        plan.totalMs,
        reason: plan.planName,
      );
    }
    final PlanTotal bcs = stats.plans.firstWhere(
      (PlanTotal plan) => plan.planId == 'p1',
    );
    final SubjectTotal noSubject = bcs.subjects.firstWhere(
      (SubjectTotal subject) => subject.subjectId == null,
    );
    expect(noSubject.totalMs, mins(30));
    expect(library.noSubjectTotal('p1'), noSubject.totalMs);
  });

  test('an edit and a delete move the Library and Stats together', () async {
    final ProviderContainer container = makeContainer(
      nowMs: dhakaAt(2026, 11, 9, 12),
    );
    await seedPlan(db, id: 'p1');
    await seedSubject(db, id: 's1', planId: 'p1');
    final int start = dhakaAt(2026, 11, 5, 8);
    await seedSession(
      db,
      id: 'x',
      planId: 'p1',
      subjectId: 's1',
      startedAt: start,
      endedAt: start + mins(60),
      segments: [(start, start + mins(60))],
    );

    final EntityTotals before = await awaitTotals(
      container,
      (EntityTotals totals) => totals.allTimeMs == mins(60),
    );
    final StatsResult statsBefore = await awaitStats(
      container,
      test: (StatsResult result) => result.totalMs == mins(60),
    );
    expect(before, EntityTotals.fromStats(statsBefore));

    // The edit sheet extends the only segment by 30 minutes.
    final int newEnd = start + mins(90);
    await (db.update(
      db.sessionSegments,
    )..where((SessionSegments row) => row.id.equals('x-seg-0'))).write(
      SessionSegmentsCompanion(
        endAt: Value<int?>(newEnd),
        updatedAt: Value<int>(newEnd),
      ),
    );
    await (db.update(
      db.sessions,
    )..where((Sessions row) => row.id.equals('x'))).write(
      SessionsCompanion(
        endedAt: Value<int?>(newEnd),
        updatedAt: Value<int>(newEnd),
      ),
    );

    final EntityTotals edited = await awaitTotals(
      container,
      (EntityTotals totals) => totals.allTimeMs == mins(90),
    );
    final StatsResult statsEdited = await awaitStats(
      container,
      test: (StatsResult result) => result.totalMs == mins(90),
    );
    expect(edited, EntityTotals.fromStats(statsEdited));

    await (db.delete(
      db.sessionSegments,
    )..where((SessionSegments row) => row.sessionId.equals('x'))).go();
    await (db.delete(
      db.sessions,
    )..where((Sessions row) => row.id.equals('x'))).go();

    final EntityTotals afterDelete = await awaitTotals(
      container,
      (EntityTotals totals) => totals.allTimeMs == 0,
    );
    final StatsResult statsDeleted = await awaitStats(
      container,
      test: (StatsResult result) => result.totalMs == 0,
    );
    expect(afterDelete, EntityTotals.fromStats(statsDeleted));
    expect(afterDelete.allTimeMs, 0);
    expect(statsDeleted.plans, isEmpty);
  });
}
