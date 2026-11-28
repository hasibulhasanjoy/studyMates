library;

import 'package:drift/drift.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/id/new_id.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/name_validator.dart';
import 'package:studymates/features/plans/domain/plan_with_subject_count.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';

/// Drift implementation of [PlanRepository].
class DriftPlanRepository implements PlanRepository {
  DriftPlanRepository(AppDatabase database, {int Function()? clock})
    : _database = database,
      _clock = clock ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch);

  final AppDatabase _database;
  final int Function() _clock;

  int get _nowMs => _clock();

  /// Private row-to-entity mapper.
  Plan _fromRow(PlanRow row) => Plan(
    id: row.id,
    name: row.name,
    color: row.color,
    icon: row.icon,
    isArchived: row.isArchived,
    isDefault: row.isDefault,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  /// Maps a joined row (Plan + subject count) to [PlanWithSubjectCount].
  PlanWithSubjectCount _fromJoinedRow(PlanRow planRow, int subjectCount) =>
      PlanWithSubjectCount(plan: _fromRow(planRow), subjectCount: subjectCount);

  @override
  Stream<List<Plan>> watchPlans({bool includeArchived = false}) {
    final query = _database.select(_database.plans);

    // Sort default first, then by name case-insensitively
    query.orderBy([
      (p) => OrderingTerm(expression: p.isDefault, mode: OrderingMode.desc),
      (p) => OrderingTerm(expression: p.name.lower()),
    ]);

    // Hide archived plans unless includeArchived is true
    if (!includeArchived) {
      query.where((plan) => plan.isArchived.equals(false));
    }

    return query.watch().map((rows) => rows.map(_fromRow).toList());
  }

  @override
  Stream<List<PlanWithSubjectCount>> watchPlansWithSubjectCount() {
    // Single LEFT JOIN + GROUP BY query.
    // Returns all plans (including archived) with count of NON-archived subjects.
    // Order: default plan first, then by name case-insensitive.
    final query = _database.selectOnly(_database.plans)
      ..addColumns([
        _database.plans.id,
        _database.plans.name,
        _database.plans.color,
        _database.plans.icon,
        _database.plans.isArchived,
        _database.plans.isDefault,
        _database.plans.createdAt,
        _database.plans.updatedAt,
        // Count non-archived subjects for each plan
        _database.subjects.id.count(),
      ])
      ..join([
        leftOuterJoin(
          _database.subjects,
          _database.subjects.planId.equalsExp(_database.plans.id) &
              _database.subjects.isArchived.equals(false),
        ),
      ])
      ..groupBy([
        _database.plans.id,
        _database.plans.name,
        _database.plans.color,
        _database.plans.icon,
        _database.plans.isArchived,
        _database.plans.isDefault,
        _database.plans.createdAt,
        _database.plans.updatedAt,
      ])
      ..orderBy([
        OrderingTerm(
          expression: _database.plans.isDefault,
          mode: OrderingMode.desc,
        ),
        OrderingTerm(expression: _database.plans.name.lower()),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final planRow = PlanRow(
          id: row.read(_database.plans.id)!,
          name: row.read(_database.plans.name)!,
          color: row.read(_database.plans.color)!,
          icon: row.read(_database.plans.icon)!,
          isArchived: row.read(_database.plans.isArchived)!,
          isDefault: row.read(_database.plans.isDefault)!,
          createdAt: row.read(_database.plans.createdAt)!,
          updatedAt: row.read(_database.plans.updatedAt)!,
        );
        final subjectCount = row.read(_database.subjects.id.count()) ?? 0;
        return _fromJoinedRow(planRow, subjectCount);
      }).toList();
    });
  }

  @override
  Stream<Plan?> watchPlan(String id) {
    final query = _database.select(_database.plans)
      ..where((plan) => plan.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row != null ? _fromRow(row) : null,
    );
  }

  @override
  Future<Plan?> getPlan(String id) async {
    final query = _database.select(_database.plans)
      ..where((plan) => plan.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? _fromRow(row) : null;
  }

  @override
  Future<List<Plan>> listPlans({bool includeArchived = false}) async {
    final query = _database.select(_database.plans);
    query.orderBy([
      (p) => OrderingTerm(expression: p.isDefault, mode: OrderingMode.desc),
      (p) => OrderingTerm(expression: p.name.lower()),
    ]);
    if (!includeArchived) {
      query.where((p) => p.isArchived.equals(false));
    }
    final rows = await query.get();
    return rows.map(_fromRow).toList();
  }

  @override
  Future<Plan> createPlan({
    required String name,
    int? color,
    String? icon,
  }) async {
    // Normalize name
    final normalizedName = NameValidator.normalize(name);

    // Check uniqueness in Dart BEFORE writing, loading candidate names
    // and comparing toLowerCase() of both sides (per spec/prompt instructions).
    final allPlans = await _database.select(_database.plans).get();
    final nameTaken = allPlans.any(
      (p) => p.name.toLowerCase() == normalizedName.toLowerCase(),
    );

    if (nameTaken) {
      throw RepositoryException(
        ValidationCode.eNameTaken,
        'This name already exists.',
      );
    }

    final now = _nowMs;
    final planId = newId();
    final planColor = color ?? 0xFF5B5BD6; // Indigo
    final planIcon = icon ?? 'book';

    await _database
        .into(_database.plans)
        .insert(
          PlansCompanion.insert(
            id: planId,
            name: normalizedName,
            color: planColor,
            icon: planIcon,
            isArchived: const Value(false),
            isDefault: const Value(false),
            createdAt: now,
            updatedAt: now,
          ),
        );

    return _fromRow(
      PlanRow(
        id: planId,
        name: normalizedName,
        color: planColor,
        icon: planIcon,
        isArchived: false,
        isDefault: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<Plan> renamePlan(String id, String name) async {
    final normalizedName = NameValidator.normalize(name);

    // Get target plan first
    final targetPlan = await getPlan(id);
    if (targetPlan == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    // Check uniqueness in Dart excluding self
    final allPlans = await _database.select(_database.plans).get();
    final nameTaken = allPlans.any(
      (p) => p.id != id && p.name.toLowerCase() == normalizedName.toLowerCase(),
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
        _database.plans,
      )..where((p) => p.id.equals(id))).write(
        PlansCompanion(name: Value(normalizedName), updatedAt: Value(now)),
      );
    });

    // Re-read the plan to return updated entity
    final row = await (_database.select(
      _database.plans,
    )..where((p) => p.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<Plan> setPlanColor(String id, int color) async {
    final now = _nowMs;

    // Get the plan first
    final planQuery = _database.select(_database.plans)
      ..where((p) => p.id.equals(id));
    final planRow = await planQuery.getSingleOrNull();

    if (planRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    await _database.transaction(() async {
      await (_database.update(
        _database.plans,
      )..where((p) => p.id.equals(id))).write(
        PlansCompanion(color: Value(color), updatedAt: Value(now)),
      );
    });

    // Re-read the plan to return updated entity
    final row = await (_database.select(
      _database.plans,
    )..where((p) => p.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<Plan> setPlanArchived(String id, {required bool archived}) async {
    final now = _nowMs;

    // Get the plan first
    final planQuery = _database.select(_database.plans)
      ..where((p) => p.id.equals(id));
    final planRow = await planQuery.getSingleOrNull();

    if (planRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    // Check if this is the default plan and we're trying to archive it
    if (planRow.isDefault && archived) {
      throw RepositoryException(
        ValidationCode.eDefaultPlan,
        'The default plan cannot be deleted or archived.',
      );
    }

    await _database.transaction(() async {
      await (_database.update(
        _database.plans,
      )..where((p) => p.id.equals(id))).write(
        PlansCompanion(isArchived: Value(archived), updatedAt: Value(now)),
      );
    });

    // Re-read the plan to return updated entity
    final row = await (_database.select(
      _database.plans,
    )..where((p) => p.id.equals(id))).getSingle();
    return _fromRow(row);
  }

  @override
  Future<void> deletePlan(String id) async {
    // Check if this is the default plan
    final planQuery = _database.select(_database.plans)
      ..where((p) => p.id.equals(id));
    final planRow = await planQuery.getSingleOrNull();

    if (planRow == null) {
      throw RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
    }

    if (planRow.isDefault) {
      throw RepositoryException(
        ValidationCode.eDefaultPlan,
        'The default plan cannot be deleted or archived.',
      );
    }

    // Count all sessions for the plan (including active ones)
    final sessionsForPlan = await (_database.select(
      _database.sessions,
    )..where((s) => s.planId.equals(id))).get();

    if (sessionsForPlan.isNotEmpty) {
      throw RepositoryException(
        ValidationCode.eHasSessions,
        'This has study logs. Archive it instead.',
      );
    }

    // Delete the plan's subjects, then the plan itself - in one transaction
    await _database.transaction(() async {
      // Delete subjects first
      await (_database.delete(
        _database.subjects,
      )..where((s) => s.planId.equals(id))).go();
      // Delete the plan
      await (_database.delete(
        _database.plans,
      )..where((p) => p.id.equals(id))).go();
    });
  }
}
