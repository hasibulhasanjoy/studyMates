@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../support/filter_fixture.dart';
import '../../../support/tz_zone_rules.dart';

int utcMs(int day, int hour, [int minute = 0]) {
  return DateTime.utc(2026, 11, day, hour, minute).millisecondsSinceEpoch;
}

DateTime date(int day) => DateTime(2026, 11, day);

void main() {
  late ZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  final List<Plan> plans = fixturePlans();
  final List<Subject> subjects = fixtureSubjects();

  ProviderContainer makeContainer({
    Stream<List<Plan>>? planStream,
    Stream<List<Subject>>? subjectStream,
    int dayStartMinutes = 0,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        filterPlansProvider.overrideWith(
          (Ref ref) => planStream ?? Stream<List<Plan>>.value(plans),
        ),
        filterSubjectsProvider.overrideWith(
          (Ref ref) => subjectStream ?? Stream<List<Subject>>.value(subjects),
        ),
        dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
        zoneRulesProvider.overrideWithValue(utc),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Keeps both list streams alive and waits for their first value.
  Future<void> loaded(ProviderContainer container) async {
    final ProviderSubscription<AsyncValue<List<Plan>>> plansSub = container
        .listen(filterPlansProvider, (_, __) {});
    final ProviderSubscription<AsyncValue<List<Subject>>> subjectsSub =
        container.listen(filterSubjectsProvider, (_, __) {});
    addTearDown(plansSub.close);
    addTearDown(subjectsSub.close);
    await container.read(filterPlansProvider.future);
    await container.read(filterSubjectsProvider.future);
  }

  group('T-33 resolvedFilterProvider scope', () {
    test('an empty filter resolves to no scope and empty criteria', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.isFiltered, isFalse);
      expect(resolved.plan, isNull);
      expect(resolved.subject, isNull);
      expect(resolved.scopeLabel, isNull);
      expect(resolved.criteria, SessionCriteria.none);
    });

    test('a plan selection resolves the plan and its criteria', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);
      container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.isFiltered, isTrue);
      expect(resolved.plan?.id, kBcsPlanId);
      expect(resolved.subject, isNull);
      expect(resolved.scopeLabel, 'BCS');
      expect(resolved.criteria.planId, kBcsPlanId);
      expect(resolved.criteria.subjectId, isNull);
      expect(resolved.criteria.startedFromMs, isNull);
    });

    test('a subject selection derives its plan (D4)', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);
      container
          .read(logFilterProvider.notifier)
          .selectSubject(kBcsEnglishId);

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.plan?.id, kBcsPlanId);
      expect(resolved.subject?.id, kBcsEnglishId);
      expect(resolved.scopeLabel, 'BCS › English');
      expect(resolved.criteria.subjectId, kBcsEnglishId);
      expect(resolved.criteria.planId, isNull);
    });

    test('an archived subject in an archived plan still resolves (D6)', () async {
      final Subject archivedSubject = fixtureSubject(
        id: 'subject-old-english',
        planId: kOldPlanId,
        name: 'English',
        isArchived: true,
      );
      final ProviderContainer container = makeContainer(
        subjectStream: Stream<List<Subject>>.value(<Subject>[
          ...subjects,
          archivedSubject,
        ]),
      );
      await loaded(container);
      container
          .read(statsFilterProvider.notifier)
          .selectSubject(archivedSubject.id);

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.stats),
      );

      expect(resolved.plan?.id, kOldPlanId);
      expect(resolved.plan?.isArchived, isTrue);
      expect(resolved.subject?.isArchived, isTrue);
      expect(resolved.scopeLabel, 'Old › English');
    });
  });

  group('T-33 resolvedFilterProvider stale ids (D14)', () {
    test('a stale plan id is dropped, not written back', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);
      container.read(logFilterProvider.notifier).selectPlan('missing');

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.isFiltered, isFalse);
      expect(resolved.plan, isNull);
      expect(resolved.criteria.isEmpty, isTrue);
      // The raw state still holds the id: resolution never mutates it.
      expect(container.read(logFilterProvider).planId, 'missing');
    });

    test('a stale subject id is dropped, not written back', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);
      container.read(logFilterProvider.notifier).selectSubject('missing');

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.isFiltered, isFalse);
      expect(resolved.subject, isNull);
      expect(container.read(logFilterProvider).subjectId, 'missing');
    });

    test('ids are kept while the lists are loading', () async {
      final StreamController<List<Plan>> planController =
          StreamController<List<Plan>>();
      final StreamController<List<Subject>> subjectController =
          StreamController<List<Subject>>();
      addTearDown(planController.close);
      addTearDown(subjectController.close);
      final ProviderContainer container = makeContainer(
        planStream: planController.stream,
        subjectStream: subjectController.stream,
      );
      container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );

      expect(resolved.isFiltered, isTrue);
      expect(resolved.plan, isNull);
      expect(resolved.criteria.planId, kBcsPlanId);
    });
  });

  group('T-33 resolvedFilterProvider criteria', () {
    test('the Log date range becomes study-day instants (D8)', () async {
      final ProviderContainer container = makeContainer(dayStartMinutes: 240);
      await loaded(container);
      container
          .read(logFilterProvider.notifier)
          .setDateRange(date(10), date(10));

      final SessionCriteria criteria = container
          .read(resolvedFilterProvider(FilterTarget.log))
          .criteria;

      expect(criteria.startedFromMs, utcMs(10, 4));
      expect(criteria.startedToMsExclusive, utcMs(11, 4));
    });

    test('the Stats target strips a date range (D13)', () async {
      final ProviderContainer container = makeContainer(dayStartMinutes: 240);
      await loaded(container);
      container
          .read(statsFilterProvider.notifier)
          .setDateRange(date(10), date(11));
      container
          .read(statsFilterProvider.notifier)
          .selectPlan(kIeltsPlanId);

      final SessionCriteria criteria = container
          .read(resolvedFilterProvider(FilterTarget.stats))
          .criteria;

      expect(criteria.planId, kIeltsPlanId);
      expect(criteria.startedFromMs, isNull);
      expect(criteria.startedToMsExclusive, isNull);
    });

    test('Log and Stats resolve the same raw filter independently', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);
      container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);
      container
          .read(statsFilterProvider.notifier)
          .selectSubject(kIeltsEnglishId);

      expect(
        container.read(resolvedFilterProvider(FilterTarget.log)).criteria.planId,
        kBcsPlanId,
      );
      expect(
        container
            .read(resolvedFilterProvider(FilterTarget.stats))
            .criteria
            .subjectId,
        kIeltsEnglishId,
      );
    });
  });

  group('T-33 filter options', () {
    test('plans are sorted by name and include archived rows', () async {
      final ProviderContainer container = makeContainer();
      await loaded(container);

      final List<Plan> options = container.read(planOptionsProvider).value!;

      expect(
        options.map((Plan p) => p.name).toList(),
        <String>['BCS', 'General', 'IELTS', 'Old'],
      );
      expect(options.last.isArchived, isTrue);
    });

    test('subjects are grouped under every plan, empty groups kept', () async {
      final List<Plan> groupingPlans = <Plan>[
        fixturePlan(id: 'plan-general', name: 'General', isDefault: true),
        fixturePlan(id: kBcsPlanId, name: 'BCS'),
        fixturePlan(id: kIeltsPlanId, name: 'IELTS'),
      ];
      final List<Subject> groupingSubjects = <Subject>[
        fixtureSubject(
          id: kBcsMathId,
          planId: kBcsPlanId,
          name: 'Math',
        ),
        fixtureSubject(
          id: kBcsEnglishId,
          planId: kBcsPlanId,
          name: 'English',
        ),
        fixtureSubject(
          id: kIeltsEnglishId,
          planId: kIeltsPlanId,
          name: 'English',
        ),
      ];
      final ProviderContainer container = makeContainer(
        planStream: Stream<List<Plan>>.value(groupingPlans),
        subjectStream: Stream<List<Subject>>.value(groupingSubjects),
      );
      await loaded(container);

      final List<SubjectOptionGroup> groups = container
          .read(subjectOptionsProvider)
          .value!;

      expect(
        groups.map((SubjectOptionGroup g) => g.plan.name).toList(),
        <String>['BCS', 'General', 'IELTS'],
      );
      expect(
        groups[0].subjects.map((Subject s) => s.name).toList(),
        <String>['English', 'Math'],
      );
      expect(groups[1].subjects, isEmpty);
      expect(groups[2].subjects.single.name, 'English');
    });

    test('a plan failure surfaces as an error, not a crash', () async {
      final ProviderContainer container = makeContainer(
        planStream: Stream<List<Plan>>.error(StateError('plans down')),
      );
      final ProviderSubscription<AsyncValue<List<Plan>>> sub = container
          .listen(planOptionsProvider, (_, __) {});
      addTearDown(sub.close);
      await pumpEventQueue();

      expect(container.read(planOptionsProvider).hasError, isTrue);
      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );
      expect(resolved.criteria, SessionCriteria.none);
    });
  });

  group('T-33 filter reactivity', () {
    test('a rename re-emits without resetting the selection', () async {
      final StreamController<List<Plan>> planController =
          StreamController<List<Plan>>();
      final ProviderContainer container = makeContainer(
        planStream: planController.stream,
      );
      final ProviderSubscription<ResolvedFilter> sub = container.listen(
        resolvedFilterProvider(FilterTarget.log),
        (_, __) {},
      );
      addTearDown(sub.close);
      final ProviderSubscription<AsyncValue<List<Plan>>> plansSub = container
          .listen(filterPlansProvider, (_, __) {});
      addTearDown(plansSub.close);

      planController.add(plans);
      await pumpEventQueue();
      container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);
      expect(
        container.read(resolvedFilterProvider(FilterTarget.log)).scopeLabel,
        'BCS',
      );

      planController.add(<Plan>[
        for (final Plan plan in plans)
          if (plan.id == kBcsPlanId) plan.copyWith(name: 'BCS Renamed') else plan,
      ]);
      await pumpEventQueue();

      final ResolvedFilter resolved = container.read(
        resolvedFilterProvider(FilterTarget.log),
      );
      expect(resolved.scopeLabel, 'BCS Renamed');
      expect(resolved.criteria.planId, kBcsPlanId);
      await planController.close();
    });
  });
}
