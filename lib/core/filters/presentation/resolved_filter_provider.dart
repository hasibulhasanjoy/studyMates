import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/time/zone_rules.dart';
import '../../../features/plans/domain/plan.dart';
import '../../../features/plans/domain/subject.dart';
import '../../../features/plans/presentation/providers/library_providers.dart';
import '../../../features/settings/presentation/settings_providers.dart';
import '../../../features/timer/presentation/providers/today_providers.dart';
import '../domain/session_filter.dart';
import 'session_filter_notifier.dart';

/// Every plan a filter may pick, archived plans included (decision D6).
///
/// The stream is reactive, so a rename or an archive toggle re-emits and the
/// filter bar updates without reopening the sheet. A repository failure is
/// surfaced as a stream error instead of escaping provider creation, so the
/// screen can still render its previous state.
final filterPlansProvider = StreamProvider.autoDispose<List<Plan>>((ref) {
  try {
    return ref.watch(planRepositoryProvider).watchPlans(includeArchived: true);
  } catch (error, stackTrace) {
    return Stream<List<Plan>>.error(error, stackTrace);
  }
});

/// Every subject a filter may pick, archived subjects included (decision D6).
final filterSubjectsProvider = StreamProvider.autoDispose<List<Subject>>((ref) {
  try {
    return ref
        .watch(subjectRepositoryProvider)
        .watchAllSubjects(includeArchived: true);
  } catch (error, stackTrace) {
    return Stream<List<Subject>>.error(error, stackTrace);
  }
});

/// Plans sorted for the picker: case-insensitive name, id as a tie-break.
List<Plan> _sortedPlans(Iterable<Plan> plans) {
  final List<Plan> sorted = List<Plan>.of(plans);
  sorted.sort((Plan a, Plan b) {
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.id.compareTo(b.id);
  });
  return sorted;
}

/// Subjects sorted for a picker group: case-insensitive name, id tie-break.
List<Subject> _sortedSubjects(Iterable<Subject> subjects) {
  final List<Subject> sorted = List<Subject>.of(subjects);
  sorted.sort((Subject a, Subject b) {
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.id.compareTo(b.id);
  });
  return sorted;
}

/// Plans for the plan sheet, sorted by name and including archived plans.
final planOptionsProvider = Provider.autoDispose<AsyncValue<List<Plan>>>((ref) {
  return ref
      .watch(filterPlansProvider)
      .whenData((List<Plan> plans) => _sortedPlans(plans));
});

/// One plan header with its subjects in the subject sheet.
final class SubjectOptionGroup {
  /// Creates a group; [subjects] is copied into an unmodifiable list.
  SubjectOptionGroup({required this.plan, required List<Subject> subjects})
    : subjects = List<Subject>.unmodifiable(subjects);

  /// The plan whose subjects follow.
  final Plan plan;

  /// Its subjects, sorted by name; empty when the plan has none.
  final List<Subject> subjects;
}

/// Subjects grouped under every plan for the subject sheet (decision D5).
///
/// Plans with no matching subject are kept with an empty list so the sheet
/// can show "No subjects yet." instead of hiding the plan. Archived plans
/// and subjects are included and flagged by the sheet (decision D6).
final subjectOptionsProvider =
    Provider.autoDispose<AsyncValue<List<SubjectOptionGroup>>>((ref) {
      final AsyncValue<List<Plan>> plansAsync = ref.watch(filterPlansProvider);
      final AsyncValue<List<Subject>> subjectsAsync = ref.watch(
        filterSubjectsProvider,
      );
      if (plansAsync.hasError) {
        return AsyncError<List<SubjectOptionGroup>>(
          plansAsync.error!,
          plansAsync.stackTrace ?? StackTrace.empty,
        );
      }
      if (subjectsAsync.hasError) {
        return AsyncError<List<SubjectOptionGroup>>(
          subjectsAsync.error!,
          subjectsAsync.stackTrace ?? StackTrace.empty,
        );
      }
      final List<Plan>? plans = plansAsync.value;
      final List<Subject>? subjects = subjectsAsync.value;
      if (plans == null || subjects == null) {
        return const AsyncLoading<List<SubjectOptionGroup>>();
      }

      final Map<String, List<Subject>> byPlan = <String, List<Subject>>{};
      for (final Subject subject in subjects) {
        byPlan.putIfAbsent(subject.planId, () => <Subject>[]).add(subject);
      }
      return AsyncData<List<SubjectOptionGroup>>(<SubjectOptionGroup>[
        for (final Plan plan in _sortedPlans(plans))
          SubjectOptionGroup(
            plan: plan,
            subjects: _sortedSubjects(
              byPlan[plan.id] ?? const <Subject>[],
            ),
          ),
      ]);
    });

