import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../plans/presentation/providers/library_providers.dart';
import '../../../plans/domain/plan.dart';
import '../../../plans/domain/subject.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../domain/subject_selection.dart';

/// A plan + optional subject pair remembered across launches (decision D6).
///
/// The selection stores ids only; names and colours are resolved live from the
/// plan and subject streams by [startTargetProvider], so a rename shows
/// immediately. The settings stream is read once at build time and is never
/// re-watched, so a choice the user just made is not overwritten by the
/// settings echo that the repository writes on start.
final class StartTarget {
  const StartTarget({required this.plan, required this.subject});

  final Plan plan;
  final Subject? subject;
}

/// Remembers the last-used plan/subject and lets the Today screen change it.
final startSelectionProvider =
    AsyncNotifierProvider<StartSelectionNotifier, SubjectSelection>(
      StartSelectionNotifier.new,
    );

class StartSelectionNotifier extends AsyncNotifier<SubjectSelection> {
  @override
  Future<SubjectSelection> build() async {
    final settings = await ref.read(settingsRepositoryProvider).read();
    final planId = settings.lastPlanId;
    if (planId != null) {
      return SubjectSelection(
        planId: planId,
        subjectId: settings.lastSubjectId,
      );
    }

    final plans = await ref.read(planRepositoryProvider).listPlans();
    final defaultPlan = _firstWhere(
      plans,
      (Plan p) => p.isDefault && !p.isArchived,
    );
    return SubjectSelection(planId: defaultPlan!.id, subjectId: null);
  }

  /// Updates the remembered selection. The settings echo from a subsequent
  /// start is intentionally ignored here.
  void select(String planId, {String? subjectId}) {
    state = AsyncValue.data(
      SubjectSelection(planId: planId, subjectId: subjectId),
    );
  }
}

/// All non-archived plans, for resolving the start target (archived plans fall
/// back to the default plan).
final plansProvider = StreamProvider.autoDispose<List<Plan>>((ref) {
  return ref.watch(planRepositoryProvider).watchPlans();
});

/// All non-archived subjects, for resolving the start target.
final subjectsProvider = StreamProvider.autoDispose<List<Subject>>((ref) {
  return ref.watch(subjectRepositoryProvider).watchAllSubjects();
});

/// Resolves the remembered selection to a live [StartTarget].
///
/// Falls back to the default plan when the selected plan is missing or
/// archived, and drops the subject when it is missing, archived, or belongs to
/// another plan (decision D6).
final startTargetProvider = Provider<StartTarget?>((ref) {
  final selection = ref.watch(startSelectionProvider);
  final plansAsync = ref.watch(plansProvider);
  final subjectsAsync = ref.watch(subjectsProvider);

  if (selection.isLoading || plansAsync.isLoading || subjectsAsync.isLoading) {
    return null;
  }
  if (selection.hasError || plansAsync.hasError || subjectsAsync.hasError) {
    return null;
  }

  final sel = selection.requireValue;
  final plans = plansAsync.requireValue;
  final subjects = subjectsAsync.requireValue;

  final plan = _firstWhere(plans, (Plan p) => p.id == sel.planId);
  final resolvedPlan =
      plan ?? _firstWhere(plans, (Plan p) => p.isDefault && !p.isArchived);
  if (resolvedPlan == null) {
    return null;
  }

  final subject = sel.subjectId == null
      ? null
      : _firstWhere(
          subjects,
          (Subject s) =>
              s.id == sel.subjectId &&
              s.planId == resolvedPlan.id &&
              !s.isArchived,
        );
  return StartTarget(plan: resolvedPlan, subject: subject);
});

/// Returns the first element of [list] matching [test], or null.
T? _firstWhere<T>(List<T> list, bool Function(T) test) {
  for (final element in list) {
    if (test(element)) {
      return element;
    }
  }
  return null;
}
