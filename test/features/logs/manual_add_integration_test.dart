@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/data/drift_log_repository.dart';
import 'package:studymates/features/logs/data/session_edit_repository_impl.dart';
import 'package:studymates/features/logs/domain/log_grouper.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/data/drift_subject_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/db/db_test_utils.dart';
import '../../support/tz_zone_rules.dart';

int utcMs(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch;

void main() {
  late TzZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  late AppDatabase db;
  late Plan plan;
  late Subject subject;

  setUp(() async {
    db = openMemoryDb();
    await db.select(db.plans).get();
    plan = (await DriftPlanRepository(db).listPlans()).single;
    subject = await DriftSubjectRepository(
      db,
    ).createSubject(planId: plan.id, name: 'English');
  });

  tearDown(() async {
    await db.close();
  });

  test('a manual add lands on its 04:00 study day with a manual total',
      () async {
    final int now = utcMs(11, 11, 12, 0);
    final DriftSessionEditRepository edits = DriftSessionEditRepository(
      db,
      () => now,
    );

    final Session created = await edits.createManualSession(
      ManualSessionDraft(
        planId: plan.id,
        subjectId: subject.id,
        startMs: utcMs(11, 11, 1, 30),
        endMs: utcMs(11, 11, 2, 0),
      ),
    );

    expect(created.status, SessionStatus.completed);
    expect(created.source, SessionSource.manual);
    expect(created.needsReview, isFalse);
    expect(created.segments, hasLength(1));

    final page = await DriftLogRepository(
      db,
    ).watchLogPage(limit: 50).first;
    final item = page.items.single;
    expect(item.isManual, isTrue);
    expect(item.countsTowardDayTotal, isTrue);
    expect(item.activeDuration, const Duration(minutes: 30));

    final List<LogDayGroup> groups = LogGrouper.group(
      page.items,
      dayStartMinutes: 240,
      zone: utc,
      hasMore: false,
    );
    expect(groups.single.studyDay, const DateOnly(2026, 11, 10));
    expect(groups.single.total, const Duration(minutes: 30));
  });

  test('a manual add leaves the active session and last-used pair untouched',
      () async {
    final SettingsRepositoryImpl settings = SettingsRepositoryImpl(db);
    final before = await settings.read();
    expect(before.lastPlanId, isNull);
    expect(before.lastSubjectId, isNull);

    final int now = utcMs(11, 11, 12, 0);
    await db.into(db.sessions).insert(
      SessionsCompanion.insert(
        id: 'active',
        planId: plan.id,
        startedAt: now - const Duration(minutes: 10).inMilliseconds,
        status: dbconv.SessionStatus.running,
        source: dbconv.SessionSource.timer,
        createdAt: now - const Duration(minutes: 10).inMilliseconds,
        updatedAt: now - const Duration(minutes: 10).inMilliseconds,
      ),
    );
    await db.into(db.sessionSegments).insert(
      SessionSegmentsCompanion.insert(
        id: 'active-seg',
        sessionId: 'active',
        startAt: now - const Duration(minutes: 10).inMilliseconds,
        createdAt: now - const Duration(minutes: 10).inMilliseconds,
        updatedAt: now - const Duration(minutes: 10).inMilliseconds,
      ),
    );

    final ProviderContainer container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final List<Session?> emissions = <Session?>[];
    final ProviderSubscription<AsyncValue<Session?>> activeSubscription =
        container.listen(
          activeSessionProvider,
          (_, AsyncValue<Session?> next) => emissions.add(next.value),
        );
    addTearDown(activeSubscription.close);
    await pumpEventQueue();
    expect(emissions.last?.id, 'active');

    final DriftSessionEditRepository edits = DriftSessionEditRepository(
      db,
      () => now,
    );
    await edits.createManualSession(
      ManualSessionDraft(
        planId: plan.id,
        subjectId: subject.id,
        startMs: utcMs(11, 11, 9, 0),
        endMs: utcMs(11, 11, 9, 45),
      ),
    );

    await pumpEventQueue();
    final Session? activeAfter = emissions.last;
    expect(activeAfter?.id, 'active');
    expect(activeAfter?.status, SessionStatus.running);
    expect(activeAfter?.endedAt, isNull);
    expect(activeAfter?.segments.single.endAt, isNull);

    final after = await settings.read();
    expect(after.lastPlanId, before.lastPlanId);
    expect(after.lastSubjectId, before.lastSubjectId);
  });
}
