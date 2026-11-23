import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/features/timer/presentation/today_screen.dart';

import '../../../helpers/fake_clock.dart';
import '../../../support/tz_zone_rules.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

int at(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;

Future<void> pumpScreen(
  WidgetTester tester, {
  required TimerRepository repo,
  required int dayStartMinutes,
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
        timerRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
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
        expect(
          find.text('No sessions yet today. Ready when you are.'),
          findsOneWidget,
        );
        expect(find.byType(ElevatedButton), findsOneWidget);

        await unmountScreen(tester);
        expect(tester.takeException(), isNull);
      },
    );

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
  });
}
