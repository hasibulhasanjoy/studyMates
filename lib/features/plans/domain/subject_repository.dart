library;

import 'subject.dart';

/// Repository interface for subjects (functional spec FR-SUB-1 to 6).
///
/// Error codes that can be thrown:
///   - E_NOT_FOUND: the subject or its plan does not exist.
///   - E_NAME_EMPTY: name is empty after trim or longer than 40 characters.
///   - E_NAME_TAKEN: a subject with that name already exists in the plan.
///   - E_PLAN_ARCHIVED: cannot create a subject in an archived plan.
///   - E_HAS_SESSIONS: deleting a subject that has sessions is rejected.
abstract class SubjectRepository {
  /// Watch subjects of [planId], optionally including archived ones.
  ///
  /// Sorted by name case-insensitively. Archives are hidden unless
  /// [includeArchived] is true.
  Stream<List<Subject>> watchSubjects(
    String planId, {
    bool includeArchived = false,
  });

  /// Watch every subject across all plans, optionally including archived ones.
  ///
  /// Archived rows are hidden unless [includeArchived] is true. The Subject
  /// Picker (T-13) uses this to group subjects under their plan headers; it
  /// passes the default (non-archived) list and the picker logic applies the
  /// archive rules defensively too.
  Stream<List<Subject>> watchAllSubjects({bool includeArchived = false});

  /// Watch the subject with [id].
  ///
  /// Emits `null` when the subject does not exist or is deleted.
  Stream<Subject?> watchSubject(String id);

  /// Get the subject with [id], or null when it does not exist.
  Future<Subject?> getSubject(String id);

  /// Create a subject inside [planId] with [name].
  ///
  /// [color] is optional; null means inherit the plan colour.
  /// Throws E_NOT_FOUND if the plan is missing; E_PLAN_ARCHIVED if the plan
  /// is archived; E_NAME_EMPTY or E_NAME_TAKEN on conflict.
  Future<Subject> createSubject({
    required String planId,
    required String name,
    int? color,
  });

  /// Rename the subject with [id] to [name].
  ///
  /// Throws E_NOT_FOUND if missing; E_NAME_EMPTY or E_NAME_TAKEN on conflict.
  Future<Subject> renameSubject(String id, String name);

  /// Set the colour override of the subject with [id].
  ///
  /// [color] is null to clear the override and inherit the parent plan colour.
  /// Throws E_NOT_FOUND if missing.
  Future<Subject> setSubjectColor(String id, int? color);

  /// Archive or unarchive the subject with [id].
  ///
  /// Throws E_NOT_FOUND if missing.
  Future<Subject> setSubjectArchived(String id, {required bool archived});

  /// Delete the subject with [id].
  ///
  /// Throws E_NOT_FOUND if missing; E_HAS_SESSIONS when it has sessions.
  Future<void> deleteSubject(String id);

  /// Move the subject with [id] to [newPlanId].
  ///
  /// Throws E_NOT_FOUND if the subject or target plan is missing;
  /// E_PLAN_ARCHIVED if the target plan is archived; E_NAME_TAKEN on name
  /// conflict. Returns the subject unchanged when moving to its own plan.
  Future<Subject> moveSubject(String id, String newPlanId);
}
