// ignore_for_file: depend_on_referenced_packages

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/main.dart';

Future<String> defaultPlanId(AppDatabase db) async {
  final row = await (db.select(
    db.plans,
  )..where((p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

Future<void> pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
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
    addTearDown(() async {
      await db.close();
    });

    await pumpApp(tester, db);

    expect(find.textContaining('Today'), findsWidgets);
    expectNoDialogOrBanner();

    await unmountApp(tester);
  });

  testWidgets(
    'boots with a seeded RUNNING session and shows no dialog or banner',
    (WidgetTester tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await db.close();
      });

      final planId = await defaultPlanId(db);
      final repo = DriftTimerRepository(
        db,
        SettingsRepositoryImpl(db),
        systemClock,
      );
      await repo.start(planId: planId);

      await pumpApp(tester, db);

      expect(find.textContaining('Today'), findsWidgets);
      expectNoDialogOrBanner();

      await unmountApp(tester);
    },
  );
}
