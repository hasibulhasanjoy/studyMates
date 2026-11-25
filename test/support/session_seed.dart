import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';

/// Seed helpers shared by the T-26 tests.

Future<String> defaultPlanId(AppDatabase db) async {
  final PlanRow row = await (db.select(
    db.plans,
  )..where((Plans p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

Future<void> seedPlan(
  AppDatabase db, {
  required String id,
  String name = 'BCS',
  int color = 0xFF5B5BD6,
}) {
  return db
      .into(db.plans)
      .insert(
        PlansCompanion.insert(
          id: id,
          name: name,
          color: color,
          icon: 'book',
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> seedSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  String name = 'English',
  int? color,
}) {
  return db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          color: Value<int?>(color),
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> seedSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  dbconv.SessionSource source = dbconv.SessionSource.timer,
  String? note,
  bool needsReview = false,
  required List<(int, int?)> segments,
  int? segmentUpdatedAt,
  int? updatedAt,
}) async {
  await db.transaction(() async {
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: id,
            planId: planId,
            subjectId: Value<String?>(subjectId),
            startedAt: startedAt,
            endedAt: Value<int?>(endedAt),
            status: status,
            source: source,
            note: Value<String?>(note),
            needsReview: Value<bool>(needsReview),
            createdAt: startedAt,
            updatedAt: updatedAt ?? startedAt,
          ),
        );
    for (int i = 0; i < segments.length; i++) {
      final (int start, int? end) = segments[i];
      await db
          .into(db.sessionSegments)
          .insert(
            SessionSegmentsCompanion.insert(
              id: '$id-seg-$i',
              sessionId: id,
              startAt: start,
              endAt: Value<int?>(end),
              createdAt: start,
              updatedAt: segmentUpdatedAt ?? start,
            ),
          );
    }
  });
}

/// A stable dump of every table an auto-stop may touch.
Future<Map<String, List<String>>> snapshotDatabase(AppDatabase db) async {
  final List<SessionRow> sessions = await db.select(db.sessions).get();
  final List<SegmentRow> segments = await db.select(db.sessionSegments).get();
  final List<SettingRow> settings = await db.select(db.settings).get();
  final List<PlanRow> plans = await db.select(db.plans).get();
  final List<SubjectRow> subjects = await db.select(db.subjects).get();
  return <String, List<String>>{
    'sessions': <String>[
      for (final SessionRow r in sessions)
        '${r.id}|${r.planId}|${r.subjectId}|${r.startedAt}|${r.endedAt}|'
            '${r.status.storedValue}|${r.source.storedValue}|${r.note}|'
            '${r.needsReview}|${r.createdAt}|${r.updatedAt}',
    ]..sort(),
    'segments': <String>[
      for (final SegmentRow r in segments)
        '${r.id}|${r.sessionId}|${r.startAt}|${r.endAt}|'
            '${r.createdAt}|${r.updatedAt}',
    ]..sort(),
    'settings': <String>[
      for (final SettingRow r in settings)
        '${r.key}|${r.value}|${r.createdAt}|${r.updatedAt}',
    ]..sort(),
    'plans': <String>[
      for (final PlanRow r in plans)
        '${r.id}|${r.name}|${r.color}|${r.icon}|${r.isArchived}|'
            '${r.isDefault}|${r.createdAt}|${r.updatedAt}',
    ]..sort(),
    'subjects': <String>[
      for (final SubjectRow r in subjects)
        '${r.id}|${r.planId}|${r.name}|${r.color}|${r.isArchived}|'
            '${r.createdAt}|${r.updatedAt}',
    ]..sort(),
  };
}