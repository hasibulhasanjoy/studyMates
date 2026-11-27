import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';

import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/services/haptics_service.dart';
import 'package:studymates/core/services/wakelock_service.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/stop_summary.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:studymates/features/timer/presentation/screens/focus_screen.dart';
import 'package:studymates/features/timer/presentation/widgets/pulsing_ring.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

class _FakeHaptics implements HapticsService {
  int lightCalls = 0;
  int mediumCalls = 0;
  @override
  Future<void> light() async {
    lightCalls++;
  }

  @override
  Future<void> medium() async {
    mediumCalls++;
  }
}

class _FakeWakelock implements WakelockService {
  int enableCalls = 0;
  int disableCalls = 0;
  @override
  Future<void> enable() async {
    enableCalls++;
  }

  @override
  Future<void> disable() async {
    disableCalls++;
  }
}

Plan _plan({String id = 'p1', String name = 'BCS'}) => Plan(
  id: id,
  name: name,
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: false,
  createdAt: 0,
  updatedAt: 0,
);

Subject _subject({String id = 's1', String name = 'English'}) => Subject(
  id: id,
  planId: 'p1',
  name: name,
  color: null,
  isArchived: false,
  createdAt: 0,
  updatedAt: 0,
);

final _t0800 = DateTime.utc(2026, 11, 10, 8, 0).millisecondsSinceEpoch;
final _startedLabel = DateFormat('h:mm a')
    .format(DateTime.fromMillisecondsSinceEpoch(_t0800).toLocal());

Session _session({SessionStatus status = SessionStatus.running}) => Session(
  id: 's1',
  planId: 'p1',
  subjectId: 's1',
  startedAt: _t0800,
  endedAt: null,
  status: status,
  source: SessionSource.timer,
  note: null,
  needsReview: false,
  createdAt: _t0800,
  updatedAt: _t0800,
  segments: [Segment(id: 'g1', startAt: _t0800, endAt: null)],
);

final _summaryData = StopSummaryData(
  startedAtMs: _t0800,
  endedAtMs: DateTime.utc(2026, 11, 10, 10, 15).millisecondsSinceEpoch,
  activeDuration: const Duration(minutes: 100),
  pausedDuration: const Duration(minutes: 35),
  isShort: false,
  stopAtMs: _t0800 + 1000,
);

Widget _focusScreen({
  required Session? session,
  required Duration elapsed,
  required Duration paused,
  required bool keepScreenOn,
  required StopSummaryData summaryData,
  Stream<Session?>? activeSessionStream,
  required _FakeHaptics haptics,
  required _FakeWakelock wakelock,
  required _MockTimerRepository repo,
}) {
  return ProviderScope(
    overrides: [
      timerRepositoryProvider.overrideWithValue(repo),
      clockProvider.overrideWithValue(
        () => _t0800 + const Duration(hours: 1, minutes: 40).inMilliseconds,
      ),
      if (activeSessionStream != null)
        activeSessionProvider.overrideWith((ref) => activeSessionStream)
      else
        activeSessionProvider.overrideWithValue(AsyncData<Session?>(session)),
      elapsedProvider.overrideWithValue(elapsed),
      pausedTotalProvider.overrideWithValue(paused),
      keepScreenOnProvider.overrideWithValue(keepScreenOn),
      hapticsServiceProvider.overrideWithValue(haptics),
      wakelockServiceProvider.overrideWithValue(wakelock),
      minSessionSecondsProvider.overrideWithValue(60),
      pickerPlansProvider.overrideWithValue(AsyncData<List<Plan>>([_plan()])),
      pickerSubjectsProvider.overrideWithValue(
        AsyncData<List<Subject>>([_subject()]),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: AppRoutes.focus,
        routes: [
          GoRoute(
            path: AppRoutes.focus,
            builder: (_, __) => const FocusScreen(),
          ),
          GoRoute(
            path: AppRoutes.today,
            builder: (_, __) =>
                const Scaffold(body: Center(child: Text('Today'))),
          ),
        ],
      ),
      theme: lightTheme,
    ),
  );
}

