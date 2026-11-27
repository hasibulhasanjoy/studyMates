import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/plans/presentation/library_screen.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/main.dart';

import '../../support/onboarding_test_support.dart';
import '../db/db_test_utils.dart';

void main() {
  group('T-09: Library navigation', () {
    late AppDatabase db;

    setUp(() async {
      db = openMemoryDb();
      // Let the seed migration create the default plan ("General").
      await db.select(db.plans).get();
      await markOnboardingDone(db);
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('Settings → Manage Plans and Subjects opens Library with '
        'General visible', (tester) async {
      await _pumpApp(tester, db);
      await _openLibraryFromSettings(tester);

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('General'), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('tapping a plan card opens Plan Detail', (tester) async {
      await _pumpApp(tester, db);
      await _openLibraryFromSettings(tester);

      await tester.tap(find.text('General'));
      await tester.pumpAndSettle();

      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(find.text('Subjects'), findsOneWidget);
      expect(find.text(EmptyStateCopy.planNoSubjects), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('navigating back from Library returns to Settings', (
      tester,
    ) async {
      await _pumpApp(tester, db);
      await _openLibraryFromSettings(tester);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Manage Plans and Subjects'), findsOneWidget);
      expect(find.byType(LibraryScreen), findsNothing);

      await _unmount(tester);
    });

    testWidgets('the Library route resolves to LibraryScreen, not the old '
        'placeholder', (tester) async {
      await _pumpApp(tester, db);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(StudyMatesApp)),
      );
      container.read(routerProvider).go(AppRoutes.library);
      await tester.pumpAndSettle();

      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text('Placeholder · built in T-09'), findsNothing);

      await _unmount(tester);
    });
  });
}

/// Pumps the real app router with the in-memory database override.
Future<void> _pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const StudyMatesApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens Settings from the Today tab, then opens Library.
Future<void> _openLibraryFromSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip(AppNavLabels.settings));
  await tester.pumpAndSettle();

  // The Settings list is longer than the test viewport; the Library row sits
  // below the fold, so scroll it into view first.
  await tester.scrollUntilVisible(
    find.byKey(const Key('manage_plans_subjects')),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();

  expect(find.text('Manage Plans and Subjects'), findsOneWidget);
  await tester.tap(find.byKey(const Key('manage_plans_subjects')));
  await tester.pumpAndSettle();
}

/// Unmounts the app so the drift stream is cancelled and its cleanup timer
/// runs before the test framework checks for pending timers.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}
