@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/logs/presentation/session_detail_screen.dart';
import 'package:studymates/features/logs/presentation/widgets/missing_end_banner.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_edit_sheet.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_list_section.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../helpers/fake_clock.dart';

class MockLogRepository extends Mock implements LogRepository {}

class MockSessionEditRepository extends Mock implements SessionEditRepository {}

class MockPlanRepository extends Mock implements PlanRepository {}

class MockSubjectRepository extends Mock implements SubjectRepository {}

int ms(int hour, int minute, {int day = 10}) =>
    DateTime(2026, 11, day, hour, minute).millisecondsSinceEpoch;

LogSessionItem itemFor({
  String id = 's1',
  String? note = 'original',
  SessionStatus status = SessionStatus.completed,
  List<(int, int?)> segments = const <(int, int?)>[(0, 0)],
}) {
  final List<Segment> mapped = <Segment>[
    for (int i = 0; i < segments.length; i++)
      Segment(
        id: '$id-seg-$i',
        startAt: segments[i].$1,
        endAt: segments[i].$2,
      ),
  ];
  return LogSessionItem(
    session: Session(
      id: id,
      planId: 'p1',
      subjectId: 'sub1',
      startedAt: mapped.isEmpty ? ms(8, 0) : mapped.first.startAt,
      endedAt: status == SessionStatus.completed ? ms(10, 0) : null,
      status: status,
      source: SessionSource.timer,
      note: note,
      needsReview: false,
      createdAt: ms(8, 0),
      updatedAt: ms(10, 0),
      segments: mapped,
    ),
    planName: 'General',
    planColorArgb: 0xFF5B5BD6,
    subjectName: 'English',
    subjectColorArgb: 0xFFF2705E,
  );
}

/// The default completed session: 8:00-8:40 and 9:10-10:00.
LogSessionItem defaultItem() => itemFor(
  segments: <(int, int?)>[(ms(8, 0), ms(8, 40)), (ms(9, 10), ms(10, 0))],
);

Plan samplePlan() => const Plan(
  id: 'p1',
  name: 'General',
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: true,
  createdAt: 0,
  updatedAt: 0,
);

Subject sampleSubject() => const Subject(
  id: 'sub1',
  planId: 'p1',
  name: 'English',
  color: 0xFFF2705E,
  isArchived: false,
  createdAt: 0,
  updatedAt: 0,
);

