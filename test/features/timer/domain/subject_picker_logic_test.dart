import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/domain/subject_picker_logic.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';

Plan makePlan(
  String id,
  String name, {
  bool archived = false,
  bool isDefault = false,
  int color = 0xFF5B5BD6,
}) => Plan(
  id: id,
  name: name,
  color: color,
  icon: 'book',
  isArchived: archived,
  isDefault: isDefault,
  createdAt: 0,
  updatedAt: 0,
);

Subject makeSubject(
  String id,
  String planId,
  String name, {
  bool archived = false,
  int? color,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: color,
  isArchived: archived,
  createdAt: 0,
  updatedAt: 0,
);

/// The shared fixture from the ticket spec (section 6.2).
class Fixture {
  Fixture(this.plans, this.subjects);

  final List<Plan> plans;
  final List<Subject> subjects;
}

Fixture buildFixture() => Fixture(
  [
    makePlan('gen', 'General', isDefault: true),
    makePlan('bcs', 'BCS'),
    makePlan('ielts', 'IELTS'),
    makePlan('old', 'Old', archived: true),
  ],
  [
    makeSubject('bcs-eng', 'bcs', 'English'),
    makeSubject('bcs-dsa', 'bcs', 'DSA'),
    makeSubject('bcs-math', 'bcs', 'Math', archived: true),
    makeSubject('ielts-eng', 'ielts', 'English'),
    makeSubject('old-hist', 'old', 'History'),
  ],
);

List<String> planNames(List<PickerPlanGroup> groups) =>
    groups.map((g) => g.plan.name).toList();

List<String> subjectNames(PickerPlanGroup group) =>
    group.subjects.map((s) => s.name).toList();

SubjectSelection sel(String planId, [String? subjectId]) =>
    SubjectSelection(planId: planId, subjectId: subjectId);

void main() {
  group('buildPickerGroups', () {
    late Fixture fixture;

    setUp(() => fixture = buildFixture());

    test('empty query shows every visible plan, sorted by name', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: '',
      );

      expect(planNames(groups), ['BCS', 'General', 'IELTS']);
      expect(groups.every((g) => g.showNoSubjectRow), isTrue);
    });

    test('empty query hides archived plans and archived subjects', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: '',
      );

      expect(planNames(groups), isNot(contains('Old')));
      final bcs = groups.firstWhere((g) => g.plan.name == 'BCS');
      expect(subjectNames(bcs), ['DSA', 'English']);
      expect(subjectNames(bcs), isNot(contains('Math')));
    });

    test('empty query keeps a plan with zero subjects (General)', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: '',
      );

      final general = groups.firstWhere((g) => g.plan.name == 'General');
      expect(general.subjects, isEmpty);
      expect(general.showNoSubjectRow, isTrue);
    });

    test('subject-name query matches across plans, case-insensitively', () {
      for (final query in const ['eng', 'ENG', '  eng  ']) {
        final groups = buildPickerGroups(
          plans: fixture.plans,
          subjects: fixture.subjects,
          query: query,
        );

        expect(planNames(groups), ['BCS', 'IELTS'], reason: 'query "$query"');
        for (final group in groups) {
          expect(subjectNames(group), ['English']);
          expect(group.showNoSubjectRow, isFalse);
        }
      }
    });

    test('a zero-subject plan is hidden when only a subject matches', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: 'eng',
      );

      expect(planNames(groups), isNot(contains('General')));
    });

    test('a plan-name match shows all its subjects and the No subject row', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: 'bcs',
      );

      expect(planNames(groups), ['BCS']);
      expect(subjectNames(groups.single), ['DSA', 'English']);
      expect(groups.single.showNoSubjectRow, isTrue);
    });

    test('an archived subject never matches, even by its exact name', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: 'math',
      );

      expect(groups, isEmpty);
    });

    test('a query with no match returns no groups', () {
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: 'zzzz',
      );

      expect(groups, isEmpty);
    });

    test('Bangla subject names are found by a Bangla query', () {
      final plans = [makePlan('bh', 'Bhasha')];
      final subjects = [makeSubject('bh-1', 'bh', 'বাংলা')];

      final groups = buildPickerGroups(
        plans: plans,
        subjects: subjects,
        query: 'বাংলা',
      );

      expect(planNames(groups), ['Bhasha']);
      expect(subjectNames(groups.single), ['বাংলা']);
    });

    test('archived plans hide everything under them (D4)', () {
      // A query that matches both the archived plan name and its subject.
      final groups = buildPickerGroups(
        plans: fixture.plans,
        subjects: fixture.subjects,
        query: 'old',
      );

      expect(groups, isEmpty);
    });
  });

  group('validateSelection', () {
    late Fixture fixture;

    setUp(() => fixture = buildFixture());

    SubjectSelection? validate(SubjectSelection? raw) => validateSelection(
      raw: raw,
      plans: fixture.plans,
      subjects: fixture.subjects,
    );

    test('a valid pair returns itself', () {
      final raw = sel('bcs', 'bcs-eng');
      expect(validate(raw), raw);
    });

    test('an archived subject degrades to plan-only', () {
      expect(validate(sel('bcs', 'bcs-math')), sel('bcs'));
    });

    test('a subject from another plan degrades to plan-only', () {
      expect(validate(sel('bcs', 'ielts-eng')), sel('bcs'));
    });

    test('a missing subject degrades to plan-only', () {
      expect(validate(sel('bcs', 'nope')), sel('bcs'));
    });

    test('an archived plan returns null', () {
      expect(validate(sel('old', 'old-hist')), isNull);
      expect(validate(sel('old')), isNull);
    });

    test('a missing plan returns null', () {
      expect(validate(sel('nope', 'nope-sub')), isNull);
    });

    test('null raw returns null', () {
      expect(validate(null), isNull);
    });

    test('plan-only is valid and returns itself', () {
      final raw = sel('bcs');
      expect(validate(raw), raw);
    });
  });

  group('buildRecentSelections', () {
    late Fixture fixture;

    setUp(() => fixture = buildFixture());

    List<SubjectSelection> build({
      SubjectSelection? lastUsed,
      List<SubjectSelection> fromSessions = const [],
      int limit = kMaxRecentChips,
    }) => buildRecentSelections(
      lastUsed: lastUsed,
      fromSessions: fromSessions,
      plans: fixture.plans,
      subjects: fixture.subjects,
      limit: limit,
    );

    test(
      'last-used pair first, then session pairs, deduped, invalid dropped',
      () {
        final result = build(
          lastUsed: sel('bcs', 'bcs-eng'),
          fromSessions: [
            sel('ielts', 'ielts-eng'),
            sel('bcs', 'bcs-eng'),
            sel('bcs'),
            sel('old', 'old-hist'),
            sel('bcs', 'bcs-math'),
          ],
        );

        expect(result, [
          sel('bcs', 'bcs-eng'),
          sel('ielts', 'ielts-eng'),
          sel('bcs'),
        ]);
      },
    );

    test('the limit is respected and order preserved', () {
      final plans = [makePlan('p', 'P')];
      final subjects = [
        for (final c in const ['a', 'b', 'c', 'd', 'e', 'f'])
          makeSubject('s-$c', 'p', c),
      ];
      final result = buildRecentSelections(
        lastUsed: null,
        fromSessions: [
          for (final c in const ['a', 'b', 'c', 'd', 'e', 'f'])
            sel('p', 's-$c'),
        ],
        plans: plans,
        subjects: subjects,
      );

      expect(result, [
        sel('p', 's-a'),
        sel('p', 's-b'),
        sel('p', 's-c'),
        sel('p', 's-d'),
      ]);
      expect(kMaxRecentChips, 4);
    });

    test('a recent pair with a distinct custom limit is capped', () {
      final plans = [makePlan('p', 'P')];
      final subjects = [
        for (final c in const ['a', 'b', 'c']) makeSubject('s-$c', 'p', c),
      ];
      final result = buildRecentSelections(
        lastUsed: null,
        fromSessions: [
          for (final c in const ['a', 'b', 'c']) sel('p', 's-$c'),
        ],
        plans: plans,
        subjects: subjects,
        limit: 2,
      );

      expect(result, [sel('p', 's-a'), sel('p', 's-b')]);
    });

    test('null last-used and no sessions yields an empty list', () {
      expect(build(), isEmpty);
    });

    test('an invalid last-used pair is dropped', () {
      expect(build(lastUsed: sel('old', 'old-hist')), isEmpty);
    });
  });

  group('resolveInitialSelection', () {
    late Fixture fixture;

    setUp(() => fixture = buildFixture());

    SubjectSelection? resolve(SubjectSelection? lastUsed) =>
        resolveInitialSelection(
          lastUsed: lastUsed,
          plans: fixture.plans,
          subjects: fixture.subjects,
        );

    test('a valid last-used pair is returned unchanged', () {
      expect(resolve(sel('bcs', 'bcs-eng')), sel('bcs', 'bcs-eng'));
    });

    test('an archived subject degrades to plan-only', () {
      expect(resolve(sel('bcs', 'bcs-math')), sel('bcs'));
    });

    test('an archived plan falls back to General with no subject', () {
      expect(resolve(sel('old', 'old-hist')), sel('gen'));
    });

    test('null last-used falls back to General with no subject', () {
      expect(resolve(null), sel('gen'));
    });

    test('no plans at all returns null', () {
      expect(
        resolveInitialSelection(
          lastUsed: null,
          plans: const [],
          subjects: const [],
        ),
        isNull,
      );
    });
  });
}
