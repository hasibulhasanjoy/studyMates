/// Shared dataset for the T-33 filter tests (S1-S8, spec FR-LOG-4/FR-DSH-7).
///
/// The plan/subject names and ids are stable so widget, provider and
/// consistency tests can share one story. Times are UTC; day start is 00:00
/// unless a test overrides it.
library;

import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';

import 'session_seed.dart';

/// Id of the archived plan.
const String kOldPlanId = 'plan-old';

/// Id of the BCS plan.
const String kBcsPlanId = 'plan-bcs';

/// Id of the IELTS plan.
const String kIeltsPlanId = 'plan-ielts';

/// Id of the BCS > English subject.
const String kBcsEnglishId = 'subject-bcs-english';

/// Id of the BCS > Math subject.
const String kBcsMathId = 'subject-bcs-math';

/// Id of the IELTS > English subject.
const String kIeltsEnglishId = 'subject-ielts-english';

/// ARGB colour of BCS.
const int kBcsColor = 0xFF5B5BD6;

/// ARGB colour of IELTS.
const int kIeltsColor = 0xFFF2705E;

/// ARGB colour of the archived plan.
const int kOldColor = 0xFF2BB5A0;

/// A UTC instant on the fixture's week (Mon 9 Nov 2026 - Thu 12 Nov 2026).
DateTime fixtureAt(int day, int hour, [int minute = 0]) {
  return DateTime.utc(2026, 11, day, hour, minute);
}

/// A plan with fixture defaults.
Plan fixturePlan({
  required String id,
  required String name,
  int color = kBcsColor,
  bool isArchived = false,
  bool isDefault = false,
}) {
  return Plan(
    id: id,
    name: name,
    color: color,
    icon: 'book',
    isArchived: isArchived,
    isDefault: isDefault,
    createdAt: 0,
    updatedAt: 0,
  );
}

/// A subject with fixture defaults.
Subject fixtureSubject({
  required String id,
  required String planId,
  required String name,
  bool isArchived = false,
}) {
  return Subject(
    id: id,
    planId: planId,
    name: name,
    color: null,
    isArchived: isArchived,
    createdAt: 0,
    updatedAt: 0,
  );
}

/// Every fixture plan, including the archived one, in insertion order.
List<Plan> fixturePlans({String generalPlanId = 'plan-general'}) {
  return <Plan>[
    fixturePlan(
      id: generalPlanId,
      name: 'General',
      isDefault: true,
    ),
    fixturePlan(id: kBcsPlanId, name: 'BCS'),
    fixturePlan(id: kIeltsPlanId, name: 'IELTS', color: kIeltsColor),
    fixturePlan(
      id: kOldPlanId,
      name: 'Old',
      color: kOldColor,
      isArchived: true,
    ),
  ];
}

/// Every fixture subject.
List<Subject> fixtureSubjects() {
  return <Subject>[
    fixtureSubject(
      id: kBcsEnglishId,
      planId: kBcsPlanId,
      name: 'English',
    ),
    fixtureSubject(id: kBcsMathId, planId: kBcsPlanId, name: 'Math'),
    fixtureSubject(
      id: kIeltsEnglishId,
      planId: kIeltsPlanId,
      name: 'English',
    ),
  ];
}

/// Seeds BCS, IELTS (with their subjects) and the archived Old plan.
///
/// The database must already be open (the default General plan is seeded by
/// the migration). Returns the default plan's id so a test can widen a filter
/// to General when it needs to.
Future<String> seedFilterFixture(AppDatabase db) async {
  await seedPlan(db, id: kBcsPlanId, name: 'BCS', color: kBcsColor);
  await seedPlan(db, id: kIeltsPlanId, name: 'IELTS', color: kIeltsColor);
  await seedPlan(db, id: kOldPlanId, name: 'Old', color: kOldColor);
  await (db.update(db.plans)..where((Plans p) => p.id.equals(kOldPlanId)))
      .write(const PlansCompanion(isArchived: Value<bool>(true)));

  await seedSubject(
    db,
    id: kBcsEnglishId,
    planId: kBcsPlanId,
    name: 'English',
  );
  await seedSubject(
    db,
    id: kBcsMathId,
    planId: kBcsPlanId,
    name: 'Math',
  );
  await seedSubject(
    db,
    id: kIeltsEnglishId,
    planId: kIeltsPlanId,
    name: 'English',
  );

  return defaultPlanId(db);
}
