@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/dashboard/domain/plan_sparkline.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/tz_zone_rules.dart';

const int minute = 60000;
const int hour = 3600000;

int utcMs(int year, int month, int day, [int h = 0, int m = 0]) {
  return DateTime.utc(year, month, day, h, m).millisecondsSinceEpoch;
}

StatsSession session({
  required String id,
  String planId = 'plan-a',
  required int startMs,
  required int durationMinutes,
}) {
  final int endMs = startMs + durationMinutes * minute;
  return StatsSession(
    id: id,
    planId: planId,
    planName: planId,
    planColor: 0xFF5B5BD6,
    subjectId: null,
    subjectName: null,
    subjectColor: null,
    startedAtMs: startMs,
    endedAtMs: endMs,
    note: null,
    source: SessionSource.timer,
    needsReview: false,
    segments: <Segment>[
      Segment(id: '$id-s0', startAt: startMs, endAt: endMs),
    ],
  );
}

List<SparklinePoint> build(
  List<StatsSession> sessions, {
  required int nowMs,
  int dayStart = 0,
  ZoneRules? zone,
}) {
  return buildPlanSparkline(
    sessions: sessions,
    planId: 'plan-a',
    nowMs: nowMs,
    dayStartMinutes: dayStart,
    zone: zone ?? utc,
  );
}

late ZoneRules utc;
late ZoneRules newYork;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    newYork = TzZoneRules(tz.getLocation('America/New_York'));
  });

  group('plan sparkline [length/order]', () {
    test('always 7 ascending points, the last one is today', () {
      final int now = utcMs(2026, 11, 15, 12);
      final List<SparklinePoint> points = build(
        const <StatsSession>[],
        nowMs: now,
      );

      expect(points, hasLength(7));
      expect(points.last.studyDay, const DateOnly(2026, 11, 15));
      expect(points.first.studyDay, const DateOnly(2026, 11, 9));
      for (int i = 1; i < points.length; i++) {
        expect(points[i].studyDay > points[i - 1].studyDay, isTrue);
      }
    });
  });

  group('plan sparkline [day start 00:00]', () {
    test('a session at 23:00 on day D counts on D', () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'late',
            startMs: utcMs(2026, 11, 14, 23),
            durationMinutes: 35,
          ),
        ],
        nowMs: utcMs(2026, 11, 15, 12),
      );

      expect(points[5].studyDay, const DateOnly(2026, 11, 14));
      expect(points[5].durationMs, 35 * minute);
      expect(points[6].durationMs, 0);
    });
  });

  group('plan sparkline [day start 04:00]', () {
    test('01:30 belongs to the previous study day, 04:30 to the new one',
        () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'early',
            startMs: utcMs(2026, 11, 11, 1, 30),
            durationMinutes: 20,
          ),
          session(
            id: 'late',
            startMs: utcMs(2026, 11, 11, 4, 30),
            durationMinutes: 40,
          ),
        ],
        nowMs: utcMs(2026, 11, 11, 12),
        dayStart: 4 * 60,
      );

      expect(points[5].studyDay, const DateOnly(2026, 11, 10));
      expect(points[5].durationMs, 20 * minute);
      expect(points[6].studyDay, const DateOnly(2026, 11, 11));
      expect(points[6].durationMs, 40 * minute);
    });
  });

  group('plan sparkline [crossing boundary]', () {
    test('23:00 to 01:30 counts fully on its start day', () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'crossing',
            startMs: utcMs(2026, 11, 10, 23),
            durationMinutes: 150,
          ),
        ],
        nowMs: utcMs(2026, 11, 11, 12),
      );

      expect(points[5].studyDay, const DateOnly(2026, 11, 10));
      expect(points[5].durationMs, 150 * minute);
      expect(points[6].durationMs, 0);
    });
  });

  group('plan sparkline [other plan ignored]', () {
    test('a session of another plan is not bucketed', () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'other',
            planId: 'plan-b',
            startMs: utcMs(2026, 11, 15, 8),
            durationMinutes: 60,
          ),
        ],
        nowMs: utcMs(2026, 11, 15, 12),
      );

      expect(sparklineMax(points), 0);
    });
  });

  group('plan sparkline [outside window ignored]', () {
    test('8 days ago is ignored, 6 days ago is included', () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'old',
            startMs: utcMs(2026, 11, 7, 8),
            durationMinutes: 30,
          ),
          session(
            id: 'recent',
            startMs: utcMs(2026, 11, 9, 8),
            durationMinutes: 30,
          ),
        ],
        nowMs: utcMs(2026, 11, 15, 12),
      );

      expect(points.first.studyDay, const DateOnly(2026, 11, 9));
      expect(points.first.durationMs, 30 * minute);
      expect(sparklineTotalMs(points), 30 * minute);
    });
  });

  group('plan sparkline [empty]', () {
    test('no sessions gives seven zero points', () {
      final List<SparklinePoint> points = build(
        const <StatsSession>[],
        nowMs: utcMs(2026, 11, 15, 12),
      );

      expect(points, hasLength(7));
      expect(points.every((SparklinePoint p) => p.durationMs == 0), isTrue);
      expect(sparklineMax(points), 0);
      expect(sparklineTotalMs(points), 0);
    });
  });

  group('plan sparkline [now at 02:00 with day start 04:00]', () {
    test('today is still the previous calendar date', () {
      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'night',
            startMs: utcMs(2026, 11, 11, 1),
            durationMinutes: 45,
          ),
        ],
        nowMs: utcMs(2026, 11, 11, 2),
        dayStart: 4 * 60,
      );

      expect(points.last.studyDay, const DateOnly(2026, 11, 10));
      expect(points.last.durationMs, 45 * minute);
    });
  });

  group('plan sparkline [DST day]', () {
    test('a 25-hour fall-back day buckets both 01:30 and 23:30 on it', () {
      final int now = newYork.fromWallClock(const DateOnly(2026, 11, 1), 12 * 60);
      final int firstOccurrence = newYork.fromWallClock(
        const DateOnly(2026, 11, 1),
        1 * 60 + 30,
      );
      final int late = newYork.fromWallClock(
        const DateOnly(2026, 11, 1),
        23 * 60 + 30,
      );

      final List<SparklinePoint> points = build(
        <StatsSession>[
          session(
            id: 'dst-early',
            startMs: firstOccurrence,
            durationMinutes: 60,
          ),
          session(
            id: 'dst-late',
            startMs: late,
            durationMinutes: 30,
          ),
        ],
        nowMs: now,
        zone: newYork,
      );

      expect(points, hasLength(7));
      expect(points.last.studyDay, const DateOnly(2026, 11, 1));
      expect(points.last.durationMs, 90 * minute);
    });
  });
}

