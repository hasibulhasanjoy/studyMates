@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_session_tile.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_timeline.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_day_view.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_summary_cards.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

PlanBreakdown planFixture() {
  return PlanBreakdown(
    row: const BreakdownRow(
      id: 'a',
      name: 'Plan One',
      colorValue: 0xFF5B5BD6,
      duration: Duration(minutes: 90),
      fraction: 1,
      percent: 100,
      isNoSubject: false,
    ),
    subjects: const <BreakdownRow>[
      BreakdownRow(
        id: 'a-math',
        name: 'Math',
        colorValue: 0xFF2BB5A0,
        duration: Duration(minutes: 90),
        fraction: 1,
        percent: 100,
        isNoSubject: false,
      ),
    ],
  );
}

DaySessionEntry daySession({
  required String id,
  required String planName,
  String? subjectName,
  int startHour = 0,
  int minutes = 60,
  SessionSource source = SessionSource.timer,
}) {
  final int start = DateTime.utc(
    2026,
    11,
    10,
    startHour,
  ).millisecondsSinceEpoch;
  final int end = start + Duration(minutes: minutes).inMilliseconds;
  return DaySessionEntry(
    id: id,
    planId: 'plan-$id',
    planName: planName,
    planColor: 0xFF5B5BD6,
    subjectId: subjectName == null ? null : 'subject-$id',
    subjectName: subjectName,
    subjectColor: null,
    startedAtMs: start,
    endedAtMs: end,
    durationMs: Duration(minutes: minutes).inMilliseconds,
    note: null,
    source: source,
    needsReview: false,
    segments: <Segment>[Segment(id: '$id-seg-0', startAt: start, endAt: end)],
    continuesPastDayEnd: false,
  );
}

Widget harness({
  double width = 800,
  List<DaySessionEntry> sessions = const <DaySessionEntry>[],
  ZoneRules? zone,
  DateOnly? studyDate,
  int? dayStartMinutes,
  ValueChanged<DaySessionEntry>? onSessionTap,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: lightTheme,
    builder: (BuildContext context, Widget? child) {
      final MediaQueryData media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      );
    },
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kScreenPaddingH),
            child: StatsDayView(
              summary: const DaySummary(
                total: Duration(hours: 1, minutes: 30),
                sessionCount: 2,
              ),
              plans: <PlanBreakdown>[planFixture()],
              sessions: sessions,
              zone: zone,
              studyDate: studyDate,
              dayStartMinutes: dayStartMinutes,
              onSessionTap: onSessionTap,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  testWidgets('shows the day summary and breakdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('1h 30m'), findsNWidgets(2));
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Plan One'), findsOneWidget);
    expect(find.text('Sessions'), findsNothing);
  });

  testWidgets('the breakdown drills into subjects', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());

    await tester.tap(find.text('Plan One'));
    await tester.pump();
    expect(find.text('Math'), findsOneWidget);
  });

  testWidgets('lays out without overflow at a narrow width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(width: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('Plan One'), findsOneWidget);
  });

  testWidgets('shows sessions after the breakdown and opens a row', (
    WidgetTester tester,
  ) async {
    DaySessionEntry? tapped;
    final List<DaySessionEntry> sessions = <DaySessionEntry>[
      daySession(id: 's1', planName: 'Plan Alpha', subjectName: 'Math'),
      daySession(
        id: 's2',
        planName: 'Plan Beta',
        startHour: 9,
        minutes: 30,
        source: SessionSource.manual,
      ),
    ];

    await tester.pumpWidget(
      harness(
        sessions: sessions,
        zone: utc,
        onSessionTap: (DaySessionEntry item) => tapped = item,
      ),
    );

    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Plan Alpha \u203A Math'), findsOneWidget);
    expect(find.text('Plan Beta'), findsOneWidget);
    expect(find.text('12:00 AM \u2013 1:00 AM \u00B7 1h 0m'), findsOneWidget);
    expect(find.text('MANUAL'), findsOneWidget);

    final double breakdownY = tester.getTopLeft(find.text('Breakdown')).dy;
    final double sessionsY = tester.getTopLeft(find.text('Sessions')).dy;
    expect(breakdownY, lessThan(sessionsY));

    final Finder row = find.byKey(const ValueKey<String>('day-session-s1'));
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    expect(tapped?.id, 's1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides sessions when no zone is supplied', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        sessions: <DaySessionEntry>[
          daySession(id: 's1', planName: 'Plan Alpha'),
        ],
      ),
    );

    expect(find.text('Sessions'), findsNothing);
    expect(find.byType(DaySessionTile), findsNothing);
  });

  testWidgets('sessions fit a 320 screen with large text', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        width: 320,
        textScale: 1.3,
        sessions: <DaySessionEntry>[
          daySession(
            id: 's1',
            planName: 'An Extremely Long Plan Name That Needs Ellipsis',
            subjectName: 'An Extremely Long Subject Name As Well',
          ),
        ],
        zone: utc,
        studyDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 0,
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Sessions'), findsOneWidget);
    expect(find.byType(DayTimelineView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('puts the timeline between the total and the breakdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        sessions: <DaySessionEntry>[
          daySession(id: 's1', planName: 'Plan Alpha'),
          daySession(
            id: 's2',
            planName: 'Plan Beta',
            startHour: 9,
            minutes: 30,
          ),
        ],
        zone: utc,
        studyDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 0,
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(DayTimelineView), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('timeline-block-s1-seg-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('timeline-block-s2-seg-0')),
      findsOneWidget,
    );
    final double totalY = tester.getTopLeft(find.byType(StatsSummaryCards)).dy;
    final double timelineY = tester.getTopLeft(find.byType(DayTimelineView)).dy;
    final double breakdownY = tester.getTopLeft(find.text('Breakdown')).dy;
    expect(timelineY, greaterThan(totalY));
    expect(timelineY, lessThan(breakdownY));
    expect(find.text('continues past day end'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the timeline when the day has no sessions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        zone: utc,
        studyDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 0,
      ),
    );

    expect(find.byType(DayTimelineView), findsNothing);
    expect(find.text('continues past day end'), findsNothing);
  });

  testWidgets('marks a session that runs past the day end', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        sessions: <DaySessionEntry>[
          daySession(
            id: 'late',
            planName: 'Plan Late',
            startHour: 23,
            minutes: 120,
          ),
        ],
        zone: utc,
        studyDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 0,
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('continues past day end'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('timeline-continues-marker')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
