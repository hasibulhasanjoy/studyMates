@Timeout(Duration(seconds: 30))
library;

import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/logs/presentation/providers/undo_controller.dart';
import 'package:studymates/features/logs/presentation/segment_field_pickers.dart';
import 'package:studymates/features/logs/presentation/session_detail_screen.dart';
import 'package:studymates/features/logs/presentation/widgets/missing_end_banner.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_edit_sheet.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_list_section.dart';
import 'package:studymates/features/logs/presentation/widgets/session_header_card.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/app_theme_mode.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';

import '../../../helpers/fake_clock.dart';

class MockLogRepository extends Mock implements LogRepository {}

class MockSessionEditRepository extends Mock implements SessionEditRepository {}

class MockPlanRepository extends Mock implements PlanRepository {}

class MockSubjectRepository extends Mock implements SubjectRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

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

SessionSnapshot snapshotValue() {
  return SessionSnapshot(
    id: 's1',
    planId: 'p1',
    subjectId: 'sub1',
    startedAt: ms(8, 0),
    endedAt: ms(10, 0),
    status: SessionStatus.completed,
    source: SessionSource.timer,
    note: 'original',
    needsReview: false,
    createdAt: ms(8, 0),
    updatedAt: ms(10, 0),
    segments: <SegmentSnapshot>[
      SegmentSnapshot(id: 's1-seg-0', startAt: ms(8, 0), endAt: ms(8, 40)),
      SegmentSnapshot(id: 's1-seg-1', startAt: ms(9, 10), endAt: ms(10, 0)),
    ],
  );
}

