@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/app_loading.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/plans/presentation/widgets/recent_sessions_section.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

StatsSession session({
  required String id,
  required int startMs,
  required List<(int, int)> segments,
}) {
  return StatsSession(
    id: id,
    planId: 'plan-1',
    planName: 'BCS',
    planColor: kSubjectTeal.toARGB32(),
    subjectId: 'subject-1',
    subjectName: 'English',
    subjectColor: null,
    startedAtMs: startMs,
    endedAtMs: segments.last.$2,
    note: null,
    source: SessionSource.timer,
    needsReview: false,
    segments: [
      for (int i = 0; i < segments.length; i++)
        Segment(
          id: '$id-segment-$i',
          startAt: segments[i].$1,
          endAt: segments[i].$2,
        ),
    ],
  );
}

Widget _wrap(Widget child, {Stream<List<StatsSession>>? stream}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      subjectRecentSessionsProvider.overrideWith(
        (ref, id) =>
            stream ?? Stream<List<StatsSession>>.value(const <StatsSession>[]),
      ),
      zoneRulesProvider.overrideWithValue(dhaka),
    ],
    child: MaterialApp(
      theme: lightTheme,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  testWidgets('an empty subject shows the shared empty state', (tester) async {
    await tester.pumpWidget(
      _wrap(const RecentSessionsSection(subjectId: 's1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recent sessions'), findsOneWidget);
    expect(find.text(EmptyStateCopy.subjectNoSessions), findsOneWidget);
  });

  testWidgets('shows AppLoading while the stream has not emitted', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const RecentSessionsSection(subjectId: 's1'),
        stream: const Stream<List<StatsSession>>.empty(),
      ),
    );
    await tester.pump();

    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.text(EmptyStateCopy.subjectNoSessions), findsNothing);
  });

  testWidgets('an error stream shows the shared calm error', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const RecentSessionsSection(subjectId: 's1'),
        stream: Stream<List<StatsSession>>.error(StateError('db exploded')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
    expect(find.text('db exploded'), findsNothing);
  });

  testWidgets('renders newest-first rows with the shared time formatter', (
    tester,
  ) async {
    final StatsSession newer = session(
      id: 'newer',
      startMs: dhakaAt(2026, 11, 11, 8, 0),
      segments: [
        (dhakaAt(2026, 11, 11, 8, 0), dhakaAt(2026, 11, 11, 9, 0)),
        (dhakaAt(2026, 11, 11, 9, 35), dhakaAt(2026, 11, 11, 10, 15)),
      ],
    );
    final StatsSession older = session(
      id: 'older',
      startMs: dhakaAt(2026, 11, 10, 9, 0),
      segments: [(dhakaAt(2026, 11, 10, 9, 0), dhakaAt(2026, 11, 10, 9, 30))],
    );

    await tester.pumpWidget(
      _wrap(
        const RecentSessionsSection(subjectId: 's1'),
        stream: Stream<List<StatsSession>>.value(<StatsSession>[newer, older]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Wed 11 Nov · 8:00 AM – 10:15 AM · 1h 40m'),
      findsOneWidget,
    );
    expect(find.text('Tue 10 Nov · 9:00 AM – 9:30 AM · 30m'), findsOneWidget);
    expect(
      tester
          .getTopLeft(find.text('Wed 11 Nov · 8:00 AM – 10:15 AM · 1h 40m'))
          .dy,
      lessThan(
        tester.getTopLeft(find.text('Tue 10 Nov · 9:00 AM – 9:30 AM · 30m')).dy,
      ),
      reason: 'the newest session is listed first',
    );
    expect(find.text(EmptyStateCopy.subjectNoSessions), findsNothing);
  });
}
