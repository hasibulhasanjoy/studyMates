@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/dashboard/domain/day_detail.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/day_detail_screen.dart';
import 'package:studymates/features/dashboard/presentation/providers/day_detail_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_session_tile.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_subject_bar.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/filter_fixture.dart';
import '../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

int at(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

DaySessionEntry session({
  required String id,
  required String planId,
  required String planName,
  required int planColor,
  String? subjectId,
  String? subjectName,
  int? subjectColor,
  required int startHour,
  required int startMinute,
  required int endHour,
  required int endMinute,
  required int minutes,
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
}) {
  final int start = at(startHour, startMinute);
  final int end = at(endHour, endMinute);
  return DaySessionEntry(
    id: id,
    planId: planId,
    planName: planName,
    planColor: planColor,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: start,
    endedAtMs: end,
    durationMs: Duration(minutes: minutes).inMilliseconds,
    note: null,
    source: source,
    needsReview: needsReview,
    segments: <Segment>[Segment(id: '$id-seg-0', startAt: start, endAt: end)],
    continuesPastDayEnd: false,
  );
}

DayDetail sampleDetail() {
  return DayDetail(
    studyDate: DateOnly(2026, 11, 10),
    total: const Duration(minutes: 100),
    sessionCount: 2,
    sessions: <DaySessionEntry>[
      session(
        id: 's1',
        planId: 'plan-a',
        planName: 'Plan Alpha',
        planColor: 0xFF5B5BD6,
        subjectId: 'math',
        subjectName: 'Math',
        subjectColor: 0xFF00AA00,
        startHour: 8,
        startMinute: 0,
        endHour: 9,
        endMinute: 0,
        minutes: 60,
      ),
      session(
        id: 's2',
        planId: 'plan-b',
        planName: 'Plan Beta',
        planColor: 0xFFF2705E,
        subjectId: 'english',
        subjectName: 'English',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 10,
        minutes: 40,
        source: SessionSource.manual,
        needsReview: true,
      ),
    ],
    barSegments: <DayBarSegment>[
      const DayBarSegment(
        planId: 'plan-a',
        subjectId: 'math',
        label: 'Math',
        planName: 'Plan Alpha',
        planColor: 0xFF5B5BD6,
        subjectColor: 0xFF00AA00,
        total: Duration(minutes: 60),
      ),
      const DayBarSegment(
        planId: 'plan-b',
        subjectId: 'english',
        label: 'English',
        planName: 'Plan Beta',
        planColor: 0xFFF2705E,
        subjectColor: null,
        total: Duration(minutes: 40),
      ),
    ],
  );
}

Future<GoRouter> pumpDay(
  WidgetTester tester, {
  DayDetail? detail,
  String location = '/day/2026-11-10',
  Stream<DayDetail>? stream,
  double textScale = 1,
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final GoRouter router = GoRouter(
    initialLocation: location,
    routes: <RouteBase>[
      GoRoute(
        path: '/day/:date',
        builder: (BuildContext context, GoRouterState state) =>
            DayDetailScreen(date: state.pathParameters['date']!),
      ),
      GoRoute(
        path: '/session/new',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Center(child: Text('Manual add'))),
      ),
      GoRoute(
        path: '/session/:id',
        builder: (BuildContext context, GoRouterState state) {
          final String id = state.pathParameters['id']!;
          return Scaffold(
            appBar: AppBar(title: const Text('Session Detail')),
            body: Center(child: Text('Session id: $id')),
          );
        },
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        todayStudyDayProvider.overrideWithValue(DateOnly(2026, 11, 10)),
        zoneRulesProvider.overrideWithValue(utc),
        filterPlansProvider.overrideWith(
          (Ref ref) => Stream<List<Plan>>.value(fixturePlans()),
        ),
        filterSubjectsProvider.overrideWith(
          (Ref ref) => Stream<List<Subject>>.value(fixtureSubjects()),
        ),
        dayDetailProvider.overrideWith(
          (Ref ref, String key) =>
              stream ?? Stream<DayDetail>.value(detail ?? sampleDetail()),
        ),
      ],
      child: MaterialApp.router(
        theme: lightTheme,
        routerConfig: router,
        builder: (BuildContext context, Widget? child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
      ),
    ),
  );

  await tester.pump();
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 10));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }

  addTearDown(router.dispose);
  return router;
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  testWidgets('shows the date, total, bar and chronological sessions', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester);

    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text('1h 40m'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('Plan Alpha \u203A Math'), findsOneWidget);
    expect(find.text('Plan Beta \u203A English'), findsOneWidget);
    expect(find.text('8:00 AM \u2013 9:00 AM \u00B7 1h 0m'), findsOneWidget);
    expect(find.text('9:30 AM \u2013 10:10 AM \u00B7 40m'), findsOneWidget);
    expect(find.text('MANUAL'), findsOneWidget);
    expect(find.text('NEEDS REVIEW'), findsOneWidget);

    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-plan-a-math')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-plan-b-english')),
      findsOneWidget,
    );

    final Finder first = find.byKey(const ValueKey<String>('day-session-s1'));
    final Finder second = find.byKey(const ValueKey<String>('day-session-s2'));
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy));

    await tester.tap(first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Session id: s1'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('an empty day shows the exact rest-day copy', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester, detail: DayDetail.empty(DateOnly(2026, 11, 10)));

    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text('0m'), findsOneWidget);
    expect(find.text('0 sessions'), findsOneWidget);
    expect(find.text(EmptyStateCopy.dayDetailEmpty), findsOneWidget);
    expect(find.text(EmptyStateCopy.addSession), findsOneWidget);
    expect(find.byType(DaySubjectBar), findsNothing);
    expect(find.byType(DaySessionTile), findsNothing);

    await tester.tap(find.text(EmptyStateCopy.addSession));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Manual add'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('a stream error shows a friendly message', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester, stream: Stream<DayDetail>.error(StateError('boom')));

    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
    expect(find.text(EmptyStateCopy.tryAgain), findsOneWidget);
    expect(find.text('boom'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('shows a spinner while the day loads', (
    WidgetTester tester,
  ) async {
    final StreamController<DayDetail> controller =
        StreamController<DayDetail>();
    addTearDown(controller.close);

    await pumpDay(tester, stream: controller.stream);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(DaySessionTile), findsNothing);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('an invalid date key falls back to today', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester, location: '/day/not-a-date');

    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text('1h 40m'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('lays out at 320 width with large text without overflow', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester, textScale: 1.3, size: const Size(320, 900));

    expect(find.text('Tue, 10 Nov 2026'), findsOneWidget);
    expect(find.text('1h 40m'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('shows no filter label without a Stats filter', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester);

    expect(find.byKey(const Key('day_detail_filter_label')), findsNothing);

    await unmount(tester);
  });

  testWidgets('shows the plan and subject filter label', (
    WidgetTester tester,
  ) async {
    await pumpDay(tester);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(DayDetailScreen)),
    );
    container.read(statsFilterProvider.notifier).selectSubject(kBcsEnglishId);
    await tester.pump();

    expect(find.text('Filtered: BCS \u203A English'), findsOneWidget);
    expect(find.byKey(const Key('day_detail_filter_label')), findsOneWidget);

    container.read(statsFilterProvider.notifier).clearAll();
    await tester.pump();
    expect(find.byKey(const Key('day_detail_filter_label')), findsNothing);

    await unmount(tester);
  });

  testWidgets('shows a plan-only filter label', (WidgetTester tester) async {
    await pumpDay(tester);
    ProviderScope.containerOf(tester.element(find.byType(DayDetailScreen)))
        .read(statsFilterProvider.notifier)
        .selectPlan(kIeltsPlanId);
    await tester.pump();

    expect(find.text('Filtered: IELTS'), findsOneWidget);

    await unmount(tester);
  });
}
