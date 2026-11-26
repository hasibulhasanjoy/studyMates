@Timeout(Duration(seconds: 20))
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_destinations.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/dashboard/presentation/stats_screen.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/recovery/presentation/widgets/pending_session_banner.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../helpers/fake_clock.dart';
import '../../../support/tz_zone_rules.dart';

const String _title = 'Unfinished session from Tue 10 Nov, 8:00 PM';
const PendingSessionInfo _pending = PendingSessionInfo(
  sessionId: 's1',
  startedAtMs: 1794340800000,
);

Future<void> _pumpStatsDestination(
  WidgetTester tester, {
  required PendingSessionInfo? pending,
}) async {
  final AppDatabase db = AppDatabase(NativeDatabase.memory());
  await db.select(db.plans).get();
  addTearDown(db.close);

  final AppDestination stats = appDestinations.singleWhere(
    (AppDestination destination) => destination.path == AppRoutes.stats,
  );
  final FakeClock clock = FakeClock(
    DateTime.utc(2026, 11, 12, 12).millisecondsSinceEpoch,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        dayStartMinutesProvider.overrideWithValue(0),
        pendingSessionProvider.overrideWithValue(pending),
      ],
      child: MaterialApp(
        theme: lightTheme,
        home: Builder(builder: stats.builder),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  testWidgets('the Stats destination builds the real screen', (
    WidgetTester tester,
  ) async {
    await _pumpStatsDestination(tester, pending: null);

    expect(find.byType(StatsScreen), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.byType(PendingSessionBanner), findsNothing);
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });

  testWidgets('the pending banner sits above the Stats controls', (
    WidgetTester tester,
  ) async {
    await _pumpStatsDestination(tester, pending: _pending);

    expect(find.byType(PendingSessionBanner), findsOneWidget);
    expect(find.text(_title), findsOneWidget);
    expect(find.text(kPendingBannerActionLabel), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(PendingSessionBanner)).dy,
      lessThan(tester.getTopLeft(find.text('Day')).dy),
    );
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });
}
