@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/presentation/end_time_field_pickers.dart';
import 'package:studymates/features/recovery/presentation/providers/recovery_providers.dart';
import 'package:studymates/features/recovery/presentation/set_end_time_screen.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/tz_zone_rules.dart';

int at(int day, int hour, [int minute = 0, int second = 0, int milli = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
    milli,
  ).millisecondsSinceEpoch;
}

final int start = at(10, 20);
final int pauseExact = at(10, 21, 30, 12, 345);

final class FakeRecoveryRepository implements RecoveryRepository {
  final StreamController<RecoverySessionDetails?> controller =
      StreamController<RecoverySessionDetails?>.broadcast(sync: true);

  RecoveryOutcome? outcome;
  Completer<RecoveryOutcome>? recoverGate;
  int recoverCalls = 0;
  int discardCalls = 0;
  int? lastEndAt;

  @override
  Stream<RecoverySessionDetails?> watch(String sessionId) => controller.stream;

  @override
  Future<RecoveryOutcome> recover(String sessionId, int endAt) async {
    recoverCalls++;
    lastEndAt = endAt;
    final Completer<RecoveryOutcome>? gate = recoverGate;
    if (gate != null) return gate.future;
    return outcome!;
  }

  AutoStopResult autoStopResult = const AutoStopNotApplied();
  int autoStopCalls = 0;
  int? lastAutoStopHours;

  @override
  Future<AutoStopResult> autoStopExpiredSession({
    required int autoStopHours,
  }) async {
    autoStopCalls++;
    lastAutoStopHours = autoStopHours;
    return autoStopResult;
  }

  @override
  Future<void> discard(String sessionId) async {
    discardCalls++;
  }
}

RecoverySessionDetails pausedDetails({
  List<OccupiedRange> others = const <OccupiedRange>[],
}) {
  return RecoverySessionDetails(
    session: Session(
      id: 's1',
      planId: 'p1',
      subjectId: 'sub1',
      startedAt: start,
      endedAt: null,
      status: SessionStatus.paused,
      source: SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: start,
      updatedAt: start,
      segments: <Segment>[
        Segment(id: 'a', startAt: start, endAt: at(10, 20, 40)),
        Segment(id: 'b', startAt: at(10, 21), endAt: pauseExact),
      ],
    ),
    planName: 'BCS',
    planColorArgb: 0xFF5B5BD6,
    subjectName: 'English',
    subjectColorArgb: 0xFF2BB5A0,
    others: others,
  );
}

RecoverySessionDetails runningDetails() {
  return RecoverySessionDetails(
    session: Session(
      id: 's1',
      planId: 'p1',
      subjectId: null,
      startedAt: start,
      endedAt: null,
      status: SessionStatus.running,
      source: SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: start,
      updatedAt: start,
      segments: <Segment>[Segment(id: 'a', startAt: start, endAt: null)],
    ),
    planName: 'BCS',
    planColorArgb: 0xFF5B5BD6,
    subjectName: null,
    subjectColorArgb: null,
    others: const <OccupiedRange>[],
  );
}

