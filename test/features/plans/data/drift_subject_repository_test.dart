// T-39: direct in-memory Drift coverage of the subject repository rules
// required by functional spec §17 ("Repositories: uniqueness, delete and
// archive rules"). Controller tests already exercise these through the UI
// layer; this file pins them at the repository boundary.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/data/drift_subject_repository.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  late AppDatabase db;
  late DriftPlanRepository plans;
  late DriftSubjectRepository subjects;
  late int now;

  setUp(() {
    now = 1000000;
    db = AppDatabase(NativeDatabase.memory());
    plans = DriftPlanRepository(db, clock: () => now);
    subjects = DriftSubjectRepository(db, clock: () => now);
  });

  tearDown(() async {
    await db.close();
  });

  Future<ValidationCode> codeOf(Future<Object?> Function() action) async {
    try {
      await action();
    } on RepositoryException catch (e) {
      return e.code;
    } on NameValidationException catch (e) {
      return e.code;
    }
    fail('Expected a RepositoryException or NameValidationException');
  }

  Future<void> insertSession(String id, String planId, String? subjectId) {
    return db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: id,
            planId: planId,
            subjectId: Value(subjectId),
            startedAt: now,
            endedAt: Value(now + 60000),
            status: SessionStatus.completed,
            source: SessionSource.manual,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  group('uniqueness', () {
    test('a case-only duplicate in the same plan is E_NAME_TAKEN', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      await subjects.createSubject(planId: bcs.id, name: 'English');

      expect(
        await codeOf(
          () => subjects.createSubject(planId: bcs.id, name: '  english '),
        ),
        ValidationCode.eNameTaken,
      );
    });

    test('the same name in two plans is allowed', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final ielts = await plans.createPlan(name: 'IELTS');
      await subjects.createSubject(planId: bcs.id, name: 'English');

      final other = await subjects.createSubject(
        planId: ielts.id,
        name: 'English',
      );
      expect(other.planId, ielts.id);
    });

    test('an archived subject still reserves its name', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await subjects.setSubjectArchived(english.id, archived: true);

      expect(
        await codeOf(
          () => subjects.createSubject(planId: bcs.id, name: 'ENGLISH'),
        ),
        ValidationCode.eNameTaken,
      );
    });

    test('rename to a sibling name is rejected; a case change is not', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      await subjects.createSubject(planId: bcs.id, name: 'English');
      final math = await subjects.createSubject(planId: bcs.id, name: 'Math');

      expect(
        await codeOf(() => subjects.renameSubject(math.id, 'english')),
        ValidationCode.eNameTaken,
      );
      final renamed = await subjects.renameSubject(math.id, 'MATH');
      expect(renamed.name, 'MATH');
    });

    test('empty and 41-character names are E_NAME_EMPTY', () async {
      final bcs = await plans.createPlan(name: 'BCS');

      expect(
        await codeOf(() => subjects.createSubject(planId: bcs.id, name: '  ')),
        ValidationCode.eNameEmpty,
      );
      expect(
        await codeOf(
          () => subjects.createSubject(planId: bcs.id, name: 'a' * 41),
        ),
        ValidationCode.eNameEmpty,
      );
      final forty = await subjects.createSubject(
        planId: bcs.id,
        name: 'a' * 40,
      );
      expect(forty.name.length, 40);
    });
  });

  group('archive rules', () {
    test('archived subjects are hidden unless requested', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await subjects.setSubjectArchived(english.id, archived: true);

      expect(await subjects.watchSubjects(bcs.id).first, isEmpty);
      expect(await subjects.watchAllSubjects().first, isEmpty);
      final all = await subjects
          .watchSubjects(bcs.id, includeArchived: true)
          .first;
      expect(all.single.isArchived, isTrue);

      await subjects.setSubjectArchived(english.id, archived: false);
      expect((await subjects.watchSubjects(bcs.id).first).single.id, english.id);
    });

    test('archiving keeps the subject sessions intact', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await insertSession('s1', bcs.id, english.id);

      await subjects.setSubjectArchived(english.id, archived: true);

      final row = await (db.select(
        db.sessions,
      )..where((s) => s.id.equals('s1'))).getSingle();
      expect(row.subjectId, english.id);
    });

    test('a subject cannot be created in an archived plan', () async {
      final old = await plans.createPlan(name: 'Old');
      await plans.setPlanArchived(old.id, archived: true);

      expect(
        await codeOf(() => subjects.createSubject(planId: old.id, name: 'X')),
        ValidationCode.ePlanArchived,
      );
    });
  });

  group('delete rules', () {
    test('a subject without sessions is deleted', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );

      await subjects.deleteSubject(english.id);

      expect(await subjects.getSubject(english.id), isNull);
    });

    test('a subject with a session is E_HAS_SESSIONS and survives', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await insertSession('s1', bcs.id, english.id);

      expect(
        await codeOf(() => subjects.deleteSubject(english.id)),
        ValidationCode.eHasSessions,
      );
      expect(await subjects.getSubject(english.id), isNotNull);
    });

    test('deleting a missing subject is E_NOT_FOUND', () async {
      expect(
        await codeOf(() => subjects.deleteSubject('missing')),
        ValidationCode.eNotFound,
      );
    });
  });

  group('move (FR-SUB-6)', () {
    test('moving updates the subject and its sessions (I7 kept)', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final ielts = await plans.createPlan(name: 'IELTS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await insertSession('s1', bcs.id, english.id);
      await insertSession('s2', bcs.id, null);

      final moved = await subjects.moveSubject(english.id, ielts.id);

      expect(moved.planId, ielts.id);
      final rows = {
        for (final r in await db.select(db.sessions).get()) r.id: r.planId,
      };
      expect(rows['s1'], ielts.id);
      // A no-subject session of the old plan stays where it was.
      expect(rows['s2'], bcs.id);
    });

    test('a name conflict in the target plan moves nothing', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final ielts = await plans.createPlan(name: 'IELTS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await subjects.createSubject(planId: ielts.id, name: 'english');
      await insertSession('s1', bcs.id, english.id);

      expect(
        await codeOf(() => subjects.moveSubject(english.id, ielts.id)),
        ValidationCode.eNameTaken,
      );
      expect((await subjects.getSubject(english.id))!.planId, bcs.id);
      final row = await (db.select(
        db.sessions,
      )..where((s) => s.id.equals('s1'))).getSingle();
      expect(row.planId, bcs.id);
    });

    test('moving into an archived plan is E_PLAN_ARCHIVED', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final old = await plans.createPlan(name: 'Old');
      await plans.setPlanArchived(old.id, archived: true);
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );

      expect(
        await codeOf(() => subjects.moveSubject(english.id, old.id)),
        ValidationCode.ePlanArchived,
      );
    });
  });
}
