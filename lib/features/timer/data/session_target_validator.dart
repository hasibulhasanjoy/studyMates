library;

import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/db/tables.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

/// Plan and subject checks shared by the flows that create a session: the
/// timer start and the manual create. Editing an existing session validates
/// only that its target still exists, so history stays editable after a plan
/// or subject is archived.
///
/// One order for both flows, so the same invalid data fails the same way no
/// matter where it was entered (FR-TMR-1, FR-EDT-3, invariant I7):
///
/// 1. `E_NOT_FOUND`     the plan does not exist.
/// 2. `E_PLAN_ARCHIVED` the plan is archived.
/// 3. `E_NOT_FOUND`     the subject does not exist.
/// 4. `E_SUBJECT_ARCHIVED` the subject is archived.
/// 5. `E_SUBJECT_PLAN_MISMATCH` the subject belongs to another plan.
///
/// The caller receives a [ValidationCode]; it wraps it in its own exception
/// type (`RepositoryException` or `SessionEditException`).
final class SessionTargetValidator {
  const SessionTargetValidator._();

  /// The plan row with [planId], or `E_NOT_FOUND`.
  static Future<PlanRow> requirePlan(AppDatabase db, String planId) async {
    final PlanRow? plan = await (db.select(
      db.plans,
    )..where((Plans p) => p.id.equals(planId))).getSingleOrNull();
    if (plan == null) {
      throw const SessionTargetError(ValidationCode.eNotFound);
    }
    return plan;
  }

  /// The subject row with [subjectId], or `E_NOT_FOUND`.
  static Future<SubjectRow> requireSubject(
    AppDatabase db,
    String subjectId,
  ) async {
    final SubjectRow? subject = await (db.select(
      db.subjects,
    )..where((Subjects s) => s.id.equals(subjectId))).getSingleOrNull();
    if (subject == null) {
      throw const SessionTargetError(ValidationCode.eNotFound);
    }
    return subject;
  }

  /// Runs checks 1 to 5 in order; [subjectId] may be null ("No subject").
  static Future<void> validate({
    required AppDatabase db,
    required String planId,
    String? subjectId,
  }) async {
    final PlanRow plan = await requirePlan(db, planId);
    if (plan.isArchived) {
      throw const SessionTargetError(ValidationCode.ePlanArchived);
    }
    if (subjectId == null) return;
    final SubjectRow subject = await requireSubject(db, subjectId);
    if (subject.isArchived) {
      throw const SessionTargetError(ValidationCode.eSubjectArchived);
    }
    if (subject.planId != planId) {
      throw const SessionTargetError(ValidationCode.eSubjectPlanMismatch);
    }
  }
}

/// Internal signal from [SessionTargetValidator]; callers convert it into the
/// exception their interface documents.
final class SessionTargetError implements Exception {
  /// Creates the signal for [code].
  const SessionTargetError(this.code);

  /// The failing §15 code.
  final ValidationCode code;

  @override
  String toString() => 'SessionTargetError(${code.code})';
}
