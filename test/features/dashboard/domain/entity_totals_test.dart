@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/dashboard/domain/entity_totals.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/tz_zone_rules.dart';

const int minute = 60000;
const int hour = 3600000;

/// 2026-11-09 00:00 UTC.
final int day0 = DateTime.utc(2026, 11, 9).millisecondsSinceEpoch;

int at(int dayOffset, int hourOfDay, [int minuteOfHour = 0]) {
  return day0 +
      dayOffset * 24 * hour +
      hourOfDay * hour +
      minuteOfHour * minute;
}

/// Builds a COMPLETED read-model session from closed segment lengths.
StatsSession session({
  required String id,
  required String planId,
  String? subjectId,
  String? subjectName,
  required int startMs,
  required List<int> segmentMinutes,
  List<int> pauseMinutes = const <int>[],
}) {
  final List<Segment> segments = <Segment>[];
  int cursor = startMs;
  for (int i = 0; i < segmentMinutes.length; i++) {
    final int end = cursor + segmentMinutes[i] * minute;
    segments.add(Segment(id: '$id-s$i', startAt: cursor, endAt: end));
    cursor = end;
    if (i < pauseMinutes.length) cursor += pauseMinutes[i] * minute;
  }
  return StatsSession(
    id: id,
    planId: planId,
    planName: planId,
    planColor: 0xFF5B5BD6,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: null,
    startedAtMs: startMs,
    endedAtMs: cursor,
    note: null,
    source: SessionSource.timer,
    needsReview: false,
    segments: segments,
  );
}

void main() {
  late ZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  EntityTotals totals(List<StatsSession> sessions, {int dayStart = 0}) {
    return EntityTotals.fromSessions(
      sessions: sessions,
      dayStartMinutes: dayStart,
      zone: utc,
    );
  }

  group('EntityTotals [plan totals]', () {
    test('two plans, one studied and one empty, with 0 for unknown ids', () {
      final EntityTotals result = totals(<StatsSession>[
        session(
          id: 'a',
          planId: 'plan-a',
          startMs: at(0, 8),
          segmentMinutes: <int>[60, 30],
          pauseMinutes: <int>[10],
        ),
      ]);

      expect(result.planTotal('plan-a'), const Duration(minutes: 90).inMilliseconds);
      expect(result.planTotal('plan-b'), 0);
      expect(result.planTotal('does-not-exist'), 0);
      expect(result.allTimeMs, const Duration(minutes: 90).inMilliseconds);
    });
  });

  group('EntityTotals [subjects]', () {
    test('subject totals plus the No subject bucket add up to the plan', () {
      final EntityTotals result = totals(<StatsSession>[
        session(
          id: 's1',
          planId: 'plan-a',
          subjectId: 'sub-1',
          startMs: at(0, 8),
          segmentMinutes: <int>[60],
        ),
        session(
          id: 's2',
          planId: 'plan-a',
          subjectId: 'sub-2',
          startMs: at(0, 10),
          segmentMinutes: <int>[30],
        ),
        session(
          id: 's3',
          planId: 'plan-a',
          startMs: at(0, 12),
          segmentMinutes: <int>[20],
        ),
      ]);

      expect(result.subjectTotal('sub-1'), const Duration(minutes: 60).inMilliseconds);
      expect(result.subjectTotal('sub-2'), const Duration(minutes: 30).inMilliseconds);
      expect(
        result.noSubjectTotal('plan-a'),
        const Duration(minutes: 20).inMilliseconds,
      );
      final int subjectsPlusBucket = result.subjectTotal('sub-1') +
          result.subjectTotal('sub-2') +
          result.noSubjectTotal('plan-a');
      expect(subjectsPlusBucket, result.planTotal('plan-a'));
    });
  });

  group('EntityTotals [same name, different plans]', () {
    test('BCS>English and IELTS>English are tracked separately', () {
      final EntityTotals result = totals(<StatsSession>[
        session(
          id: 'bcs',
          planId: 'plan-bcs',
          subjectId: 'sub-bcs-english',
          subjectName: 'English',
          startMs: at(0, 8),
          segmentMinutes: <int>[60],
        ),
        session(
          id: 'ielts',
          planId: 'plan-ielts',
          subjectId: 'sub-ielts-english',
          subjectName: 'English',
          startMs: at(0, 10),
          segmentMinutes: <int>[30],
        ),
      ]);

      expect(
        result.subjectTotal('sub-bcs-english'),
        const Duration(minutes: 60).inMilliseconds,
      );
      expect(
        result.subjectTotal('sub-ielts-english'),
        const Duration(minutes: 30).inMilliseconds,
      );
      expect(result.planTotal('plan-bcs'), const Duration(minutes: 60).inMilliseconds);
      expect(
        result.planTotal('plan-ielts'),
        const Duration(minutes: 30).inMilliseconds,
      );
    });
  });

  group('EntityTotals [exclusions]', () {
    test('a session with only an open segment contributes 0', () {
      final StatsSession open = StatsSession(
        id: 'open',
        planId: 'plan-a',
        planName: 'Plan A',
        planColor: 0xFF5B5BD6,
        subjectId: null,
        subjectName: null,
        subjectColor: null,
        startedAtMs: at(0, 8),
        endedAtMs: at(0, 8),
        note: null,
        source: SessionSource.timer,
        needsReview: false,
        segments: <Segment>[
          Segment(id: 'open-s0', startAt: at(0, 8), endAt: null),
        ],
      );

      final EntityTotals result = totals(<StatsSession>[open]);

      expect(result.planTotal('plan-a'), 0);
      expect(result.allTimeMs, 0);
      expect(result.planTotalMs, isEmpty);
    });
  });

  group('EntityTotals [empty]', () {
    test('no sessions gives zero everywhere', () {
      final EntityTotals result = totals(const <StatsSession>[]);

      expect(result.allTimeMs, 0);
      expect(result.planTotalMs, isEmpty);
      expect(result.subjectTotalMs, isEmpty);
      expect(result.planNoSubjectMs, isEmpty);
      expect(result.planTotal('anything'), 0);
      expect(result, EntityTotals.empty());
    });
  });

  group('EntityTotals [multi-segment]', () {
    test('three segments with pauses sum to the active 100 minutes', () {
      final EntityTotals result = totals(<StatsSession>[
        session(
          id: 'long',
          planId: 'plan-a',
          subjectId: 'sub-1',
          startMs: at(0, 8),
          segmentMinutes: <int>[30, 30, 40],
          pauseMinutes: <int>[15, 15],
        ),
      ]);

      expect(
        result.planTotal('plan-a'),
        const Duration(minutes: 100).inMilliseconds,
      );
      expect(
        result.subjectTotal('sub-1'),
        const Duration(minutes: 100).inMilliseconds,
      );
      expect(result.allTimeMs, const Duration(minutes: 100).inMilliseconds);
    });
  });

  group('EntityTotals [equality]', () {
    test('two totals built from the same input are equal', () {
      final List<StatsSession> sessions = <StatsSession>[
        session(
          id: 'a',
          planId: 'plan-a',
          subjectId: 'sub-1',
          startMs: at(0, 8),
          segmentMinutes: <int>[60],
        ),
        session(
          id: 'b',
          planId: 'plan-b',
          startMs: at(0, 10),
          segmentMinutes: <int>[30],
        ),
      ];

      final EntityTotals first = totals(sessions);
      final EntityTotals second = totals(sessions);

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(first, isNot(EntityTotals.empty()));
    });
  });
}