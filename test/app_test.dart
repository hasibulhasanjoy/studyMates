// ignore_for_file: depend_on_referenced_packages

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/recovery/presentation/providers/launch_sequence_controller.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/main.dart';

import 'helpers/fake_clock.dart';
import 'support/onboarding_test_support.dart';
import 'utils/fake_notification_gateway.dart';

/// Fixed instant used to freeze the clock in this boot smoke test.
final int bootNowMs = DateTime.utc(2026, 11, 12, 8).millisecondsSinceEpoch;

Future<String> defaultPlanId(AppDatabase db) async {
  final row = await (db.select(
    db.plans,
  )..where((p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

/// Records the launch/resume triggers without touching the database.
final class _RecordingLaunchSequenceController
    extends LaunchSequenceController {
  _RecordingLaunchSequenceController(this.triggers);

  final List<LaunchTrigger> triggers;

  @override
  LaunchSequenceStatus build() => LaunchSequenceStatus.idle;

  @override
  Future<void> run(LaunchTrigger trigger) async {
    triggers.add(trigger);
  }
}

Future<void> pumpApp(
  WidgetTester tester,
  AppDatabase db,
  Clock clock, {
  List<LaunchTrigger>? triggers,
  bool seedOnboardingDone = true,
}) async {
  if (seedOnboardingDone) await markOnboardingDone(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (triggers != null)
          launchSequenceControllerProvider.overrideWith(
            () => _RecordingLaunchSequenceController(triggers),
          ),
        appDatabaseProvider.overrideWithValue(db),
        // Freeze the clock. A RUNNING session drives the 1-second ticker
        // (`tickProvider`); with a live clock `elapsedProvider` changes every
        // second, so `pumpAndSettle` would never settle. A fixed clock makes
        // each tick emit the same elapsed value and the frame loop terminates.
        clockProvider.overrideWithValue(clock),
        // Never touch the real notification plugin in a widget test.
        notificationGatewayProvider.overrideWithValue(
          FakeNotificationGateway(),
        ),
      ],
      child: const StudyMatesApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Unmounts the app so the drift query streams warmed at launch (the active
/// session stream) are cancelled and their zero-duration cleanup timers run
/// before the test framework checks for pending timers.
Future<void> unmountApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

/// A dialog or a banner appearing on launch would mean T-12 leaked launch or
/// recovery UI; T-12 must restore silently.
void expectNoDialogOrBanner() {
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(MaterialBanner), findsNothing);
}

void main() {
  testWidgets('boots with no active session and shows no dialog or banner', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final clock = FakeClock(bootNowMs);

    await pumpApp(tester, db, clock.call);

    expect(find.textContaining('Today'), findsWidgets);
    expectNoDialogOrBanner();

    await unmountApp(tester);
    // Close inside the body: after a RUNNING session is seeded, closing the
    // database in `addTearDown` never completes under the widget-test fake
    // clock (drift's close needs the event loop to run), which hangs the test.
    await db.close();
  });

  testWidgets('runs the sequence on launch and on every resume, silently', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final clock = FakeClock(bootNowMs);
    final triggers = <LaunchTrigger>[];

    await pumpApp(tester, db, clock.call, triggers: triggers);
    expect(triggers, <LaunchTrigger>[LaunchTrigger.launch]);
    expectNoDialogOrBanner();
    expect(find.byType(SnackBar), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(triggers, <LaunchTrigger>[LaunchTrigger.launch]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(triggers, <LaunchTrigger>[
      LaunchTrigger.launch,
      LaunchTrigger.resume,
    ]);
    expectNoDialogOrBanner();
    expect(find.byType(SnackBar), findsNothing);

    await unmountApp(tester);
    await db.close();
  });

  testWidgets(
    'boots with a seeded RUNNING session and shows no dialog or banner',
    (WidgetTester tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final clock = FakeClock(bootNowMs);

      final planId = await defaultPlanId(db);
      final repo = DriftTimerRepository(
        db,
        SettingsRepositoryImpl(db),
        clock.call,
      );
      await repo.start(planId: planId);

      await pumpApp(tester, db, clock.call);

      expect(find.textContaining('Today'), findsWidgets);
      expectNoDialogOrBanner();

      await unmountApp(tester);
      // See the first test: a seeded RUNNING session makes a teardown-time
      // close hang, so close after unmounting inside the body instead.
      await db.close();
    },
  );

  testWidgets('a fresh install opens onboarding, not Today', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final clock = FakeClock(bootNowMs);

    await pumpApp(tester, db, clock.call, seedOnboardingDone: false);

    expect(find.text('StudyMates'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expectNoDialogOrBanner();

    await unmountApp(tester);
    await db.close();
  });

  testWidgets('finishing onboarding elsewhere redirects onboarding to Today', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final clock = FakeClock(bootNowMs);

    await pumpApp(tester, db, clock.call, seedOnboardingDone: false);
    expect(find.text('Get started'), findsOneWidget);

    await SettingsRepositoryImpl(db).setOnboardingDone(true);
    await tester.pumpAndSettle();

    expect(find.textContaining('Today'), findsWidgets);
    expect(find.text('Get started'), findsNothing);
    expectNoDialogOrBanner();

    await unmountApp(tester);
    await db.close();
  });

  testWidgets('keeps the Stats selection when switching tabs and back', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final clock = FakeClock(bootNowMs);

    await pumpApp(tester, db, clock.call);

    Finder navTab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    await tester.tap(navTab('Stats'));
    await tester.pumpAndSettle();
    expect(find.text(EmptyStateCopy.statsDayToday), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text(EmptyStateCopy.statsWeek), findsOneWidget);

    await tester.tap(navTab('Today'));
    await tester.pumpAndSettle();
    await tester.tap(navTab('Stats'));
    await tester.pumpAndSettle();

    expect(find.text(EmptyStateCopy.statsWeek), findsOneWidget);
    expect(find.text(EmptyStateCopy.statsDayToday), findsNothing);

    await unmountApp(tester);
    await db.close();
  });
}
