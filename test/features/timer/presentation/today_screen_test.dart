import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/theme/app_theme.dart';
import 'package:studymate/core/theme/tokens.dart';
import 'package:studymate/core/widgets/empty_state_copy.dart';
import 'package:studymate/features/plans/domain/plan.dart';
import 'package:studymate/features/plans/domain/repository_exception.dart';
import 'package:studymate/features/recovery/presentation/widgets/pending_session_banner.dart';
import 'package:studymate/features/settings/presentation/settings_providers.dart';
import 'package:studymate/features/timer/data/timer_providers.dart';
import 'package:studymate/features/timer/domain/segment.dart';
import 'package:studymate/features/timer/domain/session.dart';
import 'package:studymate/features/timer/domain/timer_repository.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';
import 'package:studymate/features/timer/presentation/providers/start_selection_provider.dart';
import 'package:studymate/features/timer/presentation/providers/today_providers.dart';
import 'package:studymate/features/timer/presentation/today_screen.dart';

import '../../../helpers/fake_clock.dart';
import '../../../support/tz_zone_rules.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

int at(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;

Future<void> pumpScreen(
  WidgetTester tester, {
  required TimerRepository repo,
  required int dayStartMinutes,
  int? thresholdHours,
  List<Override> overrides = const <Override>[],
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  await db.select(db.plans).get(); // seed default plan

  final clock = FakeClock(at(2026, 11, 12, 8, 0));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
        if (thresholdHours != null)
          unfinishedThresholdHoursProvider.overrideWithValue(thresholdHours),
        timerRepositoryProvider.overrideWithValue(repo),
        ...overrides,
      ],
      child: MaterialApp(
        theme: lightTheme,
        home: Builder(builder: (context) => const TodayScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));

  addTearDown(() async {
    await db.close();
  });
}

/// Unmounts the screen so the drift query streams it watches are cancelled and
/// their zero-duration cleanup timers run before the test framework checks for
/// pending timers (mirrors `unmountApp` in `test/app_test.dart`).
Future<void> unmountScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

/// A session used by the T-24 banner cases.
Session sessionWith({
  required SessionStatus status,
  required int startedAt,
  int? pausedAt,
  int? endedAt,
}) {
  final List<Segment> segments = status == SessionStatus.paused
      ? <Segment>[Segment(id: 'seg1', startAt: startedAt, endAt: pausedAt)]
      : <Segment>[
          Segment(
            id: 'seg1',
            startAt: startedAt,
            endAt: status == SessionStatus.completed ? endedAt : null,
          ),
        ];
  return Session(
    id: 's1',
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: endedAt,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: startedAt,
    updatedAt: endedAt ?? startedAt,
    segments: segments,
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  group('TodayScreen', () {
    testWidgets(
      'idle + no sessions: shows greeting, dash, empty state, Start',
      (WidgetTester tester) async {
        final repo = _MockTimerRepository();
        when(() => repo.watchActiveSession())
            .thenAnswer((_) => Stream<Session?>.value(null));
        when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
            .thenAnswer((_) => Stream.value(const []));
        await pumpScreen(tester, repo: repo, dayStartMinutes: 0);

        expect(find.textContaining('Good morning'), findsOneWidget);
        expect(find.text('0m'), findsOneWidget);
        expect(find.text(EmptyStateCopy.todayIdle), findsOneWidget);
        expect(find.byType(ElevatedButton), findsOneWidget);

        await unmountScreen(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('start rejection shows specific copy, not the generic fallback', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream.value(null));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(
        () => repo.start(planId: 'p1', subjectId: null),
      ).thenAnswer((_) async {
        throw RepositoryException(
          ValidationCode.eSubjectPlanMismatch,
          'repository detail is ignored',
        );
      });

      const Plan plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: true,
        createdAt: 0,
        updatedAt: 0,
      );
      await pumpScreen(
        tester,
        repo: repo,
        dayStartMinutes: 0,
        overrides: <Override>[
          startTargetProvider.overrideWithValue(
            const StartTarget(plan: plan, subject: null),
          ),
        ],
      );

      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('This subject does not belong to the selected plan.'),
        findsOneWidget,
      );
      expect(
        find.text("Couldn't start the session. Try again."),
        findsNothing,
      );

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('loading state shows dash and empty list', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream<Session?>.value(null));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      await pumpScreen(tester, repo: repo, dayStartMinutes: 0);

      expect(find.text('0m'), findsOneWidget);

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('start and active cards swap with the motion tokens', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      final Session session = sessionWith(
        status: SessionStatus.running,
        startedAt: at(2026, 11, 12, 8, 0),
      );
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream<Session?>.value(session));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      await pumpScreen(tester, repo: repo, dayStartMinutes: 0);

      final AnimatedSize animator = tester.widget<AnimatedSize>(
        find.byKey(const Key('today_status_card_animator')),
      );
      expect(animator.duration, kMotionMedium);
      expect(animator.curve, kMotionCurveTransition);
      expect(find.text('Session running'), findsOneWidget);
      expect(find.text('00:00:00'), findsOneWidget);

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fresh RUNNING session shows no pending banner', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      final Session session = sessionWith(
        status: SessionStatus.running,
        startedAt: at(2026, 11, 12, 8, 0),
      );
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream<Session?>.value(session));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      await pumpScreen(tester, repo: repo, dayStartMinutes: 0);

      expect(find.byType(PendingSessionBanner), findsNothing);

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RUNNING session older than the threshold shows the banner', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      final Session session = sessionWith(
        status: SessionStatus.running,
        startedAt: at(2026, 11, 11, 20, 0),
      );
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream<Session?>.value(session));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      await pumpScreen(tester, repo: repo, dayStartMinutes: 0);

      expect(find.byType(PendingSessionBanner), findsOneWidget);
      expect(
        find.text('Unfinished session from Wed 11 Nov, 8:00 PM'),
        findsOneWidget,
      );

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a larger threshold hides the same pending session', (
      WidgetTester tester,
    ) async {
      final repo = _MockTimerRepository();
      final Session session = sessionWith(
        status: SessionStatus.running,
        startedAt: at(2026, 11, 11, 20, 0),
      );
      when(() => repo.watchActiveSession())
          .thenAnswer((_) => Stream<Session?>.value(session));
      when(() => repo.watchCompletedSessionsStartedBetween(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      await pumpScreen(
        tester,
        repo: repo,
        dayStartMinutes: 0,
        thresholdHours: 12,
      );

      expect(find.byType(PendingSessionBanner), findsNothing);

      await unmountScreen(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
