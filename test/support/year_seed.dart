import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import 'session_seed.dart';

/// Sessions seeded by [seedYearOfSessions] (spec §16: "a year of data").
const int kYearSessionCount = 2500;

/// Days covered by [seedYearOfSessions], ending on the anchor day.
const int kYearDays = 365;

/// Six plans with three subjects each, as seeded by [seedYearOfSessions].
const List<(String, int)> kYearPlans = <(String, int)>[
  ('BCS', 0xFF5B5BD6),
  ('IELTS', 0xFF2E9E6B),
  ('HSC', 0xFFE0703C),
  ('Admission', 0xFF3C7DE0),
  ('Job prep', 0xFFB04BD6),
  ('Reading', 0xFFD6A24B),
];

/// Seeds [kYearSessionCount] COMPLETED sessions with two segments each
/// (5,000 segments) spread over the [kYearDays] days ending on [anchor].
///
/// Sessions start between 06:00 and 21:00 local time in [zone], last 10-89
/// minutes, and every fifth one has no subject. The data is deterministic
/// (fixed random seed), so the T-27 benchmark and the T-39 performance
/// check measure the same dataset. Returns the first seeded day.
Future<DateOnly> seedYearOfSessions(
  AppDatabase db, {
  required ZoneRules zone,
  required DateOnly anchor,
}) async {
  final DateOnly firstDay = anchor.addDays(-(kYearDays - 1));

  for (int p = 0; p < kYearPlans.length; p++) {
    await seedPlan(
      db,
      id: 'plan-$p',
      name: kYearPlans[p].$1,
      color: kYearPlans[p].$2,
    );
    for (int s = 0; s < 3; s++) {
      await seedSubject(
        db,
        id: 'sub-$p-$s',
        planId: 'plan-$p',
        name: 'Subject $s',
        color: s == 0 ? 0xFF123456 : null,
      );
    }
  }

  final math.Random random = math.Random(27);
  await db.transaction(() async {
    await db.batch((Batch batch) {
      for (int i = 0; i < kYearSessionCount; i++) {
        final DateOnly sessionDay = firstDay.addDays(i % kYearDays);
        final int dayStartMs = zone.fromWallClock(sessionDay, 0);
        final int startMs =
            dayStartMs + (6 * 60 + random.nextInt(15 * 60)) * 60000;
        final int durationMs = (10 + random.nextInt(80)) * 60000;
        final int splitMs =
            (1 + random.nextInt(durationMs ~/ 60000 - 1)) * 60000;
        final int planIndex = i % kYearPlans.length;
        final String? subjectId = i % 5 == 0
            ? null
            : 'sub-$planIndex-${i % 3}';
        final String id = 's-$i';

        batch.insert(
          db.sessions,
          SessionsCompanion.insert(
            id: id,
            planId: 'plan-$planIndex',
            subjectId: Value<String?>(subjectId),
            startedAt: startMs,
            endedAt: Value<int?>(startMs + durationMs),
            status: dbconv.SessionStatus.completed,
            source: dbconv.SessionSource.timer,
            createdAt: startMs,
            updatedAt: startMs,
          ),
        );
        batch.insert(
          db.sessionSegments,
          SessionSegmentsCompanion.insert(
            id: '$id-a',
            sessionId: id,
            startAt: startMs,
            endAt: Value<int?>(startMs + splitMs),
            createdAt: startMs,
            updatedAt: startMs,
          ),
        );
        batch.insert(
          db.sessionSegments,
          SessionSegmentsCompanion.insert(
            id: '$id-b',
            sessionId: id,
            startAt: startMs + splitMs,
            endAt: Value<int?>(startMs + durationMs),
            createdAt: startMs,
            updatedAt: startMs,
          ),
        );
      }
    });
  });
  return firstDay;
}