class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => context.push(AppRoutes.setEndTimePath('s1')),
          child: const Text('Open end time'),
        ),
      ),
    );
  }
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late FakeRecoveryRepository repo;
  late int nowMs;
  DateTime? pickedDate;
  TimeOfDay? pickedTime;
  DateTime? pickerInitial;
  DateTime? pickerFirst;
  DateTime? pickerLast;
  TimeOfDay? timePickerInitial;

  setUp(() {
    repo = FakeRecoveryRepository();
    nowMs = at(11, 7);
    pickedDate = null;
    pickedTime = null;
    pickerInitial = null;
    pickerFirst = null;
    pickerLast = null;
    timePickerInitial = null;
  });

  Future<void> pumpHarness(
    WidgetTester tester, {
    ThemeData? theme,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final GoRouter router = GoRouter(
      initialLocation: '/',
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, __) => const _Launcher()),
        GoRoute(
          path: '${AppRoutes.setEndTime}/:sessionId',
          builder: (_, GoRouterState state) =>
              SetEndTimeScreen(sessionId: state.pathParameters['sessionId']!),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recoveryRepositoryProvider.overrideWithValue(repo),
          clockProvider.overrideWithValue(() => nowMs),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
          dayStartMinutesProvider.overrideWithValue(240),
          unfinishedThresholdHoursProvider.overrideWithValue(4),
          endTimeDatePickerProvider.overrideWithValue((
            BuildContext context,
            DateTime initial,
            DateTime first,
            DateTime last,
          ) async {
            pickerInitial = initial;
            pickerFirst = first;
            pickerLast = last;
            return pickedDate;
          }),
          endTimeTimePickerProvider.overrideWithValue((
            BuildContext context,
            TimeOfDay initial,
          ) async {
            timePickerInitial = initial;
            return pickedTime;
          }),
        ],
        child: MaterialApp.router(
          theme: theme ?? lightTheme,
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
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester,
    RecoverySessionDetails? details,
  ) async {
    await tester.tap(find.text('Open end time'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    repo.controller.add(details);
    await tester.pumpAndSettle();
  }

  testWidgets('running session shows its info, result and study day', (
    WidgetTester tester,
  ) async {
    nowMs = at(10, 22, 45, 30);
    await pumpHarness(tester);
    await open(tester, runningDetails());

    expect(find.text(kSetEndTimeTitle), findsOneWidget);
    expect(find.text('BCS'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Started Tue 10 Nov, 8:00 PM'), findsOneWidget);
    expect(find.text(kRunningEndExplanation), findsOneWidget);
    expect(find.text('Result: 2h 45m'), findsOneWidget);
    expect(find.text('Counts toward Tue 10 Nov'), findsOneWidget);
    expect(find.text('Tue 10 Nov, 10:45 PM'), findsOneWidget);
    expect(find.byKey(kSetEndTimeFinishKey), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
      isNotNull,
    );
  });

  testWidgets('paused session shows pause details and one-tap finish', (
    WidgetTester tester,
  ) async {
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    expect(find.text('BCS \u203A English'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Paused at 9:30 PM'), findsOneWidget);
    expect(find.text('Studied so far 1h 10m'), findsOneWidget);
    expect(find.text(kPausedEndExplanation), findsOneWidget);
    expect(find.byKey(kSetEndTimeFinishKey), findsOneWidget);
    expect(find.text('Result: 1h 10m'), findsOneWidget);
    expect(find.text('Tue 10 Nov, 9:30 PM'), findsOneWidget);
    expect(find.text('9:30 PM'), findsOneWidget);
  });

  testWidgets('a normal running session under the threshold has no hint', (
    WidgetTester tester,
  ) async {
    nowMs = at(10, 22, 45, 30);
    await pumpHarness(tester);
    await open(tester, runningDetails());
    expect(find.text(kLongSessionHint), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
      isNotNull,
    );
  });

  testWidgets('a cross-midnight run over the threshold shows the hint', (
    WidgetTester tester,
  ) async {
    nowMs = at(11, 2);
    await pumpHarness(tester);
    await open(tester, runningDetails());
    expect(find.text(kLongSessionHint), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
      isNotNull,
    );
  });

  testWidgets('date and time pickers keep the allowed bounds and apply', (
    WidgetTester tester,
  ) async {
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    await tester.tap(find.byKey(kSetEndTimeDateKey));
    await tester.pumpAndSettle();
    expect(pickerInitial, DateTime.utc(2026, 11, 10));
    expect(pickerFirst, DateTime.utc(2026, 11, 10));
    expect(pickerLast, DateTime.utc(2026, 11, 11));

    pickedDate = DateTime.utc(2026, 11, 11);
    await tester.tap(find.byKey(kSetEndTimeDateKey));
    await tester.pumpAndSettle();
    expect(find.text('Wed 11 Nov, 9:30 PM'), findsOneWidget);
    expect(find.text('Time cannot be in the future.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
      isNull,
    );

    pickedDate = DateTime.utc(2026, 11, 10);
    await tester.tap(find.byKey(kSetEndTimeDateKey));
    await tester.pumpAndSettle();
    pickedTime = const TimeOfDay(hour: 22, minute: 0);
    await tester.tap(find.byKey(kSetEndTimeTimeKey));
    await tester.pumpAndSettle();
    expect(timePickerInitial, const TimeOfDay(hour: 21, minute: 30));
    expect(find.text('Tue 10 Nov, 10:00 PM'), findsOneWidget);
    expect(find.text('Result: 1h 40m'), findsOneWidget);
  });

  testWidgets('an invalid end shows the exact message and disables Save', (
    WidgetTester tester,
  ) async {
    pickedTime = const TimeOfDay(hour: 19, minute: 0);
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    await tester.tap(find.byKey(kSetEndTimeTimeKey));
    await tester.pumpAndSettle();

    expect(find.text('End time must be after start time.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
      isNull,
    );
  });

  testWidgets('Save pops with the finished snackbar', (
    WidgetTester tester,
  ) async {
    repo.outcome = RecoveryOutcome(
      durationMs: const Duration(minutes: 70).inMilliseconds,
      endedAt: pauseExact,
      studyDay: const DateOnly(2026, 11, 10),
    );
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    await tester.tap(find.byKey(kSetEndTimeSaveKey));
    await tester.pumpAndSettle();

    expect(repo.lastEndAt, pauseExact);
    expect(find.text('Open end time'), findsOneWidget);
    expect(find.text('Session finished \u00B7 1h 10m'), findsOneWidget);
  });

  testWidgets('one-tap Finish saves the exact pause time without a dialog', (
    WidgetTester tester,
  ) async {
    repo.outcome = RecoveryOutcome(
      durationMs: const Duration(minutes: 70).inMilliseconds,
      endedAt: pauseExact,
      studyDay: const DateOnly(2026, 11, 10),
    );
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    await tester.tap(find.byKey(kSetEndTimeFinishKey));
    await tester.pumpAndSettle();

    expect(repo.lastEndAt, pauseExact);
    expect(find.text('Session finished \u00B7 1h 10m'), findsOneWidget);
  });

  testWidgets('Discard asks for confirmation and can be cancelled', (
    WidgetTester tester,
  ) async {
    await pumpHarness(tester);
    await open(tester, pausedDetails());

    await tester.tap(find.byKey(kSetEndTimeDiscardKey));
    await tester.pumpAndSettle();
    expect(find.text(kDiscardSessionTitle), findsOneWidget);
    expect(find.text(kDiscardSessionMessage), findsOneWidget);

    await tester.tap(find.text(kDiscardCancelLabel));
    await tester.pumpAndSettle();
    expect(find.text(kSetEndTimeTitle), findsOneWidget);
    expect(repo.discardCalls, 0);

    await tester.tap(find.byKey(kSetEndTimeDiscardKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kDiscardConfirmLabel));
    await tester.pumpAndSettle();
    expect(repo.discardCalls, 1);
    expect(find.text('Open end time'), findsOneWidget);
    expect(find.text(kSessionDiscardedMessage), findsOneWidget);
  });

  testWidgets(
    'a session finished elsewhere shows the friendly unavailable state',
    (WidgetTester tester) async {
      await pumpHarness(tester);
      await open(tester, pausedDetails());
      expect(find.text(kSetEndTimeTitle), findsOneWidget);

      repo.controller.add(null);
      await tester.pumpAndSettle();

      expect(find.text(kSetEndTimeUnavailableMessage), findsOneWidget);
      expect(find.byKey(kSetEndTimeSaveKey), findsNothing);

      await tester.tap(find.byKey(kSetEndTimeBackKey));
      await tester.pumpAndSettle();
      expect(find.text('Open end time'), findsOneWidget);
    },
  );

  testWidgets('a stream error offers a retry that reloads', (
    WidgetTester tester,
  ) async {
    await pumpHarness(tester);
    await open(tester, null);
    repo.controller.addError(StateError('boom'));
    await tester.pumpAndSettle();
    expect(find.text(kSetEndTimeLoadError), findsOneWidget);

    await tester.tap(find.byKey(kSetEndTimeRetryKey));
    await tester.pump();
    repo.controller.add(pausedDetails());
    await tester.pumpAndSettle();
    expect(find.text(kSetEndTimeTitle), findsOneWidget);
    expect(find.text('Result: 1h 10m'), findsOneWidget);
  });

  testWidgets(
    'while saving, both actions are disabled and only one call runs',
    (WidgetTester tester) async {
      repo.recoverGate = Completer<RecoveryOutcome>();
      repo.outcome = RecoveryOutcome(
        durationMs: const Duration(minutes: 70).inMilliseconds,
        endedAt: pauseExact,
        studyDay: const DateOnly(2026, 11, 10),
      );
      await pumpHarness(tester);
      await open(tester, pausedDetails());

      await tester.tap(find.byKey(kSetEndTimeSaveKey));
      await tester.pump();
      expect(find.text(kSavingEndTimeLabel), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(kSetEndTimeSaveKey)).onPressed,
        isNull,
      );
      expect(
        tester.widget<TextButton>(find.byKey(kSetEndTimeDiscardKey)).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(kSetEndTimeSaveKey));
      await tester.pump();
      expect(repo.recoverCalls, 1);

      repo.recoverGate!.complete(repo.outcome);
      await tester.pumpAndSettle();
      expect(find.text('Open end time'), findsOneWidget);
    },
  );

  testWidgets('dark theme at 1.3 text scale lays out without overflow', (
    WidgetTester tester,
  ) async {
    await pumpHarness(tester, theme: darkTheme, textScale: 1.3);
    await open(tester, pausedDetails());

    expect(tester.takeException(), isNull);
    expect(find.text(kSetEndTimeTitle), findsOneWidget);
    expect(find.byKey(kSetEndTimeSaveKey), findsOneWidget);
  });
}
