import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../helpers/fake_clock.dart';

void main() {
  test('timerRepositoryProvider returns a working repository', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final clock = FakeClock(1000);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock.call),
      ],
    );
    addTearDown(container.dispose);

    final repo = container.read(timerRepositoryProvider);

    final plan = await (db.select(
      db.plans,
    )..where((p) => p.isDefault.equals(true))).getSingle();

    await db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: 'sub-1',
            planId: plan.id,
            name: 'English',
            createdAt: 0,
            updatedAt: 0,
          ),
        );

    await repo.start(planId: plan.id, subjectId: 'sub-1');
    final active = await repo.watchActiveSession().first;
    expect(active, isNotNull);
    expect(active!.status, SessionStatus.running);
    expect(active.planId, plan.id);
    expect(active.subjectId, 'sub-1');
  });
}