/// A filter resolved against the current plans, subjects and settings.
final class ResolvedFilter {
  /// Creates the resolved read model.
  const ResolvedFilter({
    required this.effective,
    required this.plan,
    required this.subject,
    required this.criteria,
  });

  /// The raw filter with stale ids dropped (decision D14).
  final SessionFilter effective;

  /// The selected plan, or the selected subject's plan (decision D4).
  final Plan? plan;

  /// The selected subject, when the scope is a subject.
  final Subject? subject;

  /// Instant criteria for the repositories, with the Stats date range
  /// stripped because Stats has no date filter (decision D13).
  final SessionCriteria criteria;

  /// True when the effective filter narrows a query.
  bool get isFiltered => !effective.isEmpty;

  /// A human label such as `BCS` or `BCS › English`, or null without a
  /// scope. It degrades to the subject name while plans are still loading.
  String? get scopeLabel {
    final Subject? selectedSubject = subject;
    if (selectedSubject != null) {
      final Plan? selectedPlan = plan;
      return selectedPlan == null
          ? selectedSubject.name
          : '${selectedPlan.name} › ${selectedSubject.name}';
    }
    return plan?.name;
  }

  @override
  bool operator ==(Object other) {
    return other is ResolvedFilter &&
        effective == other.effective &&
        plan == other.plan &&
        subject == other.subject &&
        criteria == other.criteria;
  }

  @override
  int get hashCode => Object.hash(effective, plan, subject, criteria);

  @override
  String toString() =>
      'ResolvedFilter(effective: $effective, plan: ${plan?.name}, '
      'subject: ${subject?.name}, criteria: $criteria)';
}

/// Resolves [FilterTarget]'s raw filter into display data and criteria.
///
/// Drops a plan or subject id that no longer exists *at read time* and
/// without mutating the notifier (decision D14). While the plan/subject
/// streams are loading (or failed) the raw ids are kept, so a temporary empty
/// repository cannot silently widen the user's filter. A selected subject
/// derives its plan, archived or not (decision D4).
final resolvedFilterProvider =
    Provider.autoDispose.family<ResolvedFilter, FilterTarget>((ref, target) {
      final SessionFilter raw = ref.watch(filterProviderFor(target));
      final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
      final ZoneRules zone = ref.watch(zoneRulesProvider);
      final AsyncValue<List<Plan>> plansAsync = ref.watch(filterPlansProvider);
      final AsyncValue<List<Subject>> subjectsAsync = ref.watch(
        filterSubjectsProvider,
      );
      final List<Plan>? plans = plansAsync.value;
      final List<Subject>? subjects = subjectsAsync.value;

      SessionFilter effective = raw;
      Plan? plan;
      Subject? subject;

      final String? subjectId = raw.subjectId;
      final String? planId = raw.planId;
      if (subjectId != null) {
        if (subjects != null) {
          subject = _findSubject(subjects, subjectId);
          if (subject == null) effective = effective.withoutScope();
        }
        final Subject? selected = subject;
        if (selected != null && plans != null) {
          plan = _findPlan(plans, selected.planId);
        }
      } else if (planId != null) {
        if (plans != null) {
          plan = _findPlan(plans, planId);
          if (plan == null) effective = effective.withoutScope();
        }
      }

      SessionCriteria criteria = effective.toCriteria(
        dayStartMinutes: dayStartMinutes,
        zone: zone,
      );
      if (target == FilterTarget.stats) {
        criteria = SessionCriteria(
          planId: criteria.planId,
          subjectId: criteria.subjectId,
        );
      }

      return ResolvedFilter(
        effective: effective,
        plan: plan,
        subject: subject,
        criteria: criteria,
      );
    });

Plan? _findPlan(List<Plan> plans, String id) {
  for (final Plan plan in plans) {
    if (plan.id == id) return plan;
  }
  return null;
}

Subject? _findSubject(List<Subject> subjects, String id) {
  for (final Subject subject in subjects) {
    if (subject.id == id) return subject;
  }
  return null;
}