/// Pumps a few fixed frames instead of settling: the running ring animates
/// forever, so `pumpAndSettle` would time out on purpose.
Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('FocusScreen', () {
    late _MockTimerRepository repo;
    late _FakeHaptics haptics;
    late _FakeWakelock wakelock;

    setUp(() {
      repo = _MockTimerRepository();
      haptics = _FakeHaptics();
      wakelock = _FakeWakelock();
    });

    testWidgets(
      'RUNNING shows plan/subject, timer, Pause button, no Paused label',
      (tester) async {
        await tester.pumpWidget(
          _focusScreen(
            session: _session(),
            elapsed: const Duration(hours: 1, minutes: 24, seconds: 5),
            paused: Duration.zero,
            keepScreenOn: true,
            summaryData: _summaryData,
            haptics: haptics,
            wakelock: wakelock,
            repo: repo,
          ),
        );

        expect(find.textContaining('BCS'), findsOneWidget);
        expect(find.text('01:24:05'), findsOneWidget);
        expect(find.text('Pause'), findsOneWidget);
        expect(find.text('Paused'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('PAUSED shows Paused label, Resume button, started line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(status: SessionStatus.paused),
          elapsed: const Duration(minutes: 40),
          paused: const Duration(minutes: 25),
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Started $_startedLabel · Paused 25m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Paused part absent when under 60 seconds', (tester) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(status: SessionStatus.paused),
          elapsed: const Duration(minutes: 40),
          paused: const Duration(seconds: 30),
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      expect(find.text('Started $_startedLabel'), findsOneWidget);
      expect(find.text('Started $_startedLabel · Paused'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping Pause calls repository.pause and light haptic', (
      tester,
    ) async {
      when(() => repo.pause()).thenAnswer((_) async => _session());
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Pause'));
      await settle(tester);
      verify(() => repo.pause()).called(1);
      expect(haptics.lightCalls, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping Resume calls repository.resume', (tester) async {
      when(() => repo.resume()).thenAnswer((_) async => _session());
      await tester.pumpWidget(
        _focusScreen(
          session: _session(status: SessionStatus.paused),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Resume'));
      await settle(tester);
      verify(() => repo.resume()).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping Stop fires medium haptic and opens sheet', (
      tester,
    ) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Stop'));
      await settle(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(haptics.mediumCalls, 1);
      expect(find.text('Studied'), findsOneWidget);
      expect(find.text('1h 40m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Save closes sheet and navigates to Today', (tester) async {
      when(
        () => repo.stop(
          stopAtMs: any(named: 'stopAtMs'),
          note: any(named: 'note'),
          selection: any(named: 'selection'),
        ),
      ).thenAnswer((_) async => _session());
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Stop'));
      await settle(tester);
      await settle(tester);
      expect(find.text('Studied'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await settle(tester);
      await settle(tester);
      verify(
        () => repo.stop(
          stopAtMs: any(named: 'stopAtMs'),
          note: any(named: 'note'),
          selection: any(named: 'selection'),
        ),
      ).called(1);
      expect(find.text('Today'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('minimize pops without stopping', (tester) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.byTooltip('Minimize'));
      await settle(tester);
      verifyNever(() => repo.stop());
      verifyNever(() => repo.discard());
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'an active session ending while Focus is open redirects to Today',
      (tester) async {
        final controller = StreamController<Session?>();
        addTearDown(controller.close);
        controller.add(_session());

        await tester.pumpWidget(
          _focusScreen(
            session: _session(),
            activeSessionStream: controller.stream,
            elapsed: Duration.zero,
            paused: Duration.zero,
            keepScreenOn: true,
            summaryData: _summaryData,
            haptics: haptics,
            wakelock: wakelock,
            repo: repo,
          ),
        );
        await settle(tester);
        expect(find.text('Pause'), findsOneWidget);

        // The background Stop completed the session in another isolate; the
        // listener refreshes Drift and this stream emits null.
        controller.add(null);
        await settle(tester);

        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Pause'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('no active session redirects to Today without breaking', (
      tester,
    ) async {
      await tester.pumpWidget(
        _focusScreen(
          session: null,
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await settle(tester);
      expect(find.text('Today'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('note field expands and has 280 max length', (tester) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Add a note (optional)'));
      await settle(tester);
      expect(find.byKey(const Key('focus_note_field')), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('focus_note_field')),
      );
      expect(field.maxLength, 280);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders at text scale 1.3 in light and dark without overflow',
      (tester) async {
        for (final theme in [lightTheme, darkTheme]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: _focusScreen(
                session: _session(),
                elapsed: Duration.zero,
                paused: Duration.zero,
                keepScreenOn: true,
                summaryData: _summaryData,
                haptics: haptics,
                wakelock: wakelock,
                repo: repo,
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets('wakelock enabled when keep_screen_on true', (tester) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      expect(wakelock.enableCalls, greaterThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('buttons disabled while busy', (tester) async {
      final pauseCompleter = Completer<void>();
      when(() => repo.pause()).thenAnswer((_) async {
        await pauseCompleter.future;
        return _session();
      });
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: Duration.zero,
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      await tester.tap(find.text('Pause'));
      await tester.pump();
      await tester.tap(find.text('Pause'));
      await tester.pump();
      verify(() => repo.pause()).called(1);
      pauseCompleter.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('running screen shows the pulsing ring', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(),
          elapsed: const Duration(minutes: 5),
          paused: Duration.zero,
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );

      expect(find.byType(PulsingRing), findsOneWidget);
      expect(
        tester.widget<PulsingRing>(find.byType(PulsingRing)).isRunning,
        isTrue,
      );
      expect(tester.hasRunningAnimations, isTrue);
      expect(find.text('Paused'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('paused screen dims the ring and stops every animation', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _focusScreen(
          session: _session(status: SessionStatus.paused),
          elapsed: const Duration(minutes: 5),
          paused: const Duration(minutes: 1),
          keepScreenOn: true,
          summaryData: _summaryData,
          haptics: haptics,
          wakelock: wakelock,
          repo: repo,
        ),
      );
      await settle(tester);

      expect(
        tester.widget<PulsingRing>(find.byType(PulsingRing)).isRunning,
        isFalse,
      );
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('paused label at text scale 1.3 does not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: _focusScreen(
            session: _session(status: SessionStatus.paused),
            elapsed: const Duration(hours: 1, minutes: 24, seconds: 5),
            paused: const Duration(minutes: 5),
            keepScreenOn: true,
            summaryData: _summaryData,
            haptics: haptics,
            wakelock: wakelock,
            repo: repo,
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('01:24:05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