void main() {
  late MockLogRepository logs;
  late MockSessionEditRepository edits;
  late MockPlanRepository plans;
  late MockSubjectRepository subjects;
  late FakeClock clock;

  setUpAll(() {
    registerFallbackValue(
      SessionEditInput(
        sessionId: 'fallback',
        planId: 'fallback',
        subjectId: null,
        note: null,
        segments: <EditedSegment>[],
      ),
    );
  });

  setUp(() {
    logs = MockLogRepository();
    edits = MockSessionEditRepository();
    plans = MockPlanRepository();
    subjects = MockSubjectRepository();
    clock = FakeClock(ms(12, 0));
    when(() => logs.getSession(any())).thenAnswer((_) async => defaultItem());
    when(
      () => edits.findOverlappingSession(
        sessionId: any(named: 'sessionId'),
        startMs: any(named: 'startMs'),
        endMs: any(named: 'endMs'),
        nowMs: any(named: 'nowMs'),
      ),
    ).thenAnswer((_) async => null);
    when(() => plans.watchPlan(any())).thenAnswer(
      (_) => Stream<Plan?>.value(samplePlan()),
    );
    when(() => subjects.watchSubject(any())).thenAnswer(
      (_) => Stream<Subject?>.value(sampleSubject()),
    );
  });

  GoRouter routerFor(String initial) {
    return GoRouter(
      initialLocation: initial,
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            appBar: AppBar(title: const Text('home')),
            body: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () => context.push(AppRoutes.sessionDetailPath('s1')),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/session/:sessionId',
          builder: (BuildContext context, GoRouterState state) =>
              SessionDetailScreen(
                sessionId: state.pathParameters['sessionId'],
              ),
        ),
        GoRoute(
          path: '/end-time/:sessionId',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Text('end-time-screen')),
        ),
      ],
    );
  }

  Future<void> pumpDetail(
    WidgetTester tester, {
    String initial = '/session/s1',
    ThemeData? theme,
    double textScale = 1,
  }) async {
    final GoRouter router = routerFor(initial);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          logRepositoryProvider.overrideWithValue(logs),
          sessionEditRepositoryProvider.overrideWithValue(edits),
          planRepositoryProvider.overrideWithValue(plans),
          subjectRepositoryProvider.overrideWithValue(subjects),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(const DeviceZone()),
          dayStartMinutesProvider.overrideWithValue(4 * 60),
        ],
        child: MaterialApp.router(
          theme: theme ?? lightTheme,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFromHome(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) {
    final TextButton button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, kSessionSaveLabel),
    );
    return button.onPressed != null;
  }

  testWidgets('shows the header, note and collapsed segments', (
    WidgetTester tester,
  ) async {
    await pumpDetail(tester);

    expect(find.text('General › English'), findsOneWidget);
    expect(find.text('Tue 10 Nov · 1h 30m'), findsOneWidget);
    expect(find.text('2 segments · 8:00 – 10:00'), findsOneWidget);
    expect(find.text('8:00 → 8:40 (40m)'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'original',
    );
    expect(find.text(kAddSegmentLabel), findsOneWidget);
    expect(find.byTooltip(kSessionOverflowTooltip), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('expanding opens the rows and the edit sheet', (
    WidgetTester tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.text('2 segments · 8:00 – 10:00'));
    await tester.pumpAndSettle();

    expect(find.text('8:00 → 8:40 (40m)'), findsOneWidget);
    expect(find.text('Paused 30m'), findsOneWidget);

    await tester.tap(find.text('8:00 → 8:40 (40m)'));
    await tester.pumpAndSettle();
    expect(find.byKey(kSegmentStartDateKey), findsOneWidget);
    await tester.tap(find.byKey(kSegmentCancelKey));
    await tester.pumpAndSettle();
    expect(find.byKey(kSegmentStartDateKey), findsNothing);
  });

  testWidgets('Add segment appends a sheet-confirmed segment', (
    WidgetTester tester,
  ) async {
    await pumpDetail(tester);
    await tester.ensureVisible(find.text(kAddSegmentLabel));
    await tester.tap(find.text(kAddSegmentLabel));
    await tester.pumpAndSettle();

    expect(find.byKey(kSegmentEndTimeKey), findsOneWidget);
    await tester.tap(find.byKey(kSegmentDoneKey));
    await tester.pumpAndSettle();

    expect(find.text('3 segments · 8:00 – 10:15'), findsOneWidget);
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('a running session is read-only and links to Set end time', (
    WidgetTester tester,
  ) async {
    when(() => logs.getSession(any())).thenAnswer(
      (_) async => itemFor(
        note: null,
        status: SessionStatus.running,
        segments: <(int, int?)>[(ms(8, 0), null)],
      ),
    );
    await pumpDetail(tester);

    expect(find.text(kRunningMissingEndMessage), findsOneWidget);
    expect(find.text(kSetEndTimeLabel), findsOneWidget);
    expect(find.byTooltip(kSessionOverflowTooltip), findsNothing);
    expect(find.text(kAddSegmentLabel), findsNothing);
    expect(find.byTooltip('Delete segment'), findsNothing);
    expect(saveEnabled(tester), isFalse);

    await tester.tap(find.text(kSetEndTimeLabel));
    await tester.pumpAndSettle();
    expect(find.text('end-time-screen'), findsOneWidget);
  });

  testWidgets('a paused session shows the paused banner', (
    WidgetTester tester,
  ) async {
    when(() => logs.getSession(any())).thenAnswer(
      (_) async => itemFor(
        note: null,
        status: SessionStatus.paused,
        segments: <(int, int?)>[(ms(8, 0), ms(8, 40)), (ms(9, 0), null)],
      ),
    );
    await pumpDetail(tester);
    expect(find.text(kPausedMissingEndMessage), findsOneWidget);
  });

  testWidgets('a missing session shows E_NOT_FOUND and a retry', (
    WidgetTester tester,
  ) async {
    when(() => logs.getSession(any())).thenAnswer((_) async => null);
    await pumpDetail(tester);

    expect(find.text(ValidationCode.eNotFound.template), findsOneWidget);
    expect(find.text(kSessionRetryLabel), findsOneWidget);
    expect(find.byTooltip(kSessionOverflowTooltip), findsNothing);
  });

  testWidgets('a load error retries into the editor', (
    WidgetTester tester,
  ) async {
    when(() => logs.getSession(any())).thenAnswer(
      (_) async => throw StateError('boom'),
    );
    await pumpDetail(tester);
    expect(find.text('Could not open this session. Try again.'), findsOneWidget);

    when(() => logs.getSession(any())).thenAnswer((_) async => defaultItem());
    await tester.tap(find.text(kSessionRetryLabel));
    await tester.pumpAndSettle();
    expect(find.text('General › English'), findsOneWidget);
  });

  testWidgets('editing the note enables Save and pops after saving', (
    WidgetTester tester,
  ) async {
    SessionEditInput? captured;
    when(() => edits.saveEditedSession(any())).thenAnswer((Invocation inv) async {
      captured = inv.positionalArguments.first as SessionEditInput;
      return const EditOutcome(previous: null, current: null);
    });
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);

    await tester.enterText(find.byType(TextField), 'updated notes');
    await tester.pump();
    expect(saveEnabled(tester), isTrue);

    await tester.tap(find.widgetWithText(TextButton, kSessionSaveLabel));
    await tester.pumpAndSettle();

    expect(captured?.sessionId, 's1');
    expect(captured?.note, 'updated notes');
    expect(captured?.segments, hasLength(2));
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('back with unsaved edits asks before discarding', (
    WidgetTester tester,
  ) async {
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);
    await tester.enterText(find.byType(TextField), 'changed');
    await tester.pump();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(kDiscardChangesTitle), findsOneWidget);

    await tester.tap(find.text(kKeepEditingLabel));
    await tester.pumpAndSettle();
    expect(find.text(kDiscardChangesTitle), findsNothing);
    expect(find.text(kSessionScreenTitle), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'changed',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text(kDiscardLabel));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('clean back leaves without a dialog', (
    WidgetTester tester,
  ) async {
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(kDiscardChangesTitle), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('Delete needs confirmation and pops on success', (
    WidgetTester tester,
  ) async {
    when(() => edits.deleteSession('s1')).thenAnswer(
      (_) async => const EditOutcome(previous: null, current: null),
    );
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);

    await tester.tap(find.byTooltip(kSessionOverflowTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kSessionDeleteLabel));
    await tester.pumpAndSettle();
    expect(find.text(kSessionDeleteTitle), findsOneWidget);

    await tester.tap(find.text(kSessionCancelLabel));
    await tester.pumpAndSettle();
    expect(find.text(kSessionDeleteTitle), findsNothing);

    await tester.tap(find.byTooltip(kSessionOverflowTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kSessionDeleteLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kSessionDeleteLabel).last);
    await tester.pumpAndSettle();

    verify(() => edits.deleteSession('s1')).called(1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('an overlap issue blocks Save and shows above the list', (
    WidgetTester tester,
  ) async {
    when(
      () => edits.findOverlappingSession(
        sessionId: any(named: 'sessionId'),
        startMs: any(named: 'startMs'),
        endMs: any(named: 'endMs'),
        nowMs: any(named: 'nowMs'),
      ),
    ).thenAnswer(
      (_) async => OccupiedRange(
        sessionId: 'other',
        startedAt: ms(9, 0),
        endedAt: ms(9, 30),
      ),
    );
    await pumpDetail(tester);
    expect(find.textContaining('This overlaps your session'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'dirty');
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('lays out at 320dp with text scale 1.3', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpDetail(tester, textScale: 1.3);
    await tester.tap(find.text('2 segments · 8:00 – 10:00'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(kAddSegmentLabel), findsOneWidget);
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await pumpDetail(tester, theme: darkTheme);
    expect(find.text('General › English'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
