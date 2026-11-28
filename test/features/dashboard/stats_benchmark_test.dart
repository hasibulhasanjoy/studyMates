import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/features/dashboard/data/drift_stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';

import '../../support/year_seed.dart';
import '../../support/tz_zone_rules.dart';

const int sessionCount = kYearSessionCount;
const int days = kYearDays;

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
    final Stopwatch seedWatch = Stopwatch()..start();
    final DateOnly firstDay = await seedYearOfSessions(
      db,
      zone: dhaka,
      anchor: anchor,
    );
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
