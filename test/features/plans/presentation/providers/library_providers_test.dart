import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/plans/domain/plan_with_subject_count.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';

/// Returns a future that completes with the next emission of
/// [libraryPlansProvider].
Future<List<PlanWithSubjectCount>> nextPlans(
  ProviderContainer container,
) async {
  final completer = Completer<List<PlanWithSubjectCount>>();
  // ignore: unused_local_variable — the listener must stay registered.
  final _ = container.listen(libraryPlansProvider, (prev, value) {
    final list = value.asData?.value;
    if (list != null && !completer.isCompleted) {
      completer.complete(list);
    }
  });
  return completer.future;
}

void main() {
  group('T-09 step 3: library providers', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.doWhenOpened((_) async {});
    });

    tearDown(() async {
      await db.close();
    });

    test('showArchived defaults to false', () {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(container.read(showArchivedProvider), isFalse);
    });

    test('toggling flips the value', () {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      expect(container.read(showArchivedProvider), isFalse);
      container.read(showArchivedProvider.notifier).toggle();
      expect(container.read(showArchivedProvider), isTrue);
      container.read(showArchivedProvider.notifier).toggle();
      expect(container.read(showArchivedProvider), isFalse);
    });

    test('archived plan is hidden by default and shown when toggled', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final repo = container.read(planRepositoryProvider);
      final plan = await repo.createPlan(name: 'History');
      await repo.setPlanArchived(plan.id, archived: true);

      final hidden = await nextPlans(container);
      expect(
        hidden.any((p) => p.plan.id == plan.id),
        isFalse,
        reason: 'archived plan must be hidden by default',
      );

      container.read(showArchivedProvider.notifier).toggle();
      final visible = await nextPlans(container);
      expect(
        visible.any((p) => p.plan.id == plan.id),
        isTrue,
        reason: 'archived plan must be visible when the toggle is on',
      );
    });

    test('planTotalProvider returns Duration.zero for any plan id', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final repo = container.read(planRepositoryProvider);
      final general = await repo.createPlan(name: 'BCS');

      expect(container.read(planTotalProvider(general.id)), Duration.zero);
      expect(
        container.read(planTotalProvider('does-not-exist')),
        Duration.zero,
      );
    });

    test('the list updates reactively after a plan is created', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final seen = <List<PlanWithSubjectCount>>[];
      container.listen(libraryPlansProvider, (_, value) {
        final list = value.asData?.value;
        if (list != null) {
          seen.add(list);
        }
      });

      // Prime the stream so the first emission is the baseline (General only).
      await nextPlans(container);
      seen.clear();

      final repo = container.read(planRepositoryProvider);
      await repo.createPlan(name: 'BCS');

      final latest = await nextPlans(container);

      expect(
        seen,
        isNotEmpty,
        reason: 'the list must re-emit after a plan is created',
      );
      expect(latest.any((p) => p.plan.name == 'BCS'), isTrue);
    });

    test('the list updates reactively after a plan is archived', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      final repo = container.read(planRepositoryProvider);
      final plan = await repo.createPlan(name: 'History');

      final seen = <List<PlanWithSubjectCount>>[];
      container.listen(libraryPlansProvider, (_, value) {
        final list = value.asData?.value;
        if (list != null) {
          seen.add(list);
        }
      });

      // Prime the stream and clear the baseline emission.
      await nextPlans(container);
      seen.clear();

      await repo.setPlanArchived(plan.id, archived: true);

      // Enable showing archived to see the updated plan.
      container.read(showArchivedProvider.notifier).toggle();

      final latest = await nextPlans(container);

      expect(
        seen,
        isNotEmpty,
        reason: 'the list must re-emit after a plan is archived',
      );
      expect(
        latest.any((p) => p.plan.id == plan.id && p.plan.isArchived),
        isTrue,
      );
    });
  });
}
