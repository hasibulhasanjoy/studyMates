import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';

int at(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

Session makeSession({
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  required List<Segment> segments,
  SessionStatus status = SessionStatus.completed,
}) {
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: startedAt,
    endedAt: endedAt,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: segments,
  );
}

Plan plan(
  String id,
  String name,
  int color, {
  bool archived = false,
  bool defaultPlan = false,
}) => Plan(
  id: id,
  name: name,
  color: color,
  icon: 'book',
  isArchived: archived,
  isDefault: defaultPlan,
  createdAt: 0,
  updatedAt: 0,
);

Subject subject(
  String id,
  String planId,
  String name, {
  int? color,
  bool archived = false,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: color,
  isArchived: archived,
  createdAt: 0,
  updatedAt: 0,
);

void main() {
  group('buildTodaySummary', () {
    late Map<String, Plan> plans;
    late Map<String, Subject> subjects;

    setUp(() {
      plans = <String, Plan>{
        'p-bcs': plan('p-bcs', 'BCS', 0xFF5B5BD6),
        'p-ielts': plan('p-ielts', 'IELTS', 0xFF2BB5A0),
      };
      subjects = <String, Subject>{
        's-english': subject('s-english', 'p-bcs', 'English'),
        's-reading': subject('s-reading', 'p-ielts', 'Reading'),
      };
    });

    test('dry run: total 240 min, rows B A C, stack 0.5/0.375/0.125', () {
      final bcsEnglish = subjectDisplayColor(0xFF5B5BD6, null);
      final ieltsReading = subjectDisplayColor(0xFF2BB5A0, null);

      final sessions = <Session>[
        makeSession(
          id: 'a',
          planId: 'p-bcs',
          subjectId: 's-english',
          startedAt: at(2026, 11, 11, 23, 0),
          endedAt: at(2026, 11, 12, 1, 0),
          segments: [
            seg('a1', at(2026, 11, 11, 23, 0), at(2026, 11, 12, 1, 0)),
          ],
        ), // 120 min, crosses the study-day boundary, counts whole
        makeSession(
          id: 'b',
          planId: 'p-ielts',
          subjectId: 's-reading',
          startedAt: at(2026, 11, 11, 8, 0),
          endedAt: at(2026, 11, 11, 10, 0),
          segments: [
            seg('b1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 8, 40)),
            seg('b2', at(2026, 11, 11, 9, 10), at(2026, 11, 11, 10, 0)),
          ],
        ), // 90 min
        makeSession(
          id: 'c',
          planId: 'p-bcs',
          startedAt: at(2026, 11, 12, 3, 0),
          endedAt: at(2026, 11, 12, 3, 30),
          segments: [
            seg('c1', at(2026, 11, 12, 3, 0), at(2026, 11, 12, 3, 30)),
          ],
        ), // 30 min
        makeSession(
          id: 'x',
          planId: 'p-bcs',
          startedAt: at(2026, 11, 11, 9, 0),
          segments: [seg('x1', at(2026, 11, 11, 9, 0), null)],
          status: SessionStatus.running,
        ), // must be ignored
      ];

      final summary = buildTodaySummary(
        sessions: sessions,
        plans: plans,
        subjects: subjects,
        nowMs: at(2026, 11, 12, 3, 40),
      );

      expect(summary.totalMs, const Duration(minutes: 240).inMilliseconds);

      final rows = summary.rows;
      expect(rows, hasLength(3));
      expect(rows[0].sessionId, 'b');
      expect(rows[0].title, 'Reading');
      expect(rows[0].colorArgb, ieltsReading);
      expect(rows[0].durationMs, const Duration(minutes: 90).inMilliseconds);
      expect(rows[1].sessionId, 'a');
      expect(rows[1].title, 'English');
      expect(rows[1].colorArgb, bcsEnglish);
      expect(rows[1].durationMs, const Duration(minutes: 120).inMilliseconds);
      expect(rows[2].sessionId, 'c');
      expect(rows[2].title, 'BCS');
      expect(rows[2].colorArgb, bcsEnglish);
      expect(rows[2].durationMs, const Duration(minutes: 30).inMilliseconds);

      final stack = summary.stack;
      expect(stack, hasLength(3));
      expect(stack[0].durationMs, const Duration(minutes: 120).inMilliseconds);
      expect(stack[0].fraction, 0.5);
      expect(stack[1].durationMs, const Duration(minutes: 90).inMilliseconds);
      expect(stack[1].fraction, 0.375);
      expect(stack[2].durationMs, const Duration(minutes: 30).inMilliseconds);
      expect(stack[2].fraction, 0.125);
      expect(
        stack.fold<double>(0, (s, e) => s + e.fraction),
        closeTo(1.0, 0.0001),
      );
    });

    test('empty input -> total 0, no rows, empty stack', () {
      final summary = buildTodaySummary(
        sessions: const [],
        plans: plans,
        subjects: subjects,
        nowMs: at(2026, 11, 11, 8, 0),
      );
      expect(summary.totalMs, 0);
      expect(summary.rows, isEmpty);
      expect(summary.stack, isEmpty);
    });

    test('subject colour override wins over plan colour', () {
      final sessions = <Session>[
        makeSession(
          id: 's1',
          planId: 'p-bcs',
          subjectId: 's-english',
          startedAt: at(2026, 11, 11, 8, 0),
          endedAt: at(2026, 11, 11, 9, 0),
          segments: [seg('g1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 9, 0))],
        ),
      ];
      final override = subject(
        's-english',
        'p-bcs',
        'English',
        color: 0xFFFF0000,
      );
      final subjects2 = <String, Subject>{...subjects, 's-english': override};

      final summary = buildTodaySummary(
        sessions: sessions,
        plans: plans,
        subjects: subjects2,
        nowMs: at(2026, 11, 11, 9, 0),
      );
      expect(summary.rows.single.colorArgb, 0xFFFF0000);
    });

    test('archived plan and subject still resolve (D7)', () {
      final sessions = <Session>[
        makeSession(
          id: 's1',
          planId: 'p-bcs',
          subjectId: 's-english',
          startedAt: at(2026, 11, 11, 8, 0),
          endedAt: at(2026, 11, 11, 9, 0),
          segments: [seg('g1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 9, 0))],
        ),
      ];
      final plans2 = <String, Plan>{
        ...plans,
        'p-bcs': plan('p-bcs', 'BCS', 0xFF5B5BD6, archived: true),
      };
      final subjects2 = <String, Subject>{
        ...subjects,
        's-english': subject('s-english', 'p-bcs', 'English', archived: true),
      };

      final summary = buildTodaySummary(
        sessions: sessions,
        plans: plans2,
        subjects: subjects2,
        nowMs: at(2026, 11, 11, 9, 0),
      );
      expect(summary.totalMs, const Duration(hours: 1).inMilliseconds);
      expect(summary.rows.single.title, 'English');
    });

    test(
      'missing lookup falls back to Study session and default colour (D9)',
      () {
        final sessions = <Session>[
          makeSession(
            id: 's1',
            planId: 'no-such-plan',
            startedAt: at(2026, 11, 11, 8, 0),
            endedAt: at(2026, 11, 11, 9, 0),
            segments: [
              seg('g1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 9, 0)),
            ],
          ),
        ];

        final summary = buildTodaySummary(
          sessions: sessions,
          plans: plans,
          subjects: subjects,
          nowMs: at(2026, 11, 11, 9, 0),
        );
        expect(summary.rows.single.title, 'Study session');
        expect(summary.rows.single.colorArgb, subjectDisplayColor(null, null));
      },
    );

    test('equal durations tie-break deterministically by key', () {
      final sessions = <Session>[
        makeSession(
          id: 's2',
          planId: 'p-ielts',
          subjectId: 's-reading',
          startedAt: at(2026, 11, 11, 8, 0),
          endedAt: at(2026, 11, 11, 9, 0),
          segments: [seg('g1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 9, 0))],
        ),
        makeSession(
          id: 's1',
          planId: 'p-bcs',
          subjectId: 's-english',
          startedAt: at(2026, 11, 11, 8, 0),
          endedAt: at(2026, 11, 11, 9, 0),
          segments: [seg('g1', at(2026, 11, 11, 8, 0), at(2026, 11, 11, 9, 0))],
        ),
      ];

      final summary = buildTodaySummary(
        sessions: sessions,
        plans: plans,
        subjects: subjects,
        nowMs: at(2026, 11, 11, 9, 0),
      );
      expect(summary.totalMs, const Duration(hours: 2).inMilliseconds);
      // Both rows started at the same time; tie-break by id -> s1 (BCS) first.
      expect(summary.rows.map((r) => r.sessionId), <String>['s1', 's2']);
      // Stack tie-break by key -> p-bcs...s-english before p-ielts...s-reading.
      expect(summary.stack.map((s) => s.durationMs), <int>[
        const Duration(hours: 1).inMilliseconds,
        const Duration(hours: 1).inMilliseconds,
      ]);
    });
  });
}
