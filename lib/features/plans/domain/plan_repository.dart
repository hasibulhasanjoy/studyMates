library;

import 'plan.dart';
import 'plan_with_subject_count.dart';

/// Repository interface for plans (functional spec FR-PLN-1 to 6).
///
/// Error codes that can be thrown:
///   - E_NAME_EMPTY: name is empty after trim or longer than 40 characters.
///   - E_NAME_TAKEN: a plan with that name already exists.
///   - E_NOT_FOUND: the plan with [id] does not exist.
///   - E_DEFAULT_PLAN: the default plan cannot be archived or deleted.
///   - E_PLAN_ARCHIVED: an operation on an archived plan is rejected.
///   - E_HAS_SESSIONS: deleting a plan that has sessions is rejected.
abstract class PlanRepository {
  /// Watch all plans, optionally including archived ones.
  ///
  /// Defaults are sorted first, then by name case-insensitively.
  /// Archives are hidden unless [includeArchived] is true.
  Stream<List<Plan>> watchPlans({bool includeArchived = false});

  /// Watch all plans with their non-archived subject counts.
  ///
  /// Uses a single LEFT JOIN + GROUP BY query for efficiency (no N+1).
  ///
  /// Includes all plans (archived plans appear with isArchived = true),
  /// but only counts NON-archived subjects.
  ///
  /// Order: default plan first, then by name case-insensitive.
  Stream<List<PlanWithSubjectCount>> watchPlansWithSubjectCount();

  /// Watch the plan with [id].
  ///
  /// Emits `null` when the plan does not exist or is deleted.
  Stream<Plan?> watchPlan(String id);

  /// Get the plan with [id], or null when it does not exist.
  Future<Plan?> getPlan(String id);

  /// Read all plans once, optionally including archived ones.
  ///
  /// Same ordering and archive rules as [watchPlans], but a one-shot
  /// [Future] for pickers that only need a snapshot (the parent-plan dropdown
  /// of the Add/Edit sheet).
  Future<List<Plan>> listPlans({bool includeArchived = false});

  /// Create a plan with [name] (trimmed, 1–40 chars).
  ///
  /// [color] defaults to Indigo `0xFF5B5BD6`, [icon] defaults to `book`.
  /// Throws E_NAME_EMPTY or E_NAME_TAKEN.
  Future<Plan> createPlan({required String name, int? color, String? icon});

  /// Rename the plan with [id] to [name].
  ///
  /// Throws E_NOT_FOUND if missing; E_NAME_EMPTY or E_NAME_TAKEN on conflict.
  Future<Plan> renamePlan(String id, String name);

  /// Set the color of the plan with [id].
  ///
  /// Throws E_NOT_FOUND if missing.
  Future<Plan> setPlanColor(String id, int color);

  /// Archive or unarchive the plan with [id].
  ///
  /// Throws E_NOT_FOUND if missing; E_DEFAULT_PLAN when archiving the
  /// default plan.
  Future<Plan> setPlanArchived(String id, {required bool archived});

  /// Delete the plan with [id] and all its subjects.
  ///
  /// Throws E_NOT_FOUND if missing; E_DEFAULT_PLAN for the default plan;
  /// E_HAS_SESSIONS when it has any session.
  Future<void> deletePlan(String id);
}
