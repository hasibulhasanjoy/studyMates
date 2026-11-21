library;

import 'package:drift/drift.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/id/new_id.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart' show Subject;
import 'package:studymates/features/plans/domain/name_validator.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Drift implementation of [SubjectRepository].
class DriftSubjectRepository implements SubjectRepository {
  DriftSubjectRepository(AppDatabase database, {int Function()? clock})
    : _database = database,
      _clock = clock ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch);

  final AppDatabase _database;
  final int Function() _clock;

  int get _nowMs => _clock();

  /// Private row-to-entity mapper.
  Subject _fromRow(SubjectRow row) => Subject(
    id: row.id,
    planId: row.planId,
    name: row.name,
    color: row.color,
    isArchived: row.isArchived,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  @override
  Stream<List<Subject>> watchSubjects(
    String planId, {
    bool includeArchived = false,
  }) {
    final query = _database.select(_database.subjects)
      ..where((s) => s.planId.equals(planId));

    // Sort by name case-insensitively
    query.orderBy([(s) => OrderingTerm(expression: s.name.lower())]);

    // Hide archived subjects unless includeArchived is true
    if (!includeArchived) {
      query.where((s) => s.isArchived.equals(false));
    }

    return query.watch().map((rows) => rows.map(_fromRow).toList());
  }

  @override
  Stream<List<Subject>> watchAllSubjects({bool includeArchived = false}) {
    final query = _database.select(_database.subjects);

    // Sort by plan then name, case-insensitively. The picker re-sorts and
    // groups, so this is only a stable, deterministic default.
    query.orderBy([
      (s) => OrderingTerm(expression: s.planId.lower()),
      (s) => OrderingTerm(expression: s.name.lower()),
    ]);

    if (!includeArchived) {
      query.where((s) => s.isArchived.equals(false));
    }

    return query.watch().map((rows) => rows.map(_fromRow).toList());
  }

  @override
  Stream<Subject?> watchSubject(String id) {
    final query = _database.select(_database.subjects)
      ..where((s) => s.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row != null ? _fromRow(row) : null,
    );
  }

  @override
  Future<Subject?> getSubject(String id) async {
    final query = _database.select(_database.subjects)
      ..where((s) => s.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? _fromRow(row) : null;
  }

  @override
  Future<Subject> createSubject({
    required String planId,
    required String name,
    int? color,
  }) async {
    // Normalize name
    final normalizedName = NameValidator.normalize(name);

    // Check plan exists and is not archived
    final planQuery = _database.select(_database.plans)
      ..where((p) => p.id.equals(planId));
    final planRow = await planQuery.getSingleOrNull();

    if (planRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    if (planRow.isArchived) {
      throw RepositoryException(
        ValidationCode.ePlanArchived,
        'This plan is archived. Unarchive it first.',
      );
    }

    // Check uniqueness within the plan (case-insensitive)
    final existingSubjects = await (_database.select(
      _database.subjects,
    )..where((s) => s.planId.equals(planId))).get();

    final nameTaken = existingSubjects.any(
      (s) => s.name.toLowerCase() == normalizedName.toLowerCase(),
    );

    if (nameTaken) {
      throw RepositoryException(
        ValidationCode.eNameTaken,
        'This name already exists.',
      );
    }

    final now = _nowMs;
    final subjectId = newId();

    await _database
        .into(_database.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: subjectId,
            planId: planId,
            name: normalizedName,
            color: color != null ? Value(color) : const Value.absent(),
            isArchived: const Value(false),
            createdAt: now,
            updatedAt: now,
          ),
        );

    return _fromRow(
      SubjectRow(
        id: subjectId,
        planId: planId,
        name: normalizedName,
        color: color,
        isArchived: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<Subject> renameSubject(String id, String name) async {
    final normalizedName = NameValidator.normalize(name);

    // Get target subject first
    final targetSubject = await getSubject(id);
    if (targetSubject == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    // Check uniqueness within the plan excluding self
    final existingSubjects = await (_database.select(
      _database.subjects,
    )..where((s) => s.planId.equals(targetSubject.planId))).get();

    final nameTaken = existingSubjects.any(
      (s) => s.id != id && s.name.toLowerCase() == normalizedName.toLowerCase(),
    );

    if (nameTaken) {
      throw RepositoryException(
        ValidationCode.eNameTaken,
        'This name already exists.',
      );
    }

    final now = _nowMs;

    await _database.transaction(() async {
      await (_database.update(
        _database.subjects,
      )..where((s) => s.id.equals(id))).write(
        SubjectsCompanion(name: Value(normalizedName), updatedAt: Value(now)),
      );
    });

    // Re-read the subject to return updated entity
    final row = await (_database.select(
      _database.subjects,
    )..where((s) => s.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<Subject> setSubjectColor(String id, int? color) async {
    final now = _nowMs;

    // Get the subject first
    final subjectQuery = _database.select(_database.subjects)
      ..where((s) => s.id.equals(id));
    final subjectRow = await subjectQuery.getSingleOrNull();

    if (subjectRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    await (_database.update(_database.subjects)..where((s) => s.id.equals(id)))
        .write(SubjectsCompanion(color: Value(color), updatedAt: Value(now)));

    // Re-read the subject to return updated entity
    final row = await (_database.select(
      _database.subjects,
    )..where((s) => s.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<Subject> setSubjectArchived(
    String id, {
    required bool archived,
  }) async {
    final now = _nowMs;

    // Get the subject first
    final subjectQuery = _database.select(_database.subjects)
      ..where((s) => s.id.equals(id));
    final subjectRow = await subjectQuery.getSingleOrNull();

    if (subjectRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    await _database.transaction(() async {
      await (_database.update(
        _database.subjects,
      )..where((s) => s.id.equals(id))).write(
        SubjectsCompanion(isArchived: Value(archived), updatedAt: Value(now)),
      );
    });

    // Re-read the subject to return updated entity
    final row = await (_database.select(
      _database.subjects,
    )..where((s) => s.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<void> deleteSubject(String id) async {
    final subjectQuery = _database.select(_database.subjects)
      ..where((s) => s.id.equals(id));
    final subjectRow = await subjectQuery.getSingleOrNull();

    if (subjectRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    // Count sessions for this subject
    final sessionsForSubject = await (_database.select(
      _database.sessions,
    )..where((s) => s.subjectId.equals(id))).get();

    if (sessionsForSubject.isNotEmpty) {
      throw RepositoryException(
        ValidationCode.eHasSessions,
        'This has study logs. Archive it instead.',
      );
    }

    // Delete the subject
    await (_database.delete(
      _database.subjects,
    )..where((s) => s.id.equals(id))).go();
  }

  @override
  Future<Subject> moveSubject(String id, String newPlanId) async {
    // Get the subject
    final subject = await getSubject(id);
    if (subject == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    // If moving to the same plan, return unchanged
    if (subject.planId == newPlanId) {
      return subject;
    }

    // Check target plan exists and is not archived
    final planQuery = _database.select(_database.plans)
      ..where((p) => p.id.equals(newPlanId));
    final planRow = await planQuery.getSingleOrNull();

    if (planRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    if (planRow.isArchived) {
      throw RepositoryException(
        ValidationCode.ePlanArchived,
        'This plan is archived. Unarchive it first.',
      );
    }

    // Check name conflict in target plan
    final existingSubjects = await (_database.select(
      _database.subjects,
    )..where((s) => s.planId.equals(newPlanId))).get();

    final nameTaken = existingSubjects.any(
      (s) => s.name.toLowerCase() == subject.name.toLowerCase(),
    );

    if (nameTaken) {
      throw RepositoryException(
        ValidationCode.eNameTaken,
        'This name already exists.',
      );
    }

    final now = _nowMs;

    await _database.transaction(() async {
      // Update subject's plan_id
      await (_database.update(
        _database.subjects,
      )..where((s) => s.id.equals(id))).write(
        SubjectsCompanion(planId: Value(newPlanId), updatedAt: Value(now)),
      );

      // Update sessions' plan_id to match
      await (_database.update(
        _database.sessions,
      )..where((s) => s.subjectId.equals(id))).write(
        SessionsCompanion(planId: Value(newPlanId), updatedAt: Value(now)),
      );
    });

    // Re-read the subject to return updated entity
    final row = await (_database.select(
      _database.subjects,
    )..where((s) => s.id.equals(id))).getSingle();
    return _fromRow(row);
  }
}
