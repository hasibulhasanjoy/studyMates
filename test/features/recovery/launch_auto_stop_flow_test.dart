@Timeout(Duration(seconds: 60))
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/logs/presentation/widgets/log_session_row.dart';
import 'package:studymates/features/recovery/presentation/widgets/pending_session_banner.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/main.dart';

import '../../helpers/fake_clock.dart';
import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';
import '../../utils/fake_notification_gateway.dart';

int at(int day, int hour, [int minute = 0]) {
  return DateTime.utc(2026, 11, day, hour, minute).millisecondsSinceEpoch;
}

final class _RecordingGateway extends FakeNotificationGateway {
  final List<String> calls = <String>[];

  @override
  Future<void> show(TimerNotificationPlan plan) async {
    calls.add('show');
    await super.show(plan);
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
    await super.cancel();
  }
}

Future<void> settleApp(WidgetTester tester, {bool Function()? until}) async {
  await tester.pumpAndSettle();
  // Let the real Drift futures finish between frames; `pumpAndSettle` returns
  // as soon as no frame is scheduled, which can be before a database future
  // has resolved.
  for (int i = 0; i < 50; i++) {
    if (until != null && until()) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  testWidgets('a cold start auto-stops an abandoned session silently', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    final String planId = await defaultPlanId(db);
    final SettingsRepositoryImpl settings = SettingsRepositoryImpl(db);
    await settings.setOnboardingDone(true);
    await settings.setAutoStopHours(4);
    await settings.setUnfinishedThresholdHours(8);
    await seedSession(
      db,
      id: 's1',
      planId: planId,
      startedAt: at(10, 20),
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[
        (at(10, 20), at(10, 20, 40)),
        (at(10, 21), null),
      ],
    );

    final FakeClock clock = FakeClock(at(11, 7));
    final _RecordingGateway gateway = _RecordingGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
          notificationGatewayProvider.overrideWithValue(gateway),
        ],
        child: const StudyMatesApp(),
      ),
    );
    await settleApp(tester, until: () => gateway.cancelCount > 0);

    // Silent: no dialog, banner or snackbar, and no pending banner.
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(PendingSessionBanner), findsNothing);
    expect(find.textContaining('Today'), findsWidgets);

    // The session was completed at the open segment start + limit.
    final SessionRow row =
        await (db.select(db.sessions)..where((Sessions r) => r.id.equals('s1')))
            .getSingle();
    expect(row.status, dbconv.SessionStatus.completed);
    expect(row.endedAt, at(11, 1));
    expect(row.needsReview, isTrue);

    // D7: the persistent notification is cancelled, never left stale.
    expect(gateway.cancelCount, greaterThanOrEqualTo(1));
    expect(gateway.calls.last, 'cancel');

    // The Log shows the session with its NEEDS REVIEW badge.
    await tester.tap(find.text('Log'));
    await settleApp(
      tester,
      until: () => find.text(kLogNeedsReviewBadgeLabel).evaluate().isNotEmpty,
    );
    expect(find.text(kLogNeedsReviewBadgeLabel), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await db.close();
  });
}