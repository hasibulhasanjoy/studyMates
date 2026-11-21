import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';

/// Inserts a plan row directly (no repository, to keep the test focused).
Future<void> insertPlan(
  AppDatabase db, {
  required String id,
  required String name,
}) async {
  await db
      .into(db.plans)
      .insert(
        PlansCompanion.insert(
          id: id,
          name: name,
          color: 0xFF5B5BD6,
          icon: 'book',
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> insertSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
}) async {
  await db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> insertSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  dbconv.SessionSource source = dbconv.SessionSource.timer,
}) async {
  await db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          id: id,
          planId: planId,
          subjectId: Value(subjectId),
          startedAt: startedAt,
          endedAt: Value(endedAt),
          status: status,
          source: source,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

void main() {
  group('T-13: DriftTimerRepository.watchRecentSelections', () {
    late AppDatabase db;
    late DriftTimerRepository repo;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      repo = DriftTimerRepository(db, SettingsRepositoryImpl(db), systemClock);
      // Force the lazy open so the seed migration creates the default plan.
      await db.select(db.plans).get();
    });

    tearDown(() async {
      await db.close();
    });

    test('an empty sessions table yields an empty list', () async {
      expect(await repo.watchRecentSelections().first, isEmpty);
    });

    test(
      'two sessions of the same pair produce a single distinct entry',
      () async {
        await insertPlan(db, id: 'bcs', name: 'BCS');
        await insertSubject(db, id: 'eng', planId: 'bcs', name: 'English');

        await insertSession(
          db,
          id: 's1',
          planId: 'bcs',
          subjectId: 'eng',
          startedAt: 100,
          endedAt: 150,
        );
        await insertSession(
          db,
          id: 's2',
          planId: 'bcs',
          subjectId: 'eng',
          startedAt: 200,
          endedAt: 250,
        );

        expect(await repo.watchRecentSelections().first, [
          const SubjectSelection(planId: 'bcs', subjectId: 'eng'),
        ]);
      },
    );

    test('pairs are ordered by most recent started_at first', () async {
      await insertPlan(db, id: 'bcs', name: 'BCS');
      await insertPlan(db, id: 'ielts', name: 'IELTS');
      await insertSubject(db, id: 'b-eng', planId: 'bcs', name: 'English');
      await insertSubject(db, id: 'i-eng', planId: 'ielts', name: 'English');

      await insertSession(
        db,
        id: 's1',
        planId: 'bcs',
        subjectId: 'b-eng',
        startedAt: 100,
      );
      await insertSession(
        db,
        id: 's2',
        planId: 'ielts',
        subjectId: 'i-eng',
        startedAt: 200,
      );

      expect(await repo.watchRecentSelections().first, [
        const SubjectSelection(planId: 'ielts', subjectId: 'i-eng'),
        const SubjectSelection(planId: 'bcs', subjectId: 'b-eng'),
      ]);
    });

    test(
      'a null subject is a separate entry from a subject of the same plan',
      () async {
        await insertPlan(db, id: 'bcs', name: 'BCS');
        await insertSubject(db, id: 'eng', planId: 'bcs', name: 'English');

        await insertSession(
          db,
          id: 's1',
          planId: 'bcs',
          subjectId: 'eng',
          startedAt: 100,
        );
        await insertSession(db, id: 's2', planId: 'bcs', startedAt: 200);

        expect(await repo.watchRecentSelections().first, [
          const SubjectSelection(planId: 'bcs'),
          const SubjectSelection(planId: 'bcs', subjectId: 'eng'),
        ]);
      },
    );

    test('the limit is respected', () async {
      await insertPlan(db, id: 'p', name: 'P');
      await insertSubject(db, id: 'a', planId: 'p', name: 'A');
      await insertSubject(db, id: 'b', planId: 'p', name: 'B');
      await insertSubject(db, id: 'c', planId: 'p', name: 'C');

      await insertSession(
        db,
        id: 's1',
        planId: 'p',
        subjectId: 'a',
        startedAt: 100,
      );
      await insertSession(
        db,
        id: 's2',
        planId: 'p',
        subjectId: 'b',
        startedAt: 200,
      );
      await insertSession(
        db,
        id: 's3',
        planId: 'p',
        subjectId: 'c',
        startedAt: 300,
      );

      expect(await repo.watchRecentSelections(limit: 2).first, [
        const SubjectSelection(planId: 'p', subjectId: 'c'),
        const SubjectSelection(planId: 'p', subjectId: 'b'),
      ]);
    });

    test('active, completed and manual sessions all contribute', () async {
      await insertPlan(db, id: 'bcs', name: 'BCS');
      await insertSubject(db, id: 'eng', planId: 'bcs', name: 'English');
      await insertSubject(db, id: 'dsa', planId: 'bcs', name: 'DSA');

      await insertSession(
        db,
        id: 'running',
        planId: 'bcs',
        subjectId: 'eng',
        startedAt: 100,
        status: dbconv.SessionStatus.running,
      );
      await insertSession(
        db,
        id: 'completed',
        planId: 'bcs',
        subjectId: 'dsa',
        startedAt: 200,
        endedAt: 250,
        status: dbconv.SessionStatus.completed,
      );
      await insertSession(
        db,
        id: 'manual',
        planId: 'bcs',
        startedAt: 300,
        endedAt: 350,
        status: dbconv.SessionStatus.completed,
        source: dbconv.SessionSource.manual,
      );

      expect(await repo.watchRecentSelections().first, [
        const SubjectSelection(planId: 'bcs'),
        const SubjectSelection(planId: 'bcs', subjectId: 'dsa'),
        const SubjectSelection(planId: 'bcs', subjectId: 'eng'),
      ]);
    });

    test(
      'the stream emits a new list after another session is inserted',
      () async {
        await insertPlan(db, id: 'bcs', name: 'BCS');
        await insertSubject(db, id: 'eng', planId: 'bcs', name: 'English');

        await insertSession(
          db,
          id: 's1',
          planId: 'bcs',
          subjectId: 'eng',
          startedAt: 100,
        );

        final emissions = <List<SubjectSelection>>[];
        final sub = repo.watchRecentSelections().listen(emissions.add);
        await pumpEventQueue();
        expect(emissions.last, hasLength(1));

        await insertSession(db, id: 's2', planId: 'bcs', startedAt: 200);
        await pumpEventQueue();

        expect(emissions.last, [
          const SubjectSelection(planId: 'bcs'),
          const SubjectSelection(planId: 'bcs', subjectId: 'eng'),
        ]);
        await sub.cancel();
      },
    );
  });
}
