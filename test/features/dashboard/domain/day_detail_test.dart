@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/features/dashboard/domain/day_detail.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

int at(int year, int month, int day, int hour, int minute) {
  return utc.fromWallClock(DateOnly(year, month, day), hour * 60 + minute);
}

int minutes(int value) => Duration(minutes: value).inMilliseconds;

StatsSession statsSession({
  required String id,
  String planId = 'p1',
  String planName = 'Plan Alpha',
  int planColor = 0xFF5B5BD6,
  String? subjectId,
  String? subjectName,
  int? subjectColor,
  required int start,
  required int end,
  List<(int, int?)>? segments,
  String? note,
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
}) {
  final List<(int, int?)> spans = segments ?? <(int, int?)>[(start, end)];
  return StatsSession(
    id: id,
    planId: planId,
    planName: planName,
    planColor: planColor,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: start,
    endedAtMs: end,
    note: note,
    source: source,
    needsReview: needsReview,
    segments: <Segment>[
      for (int i = 0; i < spans.length; i++)
        Segment(id: '$id-s$i', startAt: spans[i].$1, endAt: spans[i].$2),
    ],
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  group('date keys and header', () {
    test('round-trips the ISO study date', () {
      const DateOnly date = DateOnly(2026, 11, 10);
      expect(dayDetailDateKey(DateTime(2026, 11, 10)), '2026-11-10');
      expect(tryParseStudyDateKey(dayDetailDateKey(DateTime(2026, 11, 10))), date);
      expect(tryParseStudyDateKey('2026-11-10'), date);
    });

    test('strips the time part of a DateTime', () {
      expect(
        dayDetailDateKey(DateTime(2026, 11, 10, 23, 59, 59)),
        '2026-11-10',
      );
    });

    test('rejects malformed and impossible dates', () {
      expect(tryParseStudyDateKey('2026-02-30'), isNull);
      expect(tryParseStudyDateKey('2026-13-01'), isNull);
      expect(tryParseStudyDateKey('2026-00-10'), isNull);
      expect(tryParseStudyDateKey('2026-11-00'), isNull);
      expect(tryParseStudyDateKey('2026-1-1'), isNull);
      expect(tryParseStudyDateKey('10 Nov 2026'), isNull);
      expect(tryParseStudyDateKey(''), isNull);
      expect(tryParseStudyDateKey('2026-11-10T00:00'), isNull);
      expect(tryParseStudyDateKey('0000-01-01'), isNull);
      expect(tryParseStudyDateKey('2026-02-29'), isNull); // not a leap year
      expect(tryParseStudyDateKey('2028-02-29'), const DateOnly(2028, 2, 29));
    });

    test('falls back instead of throwing for an invalid route key', () {
      const DateOnly fallback = DateOnly(2026, 1, 2);
      expect(parseStudyDateKey('not-a-date', fallback: fallback), fallback);
      expect(parseStudyDateKey('2026-11-10', fallback: fallback),
          const DateOnly(2026, 11, 10));
    });

    test('formats the date header', () {
      expect(
        formatDayDetailDate(const DateOnly(2026, 11, 11)),
        'Wed, 11 Nov 2026',
      );
      expect(
        formatDayDetailDate(const DateOnly(2026, 1, 1)),
        'Thu, 1 Jan 2026',
      );
    });
  });

  group('DayDetailBuilder', () {
    test('an empty day has zero total, no sessions and no segments', () {
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: const <StatsSession>[],
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.isEmpty, isTrue);
      expect(detail.sessionCount, 0);
      expect(detail.total, Duration.zero);
      expect(detail.sessions, isEmpty);
      expect(detail.barSegments, isEmpty);
      expect(detail.studyDate, const DateOnly(2026, 11, 10));
    });

    test('totals, chronological order and subject segments', () {
      final List<StatsSession> sessions = <StatsSession>[
        statsSession(
          id: 's1',
          subjectId: 'math',
          subjectName: 'Math',
          subjectColor: 0xFF00AA00,
          start: at(2026, 11, 10, 9, 0),
          end: at(2026, 11, 10, 10, 0),
        ),
        statsSession(
          id: 's2',
          start: at(2026, 11, 10, 8, 0),
          end: at(2026, 11, 10, 8, 30),
        ),
        statsSession(
          id: 's3',
          planId: 'p2',
          planName: 'Plan Beta',
          planColor: 0xFFF2705E,
          subjectId: 'english',
          subjectName: 'English',
          start: at(2026, 11, 10, 10, 0),
          end: at(2026, 11, 10, 10, 20),
        ),
        statsSession(
          id: 's4',
          subjectId: 'math',
          subjectName: 'Math',
          subjectColor: 0xFF00AA00,
          start: at(2026, 11, 10, 7, 0),
          end: at(2026, 11, 10, 7, 5),
          note: 'Warm-up',
          source: SessionSource.manual,
          needsReview: true,
        ),
      ];

      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: sessions,
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.sessionCount, 4);
      expect(detail.total, Duration(minutes: 115));
      expect(
        detail.sessions.map((DaySessionEntry s) => s.id).toList(),
        <String>['s4', 's2', 's1', 's3'],
      );
      expect(detail.sessions.first.note, 'Warm-up');
      expect(detail.sessions.first.needsReview, isTrue);
      expect(detail.sessions.first.source, SessionSource.manual);

      expect(
        detail.barSegments.map((DayBarSegment s) => s.label).toList(),
        <String>['Math', 'No subject', 'English'],
      );
      expect(
        detail.barSegments.map((DayBarSegment s) => s.total.inMinutes).toList(),
        <int>[65, 30, 20],
      );
      expect(detail.barSegments.first.planId, 'p1');
      expect(detail.barSegments.first.subjectId, 'math');
      expect(detail.barSegments.first.colorArgb, 0xFF00AA00);
      expect(detail.barSegments[1].subjectId, isNull);
      expect(detail.barSegments[1].colorArgb, 0xFF5B5BD6);
      expect(
        detail.barSegments[2].colorArgb,
        subjectDisplayColor(0xFFF2705E, null),
      );
      expect(
        detail.barSegments.fold<int>(
          0,
          (int sum, DayBarSegment segment) => sum + segment.total.inMilliseconds,
        ),
        detail.total.inMilliseconds,
      );
    });

    test('a three-segment session keeps 100 active minutes', () {
      final int start = at(2026, 11, 10, 8, 0);
      final int end = at(2026, 11, 10, 10, 15);
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[
          statsSession(
            id: 'multi',
            subjectId: 'math',
            subjectName: 'Math',
            start: start,
            end: end,
            segments: <(int, int?)>[
              (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 40)),
              (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 9, 30)),
              (at(2026, 11, 10, 9, 45), at(2026, 11, 10, 10, 15)),
            ],
          ),
        ],
        dayStartMinutes: 0,
        zone: utc,
      );

      final sessions = detail.sessions;
      expect(sessions, hasLength(1));
      expect(sessions.single.startedAtMs, start);
      expect(sessions.single.endedAtMs, end);
      expect(
        Duration(milliseconds: sessions.single.durationMs),
        const Duration(minutes: 100),
      );
      expect(sessions.single.continuesPastDayEnd, isFalse);
      expect(detail.total, const Duration(minutes: 100));
    });

    test('a session past the study-day end is flagged', () {
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[
          statsSession(
            id: 'late',
            start: at(2026, 11, 10, 22, 0),
            end: at(2026, 11, 11, 1, 0),
          ),
        ],
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.sessions, hasLength(1));
      expect(detail.sessions.single.continuesPastDayEnd, isTrue);
      expect(detail.total, const Duration(hours: 3));
    });

    test('exactly at the day end is not flagged', () {
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[
          statsSession(
            id: 'edge',
            start: at(2026, 11, 10, 23, 0),
            end: at(2026, 11, 11, 0, 0),
          ),
        ],
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.sessions.single.continuesPastDayEnd, isFalse);
    });

    test('day-start keeps a 01:30 session on the previous study day', () {
      final StatsSession early = statsSession(
        id: 'early',
        start: at(2026, 11, 10, 1, 30),
        end: at(2026, 11, 10, 2, 0),
      );

      final DayDetail monday = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 9),
        sessions: <StatsSession>[early],
        dayStartMinutes: 4 * 60,
        zone: utc,
      );
      final DayDetail tuesday = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[early],
        dayStartMinutes: 4 * 60,
        zone: utc,
      );

      expect(monday.sessions.single.id, 'early');
      expect(monday.total, const Duration(minutes: 30));
      expect(tuesday.isEmpty, isTrue);
      expect(tuesday.total, Duration.zero);
    });

    test('a 25-hour DST day and a session crossing its end', () {
      final TzZoneRules newYork = TzZoneRules(
        tz.getLocation('America/New_York'),
      );
      int nyAt(int month, int day, int hour, int minute) {
        return newYork.fromWallClock(
          DateOnly(2026, month, day),
          hour * 60 + minute,
        );
      }

      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 11, 1),
        0,
        newYork,
      );
      expect(range.end - range.start, const Duration(hours: 25).inMilliseconds);

      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 1),
        sessions: <StatsSession>[
          statsSession(
            id: 'cross',
            start: nyAt(11, 1, 23, 30),
            end: nyAt(11, 2, 0, 30),
          ),
          statsSession(
            id: 'next-day',
            start: nyAt(11, 2, 0, 30),
            end: nyAt(11, 2, 1, 0),
          ),
        ],
        dayStartMinutes: 0,
        zone: newYork,
      );

      expect(detail.sessions.map((DaySessionEntry s) => s.id).toList(), <String>['cross']);
      expect(detail.sessions.single.continuesPastDayEnd, isTrue);
      // 23:30 EDT -> 00:30 EST is one real hour; the wall clock gained one.
      expect(detail.total, const Duration(hours: 1));
    });

    test('a 23-hour spring-forward day still buckets by wall clock', () {
      final TzZoneRules newYork = TzZoneRules(
        tz.getLocation('America/New_York'),
      );
      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 3, 8),
        0,
        newYork,
      );
      expect(range.end - range.start, const Duration(hours: 23).inMilliseconds);

      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 3, 8),
        sessions: <StatsSession>[
          statsSession(
            id: 'morning',
            start: newYork.fromWallClock(const DateOnly(2026, 3, 8), 9 * 60),
            end: newYork.fromWallClock(const DateOnly(2026, 3, 8), 10 * 60),
          ),
        ],
        dayStartMinutes: 0,
        zone: newYork,
      );

      expect(detail.sessions.single.id, 'morning');
      expect(detail.total, const Duration(hours: 1));
      expect(detail.sessions.single.continuesPastDayEnd, isFalse);
    });

    test('no-subject and duplicate labels stay separate segments', () {
      final List<StatsSession> sessions = <StatsSession>[
        statsSession(
          id: 'a-math',
          subjectId: 'math',
          subjectName: 'Math',
          subjectColor: 0xFF00AA00,
          start: at(2026, 11, 10, 8, 0),
          end: at(2026, 11, 10, 8, 30),
        ),
        statsSession(
          id: 'b-math',
          planId: 'p2',
          planName: 'Plan Beta',
          planColor: 0xFFF2705E,
          subjectId: 'math',
          subjectName: 'Math',
          subjectColor: 0xFF0000AA,
          start: at(2026, 11, 10, 10, 0),
          end: at(2026, 11, 10, 10, 30),
        ),
        statsSession(
          id: 'a-none',
          start: at(2026, 11, 10, 7, 0),
          end: at(2026, 11, 10, 7, 30),
        ),
        statsSession(
          id: 'b-none',
          planId: 'p2',
          planName: 'Plan Beta',
          planColor: 0xFFF2705E,
          start: at(2026, 11, 10, 11, 0),
          end: at(2026, 11, 10, 11, 30),
        ),
      ];

      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: sessions,
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.barSegments, hasLength(4));
      expect(
        detail.barSegments.map((DayBarSegment s) => '${s.planId}/${s.label}').toList(),
        <String>[
          'p1/Math',
          'p2/Math',
          'p1/No subject',
          'p2/No subject',
        ],
      );
      expect(detail.barSegments[0].total, detail.barSegments[1].total);
      expect(detail.barSegments[2].total, detail.barSegments[3].total);
      expect(detail.total, const Duration(hours: 2));
    });

    test('a zero-duration completed session is listed but adds no bar', () {
      final int instant = at(2026, 11, 10, 8, 0);
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[
          statsSession(id: 'zero', start: instant, end: instant),
        ],
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.isEmpty, isFalse);
      expect(detail.sessionCount, 1);
      expect(detail.sessions.single.id, 'zero');
      expect(detail.total, Duration.zero);
      expect(detail.barSegments, isEmpty);
    });

    test('matches the T-27 calculator for the same single-day window', () {
      final List<StatsSession> sessions = <StatsSession>[
        statsSession(
          id: 's1',
          subjectId: 'math',
          subjectName: 'Math',
          start: at(2026, 11, 10, 9, 0),
          end: at(2026, 11, 10, 9, 45),
        ),
        statsSession(
          id: 's2',
          planId: 'p2',
          planName: 'Plan Beta',
          planColor: 0xFFF2705E,
          start: at(2026, 11, 10, 11, 0),
          end: at(2026, 11, 10, 11, 15),
        ),
      ];
      final StatsRangeWindow window = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 0,
        zone: utc,
      );
      final StatsResult result = StatsCalculator.calculate(
        window: window,
        sessions: sessions,
        dayStartMinutes: 0,
        zone: utc,
      );
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: sessions,
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(detail.total.inMilliseconds, result.totalMs);
      expect(detail.sessionCount, result.sessionCount);
      expect(
        detail.sessions.map((DaySessionEntry s) => s.id).toList(),
        result.days.single.sessions.map((DaySessionEntry s) => s.id).toList(),
      );
    });

    test('lists are unmodifiable', () {
      final DayDetail detail = DayDetailBuilder.build(
        studyDate: const DateOnly(2026, 11, 10),
        sessions: <StatsSession>[
          statsSession(
            id: 's1',
            start: at(2026, 11, 10, 9, 0),
            end: at(2026, 11, 10, 9, 30),
          ),
        ],
        dayStartMinutes: 0,
        zone: utc,
      );

      expect(
        () => detail.sessions.add(detail.sessions.single),
        throwsUnsupportedError,
      );
      expect(
        () => detail.barSegments.clear(),
        throwsUnsupportedError,
      );
    });
  });
}
