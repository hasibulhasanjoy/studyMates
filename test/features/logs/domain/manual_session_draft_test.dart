import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';

Plan plan({
  String id = 'p1',
  String name = 'General',
  bool archived = false,
  bool isDefault = true,
}) => Plan(
  id: id,
  name: name,
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: archived,
  isDefault: isDefault,
  createdAt: 0,
  updatedAt: 0,
);

Subject subject({
  String id = 's1',
  String planId = 'p1',
  String name = 'English',
  bool archived = false,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: null,
  isArchived: archived,
  createdAt: 0,
  updatedAt: 0,
);

int localMs(int day, int hour, int minute, {int second = 0, int ms = 0}) =>
    DateTime(2026, 11, day, hour, minute, second, ms).millisecondsSinceEpoch;

void main() {
  group('normalized (A10, D12)', () {
    test('removes seconds and milliseconds from start and end', () {
      const ManualSessionDraft draft = ManualSessionDraft(
        planId: 'p1',
        startMs: 0,
        endMs: 0,
      );
      final ManualSessionDraft raw = draft.copyWith(
        startMs: localMs(10, 20, 15, second: 42, ms: 999),
        endMs: localMs(10, 21, 45, second: 9, ms: 321),
      );

      final ManualSessionDraft normalized = raw.normalized();

      expect(normalized.startMs, localMs(10, 20, 15));
      expect(normalized.endMs, localMs(10, 21, 45));
    });

    test('trims the note and turns whitespace-only into null', () {
      const ManualSessionDraft draft = ManualSessionDraft(
        planId: 'p1',
        startMs: 0,
        endMs: 1,
      );

      expect(draft.copyWith(note: '  read  ').normalized().note, 'read');
      expect(draft.copyWith(note: '   ').normalized().note, isNull);
      expect(draft.copyWith(note: '').normalized().note, isNull);
      expect(draft.copyWith(note: null).normalized().note, isNull);
    });

    test('keeps plan and optional subject', () {
      const ManualSessionDraft draft = ManualSessionDraft(
        planId: 'p1',
        subjectId: 's1',
        startMs: 0,
        endMs: 1,
      );
      expect(draft.normalized().planId, 'p1');
      expect(draft.normalized().subjectId, 's1');
    });
  });

  group('defaults (decision 6)', () {
    test('10:15:42 gives end 10:15 and start 9:45', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15, second: 42, ms: 7),
        defaultPlan: plan(),
      );

      expect(draft.startMs, localMs(10, 9, 45));
      expect(draft.endMs, localMs(10, 10, 15));
      expect(draft.planId, 'p1');
      expect(draft.subjectId, isNull);
      expect(draft.note, isNull);
      expect(draft.durationMs, const Duration(minutes: 30).inMilliseconds);
    });

    test('uses the last plan when it exists and is not archived', () {
      final Plan last = plan(id: 'p2', name: 'BCS', isDefault: false);
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
        lastPlan: last,
      );

      expect(draft.planId, 'p2');
    });

    test('an archived last plan falls back to the General plan', () {
      final Plan last = plan(id: 'p2', archived: true, isDefault: false);
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
        lastPlan: last,
      );

      expect(draft.planId, 'p1');
    });

    test('a missing last plan falls back to the General plan', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
      );

      expect(draft.planId, 'p1');
    });

    test('keeps a last subject that belongs to the chosen plan', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
        lastSubject: subject(),
      );

      expect(draft.subjectId, 's1');
    });

    test('drops a last subject that belongs to another plan', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
        lastSubject: subject(planId: 'p2'),
      );

      expect(draft.subjectId, isNull);
    });

    test('drops an archived last subject', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(10, 10, 15),
        defaultPlan: plan(),
        lastSubject: subject(archived: true),
      );

      expect(draft.subjectId, isNull);
    });

    test('crossing midnight: 00:10 starts at 23:40 the previous date', () {
      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: localMs(11, 0, 10),
        defaultPlan: plan(),
      );

      final DateTime start = DateTime.fromMillisecondsSinceEpoch(draft.startMs);
      final DateTime end = DateTime.fromMillisecondsSinceEpoch(draft.endMs);
      expect(end, DateTime(2026, 11, 11, 0, 10));
      expect(start, DateTime(2026, 11, 10, 23, 40));
    });
  });

  group('equality', () {
    test('is by value', () {
      const ManualSessionDraft a = ManualSessionDraft(
        planId: 'p1',
        subjectId: 's1',
        startMs: 1,
        endMs: 2,
        note: 'n',
      );
      final ManualSessionDraft b = a.copyWith();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.copyWith(subjectId: null), isNot(a));
      expect(a.copyWith(note: null), isNot(a));
    });
  });
}