void main() {
  late MockLogRepository logs;
  late MockSessionEditRepository edits;
  late MockPlanRepository plans;
  late MockSubjectRepository subjects;
  late MockSettingsRepository settings;
  late FakeClock clock;
  late Queue<TimeOfDay> times;

  AppSettings settingsValue({
    String? lastPlanId = 'p1',
    String? lastSubjectId = 'sub1',
  }) => AppSettings(
    dayStartMinutes: 240,
    unfinishedThresholdHours: 12,
    autoStopHours: 0,
    minSessionSeconds: 60,
    lastPlanId: lastPlanId,
    lastSubjectId: lastSubjectId,
    themeMode: AppThemeMode.system,
    keepScreenOn: false,
    onboardingDone: true,
  );

  AppSettings noLastUsed() =>
      settingsValue(lastPlanId: null, lastSubjectId: null);

  setUpAll(() {
    registerFallbackValue(
      const ManualSessionDraft(planId: 'p1', startMs: 0, endMs: 0),
    );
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
    settings = MockSettingsRepository();
    clock = FakeClock(ms(12, 0));
    times = Queue<TimeOfDay>();
    when(() => settings.read()).thenAnswer((_) async => settingsValue());
    when(
      () => settings.watch(),
    ).thenAnswer((_) => Stream<AppSettings>.value(settingsValue()));
    when(
      () => plans.listPlans(),
    ).thenAnswer((_) async => <Plan>[samplePlan()]);
    when(() => plans.getPlan('p1')).thenAnswer((_) async => samplePlan());
    when(
      () => plans.watchPlans(),
    ).thenAnswer((_) => Stream<List<Plan>>.value(<Plan>[samplePlan()]));
    when(
      () => subjects.getSubject('sub1'),
    ).thenAnswer((_) async => sampleSubject());
    when(() => subjects.watchAllSubjects()).thenAnswer(
      (_) => Stream<List<Subject>>.value(<Subject>[sampleSubject()]),
    );
    when(() => logs.getSession(any())).thenAnswer((_) async => defaultItem());
    when(
      () => edits.findOverlappingSession(
        sessionId: any(named: 'sessionId'),
        startMs: any(named: 'startMs'),
        endMs: any(named: 'endMs'),
        nowMs: any(named: 'nowMs'),
      ),
    ).thenAnswer((_) async => null);
    // The detail screen registers a pending Undo after every write (T-23).
    when(() => edits.getSessionSnapshot(any())).thenAnswer((_) async => null);
    when(() => plans.watchPlan(any())).thenAnswer(
      (_) => Stream<Plan?>.value(samplePlan()),
    );
    when(() => subjects.watchSubject(any())).thenAnswer(
      (_) => Stream<Subject?>.value(sampleSubject()),
    );
  });

  GoRouter routerFor(
    String initial, {
    ValueChanged<Object?>? onNewResult,
  }) {
    return GoRouter(
      initialLocation: initial,
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            appBar: AppBar(title: const Text('home')),
            body: Builder(
              builder: (BuildContext context) => Column(
                children: <Widget>[
                  TextButton(
                    onPressed: () =>
                        context.push(AppRoutes.sessionDetailPath('s1')),
                    child: const Text('open'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final Object? result = await context.push<Object?>(
                        AppRoutes.sessionNew,
                      );
                      onNewResult?.call(result);
                    },
                    child: const Text('open-new'),
                  ),
                ],
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.sessionNew,
          builder: (BuildContext context, GoRouterState state) =>
              const SessionDetailScreen(sessionId: null),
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
    ValueChanged<Object?>? onNewResult,
    AppSettings? appSettings,
  }) async {
    final AppSettings snapshot = appSettings ?? settingsValue();
    when(() => settings.read()).thenAnswer((_) async => snapshot);
    final GoRouter router = routerFor(initial, onNewResult: onNewResult);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          logRepositoryProvider.overrideWithValue(logs),
          sessionEditRepositoryProvider.overrideWithValue(edits),
          planRepositoryProvider.overrideWithValue(plans),
          subjectRepositoryProvider.overrideWithValue(subjects),
          settingsRepositoryProvider.overrideWithValue(settings),
          appSettingsProvider.overrideWith(
            (Ref ref) => Stream<AppSettings>.value(snapshot),
          ),
          pickerRecentPairsProvider.overrideWith(
            (Ref ref) =>
                Stream<List<SubjectSelection>>.value(
                  const <SubjectSelection>[],
                ),
          ),
          timeFieldPickerProvider.overrideWithValue(
            (BuildContext context, TimeOfDay initial) async =>
                times.isEmpty ? null : times.removeFirst(),
          ),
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

  Future<void> openNewFromHome(
    WidgetTester tester, {
    ThemeData? theme,
    double textScale = 1,
    ValueChanged<Object?>? onNewResult,
    AppSettings? appSettings,
  }) async {
    await pumpDetail(
      tester,
      initial: '/home',
      theme: theme,
      textScale: textScale,
      onNewResult: onNewResult,
      appSettings: appSettings,
    );
    await tester.tap(find.text('open-new'));
    await tester.pumpAndSettle();
  }

  Session createdSession({String? note}) => Session(
    id: 'new-session',
    planId: 'p1',
    subjectId: 'sub1',
    startedAt: ms(21, 30),
    endedAt: ms(22, 0),
    status: SessionStatus.completed,
    source: SessionSource.manual,
    note: note,
    needsReview: false,
    createdAt: ms(22, 0),
    updatedAt: ms(22, 0),
    segments: <Segment>[
      Segment(id: 'new-seg', startAt: ms(21, 30), endAt: ms(22, 0)),
    ],
  );

  double heightOf(WidgetTester tester, Finder finder) =>
      tester.getSize(finder).height;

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

  testWidgets('a saved edit registers the pre-edit snapshot for Undo', (
    WidgetTester tester,
  ) async {
    final SessionSnapshot before = snapshotValue();
    when(() => edits.getSessionSnapshot('s1')).thenAnswer((_) async => before);
    when(() => edits.saveEditedSession(any())).thenAnswer(
      (_) async => EditOutcome(previous: before, current: before),
    );
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(SessionDetailScreen)),
      listen: false,
    );

    await tester.enterText(find.byType(TextField), 'updated notes');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, kSessionSaveLabel));
    await tester.pumpAndSettle();

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending, isNotNull);
    expect(pending!.kind, UndoKind.edited);
    expect(pending.snapshot, before);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('deleting registers the deleted snapshot for Undo', (
    WidgetTester tester,
  ) async {
    final SessionSnapshot before = snapshotValue();
    when(() => edits.getSessionSnapshot('s1')).thenAnswer((_) async => before);
    when(() => edits.deleteSession('s1')).thenAnswer(
      (_) async => EditOutcome(previous: before),
    );
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(SessionDetailScreen)),
      listen: false,
    );

    await tester.tap(find.byTooltip(kSessionOverflowTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kSessionDeleteLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kSessionDeleteLabel).last);
    await tester.pumpAndSettle();

    final PendingUndo? pending = container.read(undoControllerProvider);
    expect(pending, isNotNull);
    expect(pending!.kind, UndoKind.deleted);
    expect(pending.snapshot, before);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a rejected save leaves no pending Undo', (
    WidgetTester tester,
  ) async {
    when(() => edits.getSessionSnapshot('s1'))
        .thenAnswer((_) async => snapshotValue());
    when(() => edits.saveEditedSession(any())).thenAnswer(
      (_) async => throw const SessionEditException(ValidationCode.eFuture),
    );
    await pumpDetail(tester, initial: '/home');
    await openFromHome(tester);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(SessionDetailScreen)),
      listen: false,
    );

    await tester.enterText(find.byType(TextField), 'updated notes');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, kSessionSaveLabel));
    await tester.pumpAndSettle();

    expect(container.read(undoControllerProvider), isNull);
    expect(find.byType(SessionDetailScreen), findsOneWidget);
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

  group('manual add session (T-22)', () {
    testWidgets('opens with one segment and no segment actions', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);

      expect(find.text(kAddSessionTitle), findsOneWidget);
      expect(find.text('General › English'), findsOneWidget);
      expect(find.text('Tue 10 Nov · 30m'), findsOneWidget);
      expect(find.text('11:30 → 12:00 (30m)'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
      expect(find.text(kAddSegmentLabel), findsNothing);
      expect(find.text(kLastSegmentHelper), findsNothing);
      expect(find.byTooltip(kSessionOverflowTooltip), findsNothing);
      expect(saveEnabled(tester), isTrue);
    });

    testWidgets('editing the segment updates the row and the header', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);
      await tester.tap(find.text('11:30 → 12:00 (30m)'));
      await tester.pumpAndSettle();

      times.add(const TimeOfDay(hour: 11, minute: 45));
      await tester.tap(find.byKey(kSegmentEndTimeKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(kSegmentDoneKey));
      await tester.pumpAndSettle();

      expect(find.text('11:30 → 11:45 (15m)'), findsOneWidget);
      expect(find.text('Tue 10 Nov · 15m'), findsOneWidget);
      expect(saveEnabled(tester), isTrue);
    });

    testWidgets('picking No subject updates the header', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);
      await tester.tap(find.byType(SessionHeaderCard));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('picker_no_subject_row_p1')));
      await tester.pumpAndSettle();

      expect(find.text('General › No subject'), findsOneWidget);
      expect(saveEnabled(tester), isTrue);
    });

    testWidgets('picking a subject updates the header', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester, appSettings: noLastUsed());
      expect(find.text('General › No subject'), findsOneWidget);

      await tester.tap(find.byType(SessionHeaderCard));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker_subject_row_sub1')));
      await tester.pumpAndSettle();

      expect(find.text('General › English'), findsOneWidget);
    });

    testWidgets('a future segment shows E_FUTURE and blocks Save', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);
      await tester.tap(find.text('11:30 → 12:00 (30m)'));
      await tester.pumpAndSettle();

      times
        ..add(const TimeOfDay(hour: 13, minute: 0))
        ..add(const TimeOfDay(hour: 13, minute: 30));
      await tester.tap(find.byKey(kSegmentStartTimeKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(kSegmentEndTimeKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(kSegmentDoneKey));
      await tester.pumpAndSettle();

      expect(find.text(ValidationCode.eFuture.template), findsOneWidget);
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('Save writes one manual session and pops with true', (
      WidgetTester tester,
    ) async {
      ManualSessionDraft? captured;
      when(() => edits.createManualSession(any())).thenAnswer((
        Invocation inv,
      ) async {
        captured = inv.positionalArguments.first as ManualSessionDraft;
        return createdSession(note: 'বাংলা নোট');
      });
      Object? result;
      await openNewFromHome(
        tester,
        onNewResult: (Object? value) => result = value,
      );

      await tester.enterText(find.byType(TextField), 'বাংলা নোট');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, kSessionSaveLabel));
      await tester.pumpAndSettle();

      expect(captured?.planId, 'p1');
      expect(captured?.subjectId, 'sub1');
      expect(captured?.startMs, ms(11, 30));
      expect(captured?.endMs, ms(12, 0));
      expect(captured?.note, 'বাংলা নোট');
      verify(() => edits.createManualSession(any())).called(1);
      expect(result, isTrue);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('double tapping Save writes only once', (
      WidgetTester tester,
    ) async {
      when(
        () => edits.createManualSession(any()),
      ).thenAnswer((_) async => createdSession());
      await openNewFromHome(tester);

      final Finder save = find.widgetWithText(TextButton, kSessionSaveLabel);
      await tester.tap(save);
      await tester.tap(save, warnIfMissed: false);
      await tester.pumpAndSettle();

      verify(() => edits.createManualSession(any())).called(1);
    });

    testWidgets('an overlap rejection shows the spec message and stays', (
      WidgetTester tester,
    ) async {
      when(() => edits.createManualSession(any())).thenAnswer(
        (_) async => throw SessionEditException(
          ValidationCode.eOverlap,
          conflict: OccupiedRange(
            sessionId: 'other',
            startedAt: ms(9, 0),
            endedAt: ms(9, 30),
          ),
        ),
      );
      await openNewFromHome(tester);
      await tester.tap(find.widgetWithText(TextButton, kSessionSaveLabel));
      await tester.pumpAndSettle();

      expect(find.text(kAddSessionTitle), findsOneWidget);
      expect(
        find.text(
          'This overlaps your session on Tue 10 Nov, 9:00 AM-9:30 AM.',
        ),
        findsOneWidget,
      );
      expect(saveEnabled(tester), isFalse);
      verify(() => edits.createManualSession(any())).called(1);
    });

    testWidgets('Save and the header meet the 48dp touch target', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);

      expect(
        heightOf(
          tester,
          find.widgetWithText(TextButton, kSessionSaveLabel),
        ),
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      expect(
        heightOf(tester, find.byType(SessionHeaderCard)),
        greaterThanOrEqualTo(kMinTouchTarget),
      );
    });

    testWidgets('back leaves without a discard dialog', (
      WidgetTester tester,
    ) async {
      await openNewFromHome(tester);
      await tester.enterText(find.byType(TextField), 'draft note');
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text(kDiscardChangesTitle), findsNothing);
      expect(find.text('open'), findsOneWidget);
      verifyNever(() => edits.createManualSession(any()));
    });

    testWidgets('lays out at 320dp with text scale 1.3 in the dark theme', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await openNewFromHome(
        tester,
        theme: darkTheme,
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text(kAddSessionTitle), findsOneWidget);
      expect(find.text(kAddSegmentLabel), findsNothing);
      expect(saveEnabled(tester), isTrue);
    });
  });
}
