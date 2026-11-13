import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/db/app_database.dart';
import '../../data/drift_plan_repository.dart';
import '../../data/drift_subject_repository.dart';
import '../../domain/plan.dart';
import '../../domain/plan_repository.dart';
import '../../domain/plan_with_subject_count.dart';
import '../../domain/subject_repository.dart';

/// Builds a [PlanRepository] from the app database.
///
/// No singleton: a second instance may be created later (the background
/// isolate of T-18) with its own connection.
PlanRepository buildPlanRepository(AppDatabase db) => DriftPlanRepository(db);

/// [planRepositoryProvider] builds the plan repository from the app database.
final planRepositoryProvider = Provider<PlanRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return buildPlanRepository(db);
});

/// Builds a [SubjectRepository] from the app database.
///
/// No singleton, same reasoning as [buildPlanRepository].
SubjectRepository buildSubjectRepository(AppDatabase db) =>
    DriftSubjectRepository(db);

/// [subjectRepositoryProvider] builds the subject repository from the app
/// database.
final subjectRepositoryProvider = Provider<SubjectRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return buildSubjectRepository(db);
});

/// All non-archived plans, for the parent-plan dropdown of the Add/Edit sheet.
///
/// [PlanRepository.listPlans] hides archived plans by default, so an archived
/// plan can never be chosen as a subject's parent.
Future<List<Plan>> loadPlanOptions(PlanRepository repo) => repo.listPlans();

/// Whether the Library screen shows archived plans.
///
/// Defaults to false; archived plans are hidden behind this toggle.
final showArchivedProvider = NotifierProvider<ShowArchivedNotifier, bool>(
  ShowArchivedNotifier.new,
);

class ShowArchivedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Toggles the archived visibility.
  void toggle() => state = !state;
}

/// Stream of plans with their non-archived subject counts.
///
/// Backed by [PlanRepository.watchPlansWithSubjectCount], which returns every
/// plan (including archived ones) in a single grouped query. Archived plans
/// are filtered out here when [showArchived] is false, so the Library screen
/// hides them by default and re-subscribes when the toggle flips.
final libraryPlansProvider = StreamProvider<List<PlanWithSubjectCount>>((ref) {
  final repo = ref.watch(planRepositoryProvider);
  final showArchived = ref.watch(showArchivedProvider);
  return repo.watchPlansWithSubjectCount().map(
    (list) =>
        showArchived ? list : list.where((p) => !p.plan.isArchived).toList(),
  );
});

/// Total studied time for the plan with [planId].
///
/// Placeholder: returns [Duration.zero] until T-32 wires in
/// [StatsCalculator]. The Library screen shows `0m` from this provider, never
/// a hard-coded value.
/// TODO(T-32): wire StatsCalculator.
final planTotalProvider = Provider.family<Duration, String>(
  (ref, planId) => Duration.zero,
);
