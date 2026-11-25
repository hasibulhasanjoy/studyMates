import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/router/app_destinations.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/recovery/presentation/widgets/pending_session_banner.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../support/tz_zone_rules.dart';

const String _title = 'Unfinished session from Tue 10 Nov, 8:00 PM';
const PendingSessionInfo _pending = PendingSessionInfo(
  sessionId: 's1',
  startedAtMs: 1794340800000,
);

Widget _stats({
  required PendingSessionInfo? pending,
}) {
  final AppDestination stats = appDestinations.singleWhere(
    (AppDestination destination) => destination.path == AppRoutes.stats,
  );
  return ProviderScope(
    overrides: [
      pendingSessionProvider.overrideWithValue(pending),
      zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
    ],
    child: MaterialApp(
      theme: lightTheme,
      home: Builder(builder: stats.builder),
    ),
  );
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  testWidgets('Stats placeholder shows no banner when nothing is pending', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_stats(pending: null));

    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Placeholder · built in T-28'), findsOneWidget);
    expect(find.byType(PendingSessionBanner), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stats shows the pending banner above the T-28 placeholder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_stats(pending: _pending));

    expect(find.byType(PendingSessionBanner), findsOneWidget);
    expect(find.text(_title), findsOneWidget);
    expect(find.text(kPendingBannerActionLabel), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(PendingSessionBanner)).dy,
      lessThan(
        tester.getTopLeft(find.text('Placeholder · built in T-28')).dy,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
