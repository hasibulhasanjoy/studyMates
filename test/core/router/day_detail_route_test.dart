@Timeout(Duration(seconds: 60))
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/dashboard/domain/day_detail.dart';
import 'package:studymates/features/dashboard/presentation/day_detail_screen.dart';
import 'package:studymates/features/dashboard/presentation/stats_screen.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/main.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../support/onboarding_test_support.dart';
import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';
import '../db/db_test_utils.dart';

late TzZoneRules utc;

int utcMs(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  for (int i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(utc),
        dayStartMinutesProvider.overrideWithValue(0),
        clockProvider.overrideWithValue(
          () => DateTime.utc(2026, 11, 10, 12).millisecondsSinceEpoch,
        ),
      ],
      child: const StudyMatesApp(),
    ),
  );
  addTearDown(() async {
    await unmount(tester);
  });
  await settle(tester);
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  late AppDatabase db;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  setUp(() async {
    db = openMemoryDb();
    await db.select(db.plans).get();
    await markOnboardingDone(db);
    await seedPlan(db, id: 'plan-a', name: 'Plan Alpha');
    await seedSubject(
      db,
      id: 'subject-math',
      planId: 'plan-a',
      name: 'Math',
    );
    await seedSession(
      db,
      id: 's1',
      planId: 'plan-a',
      subjectId: 'subject-math',
      startedAt: utcMs(8, 0),
      endedAt: utcMs(9, 0),
      segments: <(int, int?)>[(utcMs(8, 0), utcMs(9, 0))],
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('the day route opens Day Detail for the key', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, db);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StudyMatesApp)),
    );

    container.read(routerProvider).go(AppRoutes.dayDetailPath('2026-11-10'));
    await settle(tester);

    expect(find.byType(DayDetailScreen), findsOneWidget);
    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text('1h 0m'), findsNWidgets(2));
    expect(find.text('1 session'), findsOneWidget);
    expect(find.text('Plan Alpha \u203A Math'), findsOneWidget);
    expect(
      find.text('8:00 AM \u2013 9:00 AM \u00B7 1h 0m'),
      findsOneWidget,
    );

    await unmount(tester);
  });

  testWidgets('an invalid day key falls back to the current study day', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, db);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StudyMatesApp)),
    );

    container
        .read(routerProvider)
        .go('${AppRoutes.dayDetail}/not-a-date');
    await settle(tester);

    final DateOnly today = container.read(todayStudyDayProvider);
    expect(today, DateOnly(2026, 11, 10));
    expect(find.byType(DayDetailScreen), findsOneWidget);
    expect(find.text(formatDayDetailDate(today)), findsOneWidget);
    expect(find.text('Plan Alpha \u203A Math'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('back from Day Detail returns to Stats', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, db);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StudyMatesApp)),
    );

    container.read(routerProvider).go(AppRoutes.stats);
    await settle(tester);
    expect(find.byType(StatsScreen), findsOneWidget);

    container.read(routerProvider).push(
      AppRoutes.dayDetailPath('2026-11-10'),
    );
    await settle(tester);
    expect(find.byType(DayDetailScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);

    expect(find.byType(StatsScreen), findsOneWidget);
    expect(find.byType(DayDetailScreen), findsNothing);

    await unmount(tester);
  });
}
