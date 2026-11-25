import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/features/dashboard/data/drift_stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';

import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';

const int sessionCount = 2500;
const int days = 365;

final class BenchRun {
  const BenchRun({
    required this.queryMs,
    required this.calculatorMs,
    required this.result,
    required this.segmentCount,
  });

  final int queryMs;
  final int calculatorMs;
  final StatsResult result;
  final int segmentCount;

  int get totalMs => queryMs + calculatorMs;
}

int median(List<int> values) {
  final List<int> sorted = List<int>.of(values)..sort();
  return sorted[sorted.length ~/ 2];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('month stats over 2500 sessions and 5000 segments stay fast', () async {
    tzdata.initializeTimeZones();
    final TzZoneRules dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.doWhenOpened((_) async {});

    const DateOnly anchor = DateOnly(2026, 11, 30);
    final DateOnly firstDay = anchor.addDays(-(days - 1));

    final List<(String, int)> plans = <(String, int)>[
      ('BCS', 0xFF5B5BD6),
      ('IELTS', 0xFF2E9E6B),
      ('HSC', 0xFFE0703C),
      ('Admission', 0xFF3C7DE0),
      ('Job prep', 0xFFB04BD6),
      ('Reading', 0xFFD6A24B),
    ];
    for (int p = 0; p < plans.length; p++) {
      await seedPlan(db, id: 'plan-$p', name: plans[p].$1, color: plans[p].$2);
      for (int s = 0; s < 3; s++) {
        await seedSubject(
          db,
          id: 'sub-$p-$s',
          planId: 'plan-$p',
          name: 'Subject $s',
          color: s == 0 ? 0xFF123456 : null,
        );
      }
    }

    final math.Random random = math.Random(27);
    final Stopwatch seedWatch = Stopwatch()..start();
    await db.transaction(() async {
      await db.batch((Batch batch) {
        for (int i = 0; i < sessionCount; i++) {
          final DateOnly sessionDay = firstDay.addDays(i % days);
          final int dayStartMs = dhaka.fromWallClock(sessionDay, 0);
          final int startMs =
              dayStartMs + (6 * 60 + random.nextInt(15 * 60)) * 60000;
          final int durationMs = (10 + random.nextInt(80)) * 60000;
          final int splitMs =
              (1 + random.nextInt(durationMs ~/ 60000 - 1)) * 60000;
          final int planIndex = i % plans.length;
          final String? subjectId = i % 5 == 0
              ? null
              : 'sub-$planIndex-${i % 3}';
          final String id = 's-$i';

          batch.insert(
            db.sessions,
            SessionsCompanion.insert(
              id: id,
              planId: 'plan-$planIndex',
              subjectId: Value<String?>(subjectId),
              startedAt: startMs,
              endedAt: Value<int?>(startMs + durationMs),
              status: dbconv.SessionStatus.completed,
              source: dbconv.SessionSource.timer,
              createdAt: startMs,
              updatedAt: startMs,
            ),
          );
          batch.insert(
            db.sessionSegments,
            SessionSegmentsCompanion.insert(
              id: '$id-a',
              sessionId: id,
              startAt: startMs,
              endAt: Value<int?>(startMs + splitMs),
              createdAt: startMs,
              updatedAt: startMs,
            ),
          );
          batch.insert(
            db.sessionSegments,
            SessionSegmentsCompanion.insert(
              id: '$id-b',
              sessionId: id,
              startAt: startMs + splitMs,
              endAt: Value<int?>(startMs + durationMs),
              createdAt: startMs,
              updatedAt: startMs,
            ),
          );
        }
      });
    });
    seedWatch.stop();

    final StatsRangeWindow month = StatsRangeResolver.resolve(
      kind: StatsRangeKind.month,
      selectedDate: anchor,
      dayStartMinutes: 0,
      zone: dhaka,
    );
    final List<DateOnly> yearDays = <DateOnly>[
      for (int i = 0; i < days; i++) firstDay.addDays(i),
    ];
    final StatsRangeWindow year = StatsRangeWindow(
      kind: StatsRangeKind.month,
      selectedDate: anchor,
      firstDay: firstDay,
      lastDay: anchor,
      startMs: StudyDay.studyDayRange(firstDay, 0, dhaka).start,
      endMs: StudyDay.studyDayRange(anchor, 0, dhaka).end,
      days: yearDays,
    );

    final DriftStatsRepository repository = DriftStatsRepository(db);
    Future<BenchRun> runOnce(StatsRangeWindow window) async {
      final Stopwatch watch = Stopwatch()..start();
      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(window)
          .first;
      watch.stop();
      final int queryMs = watch.elapsedMilliseconds;

      final Stopwatch calculatorWatch = Stopwatch()..start();
      final StatsResult result = StatsCalculator.calculate(
        window: window,
        sessions: sessions,
        dayStartMinutes: 0,
        zone: dhaka,
      );
      calculatorWatch.stop();

      return BenchRun(
        queryMs: queryMs,
        calculatorMs: calculatorWatch.elapsedMilliseconds,
        result: result,
        segmentCount: sessions.fold<int>(
          0,
          (int sum, StatsSession session) => sum + session.segments.length,
        ),
      );
    }

    await runOnce(month);
    await runOnce(year);

    final List<BenchRun> monthRuns = <BenchRun>[
      await runOnce(month),
      await runOnce(month),
      await runOnce(month),
    ];
    final List<BenchRun> yearRuns = <BenchRun>[
      await runOnce(year),
      await runOnce(year),
      await runOnce(year),
    ];

    final BenchRun monthResult = monthRuns[1];
    final BenchRun yearResult = yearRuns[1];

    final int monthQueryMs = median(
      monthRuns.map((BenchRun r) => r.queryMs).toList(),
    );
    final int monthCalculatorMs = median(
      monthRuns.map((BenchRun r) => r.calculatorMs).toList(),
    );
    final int yearQueryMs = median(
      yearRuns.map((BenchRun r) => r.queryMs).toList(),
    );
    final int yearCalculatorMs = median(
      yearRuns.map((BenchRun r) => r.calculatorMs).toList(),
    );

    stdout.writeln(
      '[benchmark] seeded $sessionCount sessions / ${sessionCount * 2} '
      'segments over $days days in ${seedWatch.elapsedMilliseconds} ms',
    );
    stdout.writeln(
      '[benchmark] month (${month.dayCount} days, '
      '${monthResult.result.sessionCount} sessions / '
      '${monthResult.segmentCount} segments): '
      'query $monthQueryMs ms, calculator $monthCalculatorMs ms (median of 3)',
    );
    stdout.writeln(
      '[benchmark] year stress ($days days, '
      '${yearResult.result.sessionCount} sessions / '
      '${yearResult.segmentCount} segments): '
      'query $yearQueryMs ms, calculator $yearCalculatorMs ms (median of 3)',
    );

    expect(yearResult.result.sessionCount, sessionCount);
    expect(yearResult.segmentCount, sessionCount * 2);
    expect(yearResult.result.totalMs, greaterThan(0));
    expect(monthResult.result.sessionCount, greaterThan(0));
    expect(
      monthResult.result.sessionCount,
      lessThan(yearResult.result.sessionCount),
    );
    expect(
      monthResult.result.days.fold<int>(
        0,
        (int sum, DayStats day) => sum + day.totalMs,
      ),
      greaterThan(0),
    );

    for (final BenchRun run in monthRuns) {
      expect(run.totalMs, lessThan(1000));
    }
    for (final BenchRun run in yearRuns) {
      expect(run.totalMs, lessThan(1000));
    }
  }, timeout: const Timeout(Duration(seconds: 60)));
}

// END

// END

// END
