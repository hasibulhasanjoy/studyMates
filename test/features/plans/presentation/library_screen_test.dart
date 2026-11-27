import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/app_loading.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/plans/domain/plan_with_subject_count.dart';
import 'package:studymates/features/plans/presentation/library_screen.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_card.dart';

import '../../../core/db/db_test_utils.dart';
import '../../../support/session_seed.dart';

void main() {
  group('T-09: LibraryScreen', () {
    late AppDatabase db;

    setUp(() async {
      db = openMemoryDb();
      // Let the seed migration create the default plan ("General").
      await db.select(db.plans).get();
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('a fresh database shows the General card', (tester) async {
      await _pumpLibrary(tester, db);

      expect(find.text('Library'), findsOneWidget);
      expect(find.text('General'), findsOneWidget);
      expect(find.text('No subjects'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('tapping the FAB opens the sheet and saving "BCS" adds its '
        'card', (tester) async {
      await _pumpLibrary(tester, db);

      await tester.tap(find.byKey(const Key('add_plan_fab')));
      await tester.pumpAndSettle();

      expect(find.text('Add plan'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('name_field')), 'BCS');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      expect(find.text('BCS'), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('archiving BCS hides it, the Show archived toggle reveals it '
        'in the archived style, and turning the toggle off hides it again', (
      tester,
    ) async {
      await _pumpLibrary(tester, db);
      await buildPlanRepository(db).createPlan(name: 'BCS');
      await tester.pumpAndSettle();

      await _tapPlanEdit(tester, 'BCS');
      await tester.tap(find.byKey(const Key('archive_button')));
      await tester.pumpAndSettle();

      expect(find.text('BCS'), findsNothing);

      await tester.tap(find.byKey(const Key('show_archived_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('BCS'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget);

      await tester.tap(find.byKey(const Key('show_archived_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('BCS'), findsNothing);

      await _unmount(tester);
    });

    testWidgets('the card edit button opens a prefilled sheet and a rename '
        'updates the card', (tester) async {
      await _pumpLibrary(tester, db);
      await buildPlanRepository(db).createPlan(name: 'BCS');
      await tester.pumpAndSettle();

      await _tapPlanEdit(tester, 'BCS');

      expect(find.text('Edit plan'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('name_field')),
      );
      expect(field.controller?.text, 'BCS');

      await tester.enterText(find.byKey(const Key('name_field')), 'BCS 2');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('BCS 2'), findsOneWidget);
      expect(find.text('BCS'), findsNothing);

      await _unmount(tester);
    });

    testWidgets('General offers neither Delete nor Archive', (tester) async {
      await _pumpLibrary(tester, db);

      await _tapPlanEdit(tester, 'General');

      expect(find.text('Edit plan'), findsOneWidget);
      expect(find.byKey(const Key('overflow_menu')), findsNothing);
      expect(find.byKey(const Key('archive_button')), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Archive'), findsNothing);

      await _unmount(tester);
    });

    testWidgets('a new subject through the repository updates the card count', (
      tester,
    ) async {
      await _pumpLibrary(tester, db);
      final general = (await buildPlanRepository(db).listPlans()).first;

      await buildSubjectRepository(db)
          .createSubject(planId: general.id, name: 'English');
      await tester.pumpAndSettle();

      final card = find.byKey(ValueKey('plan_card_${general.id}'));
      expect(
        find.descendant(of: card, matching: find.text('1 subject')),
        findsOneWidget,
      );

      await _unmount(tester);
    });

    testWidgets('a library stream error shows a friendly message and is not '
        'thrown', (tester) async {
      await _pumpLibrary(
        tester,
        db,
        overrides: [
          libraryPlansProvider.overrideWith(
            (ref) => Stream<List<PlanWithSubjectCount>>.error(
              Exception('stream failure'),
            ),
          ),
        ],
      );

      expect(find.byKey(const Key('library_error')), findsOneWidget);
      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
      expect(find.text(EmptyStateCopy.tryAgain), findsOneWidget);
      expect(find.textContaining('stream failure'), findsNothing);
      expect(tester.takeException(), isNull);

      await _unmount(tester);
    });

    testWidgets('an empty plan list shows the empty state and its add action '
        'opens the create sheet', (tester) async {
      await _pumpLibrary(
        tester,
        db,
        overrides: [
          libraryPlansProvider.overrideWith(
            (ref) => Stream.value(const <PlanWithSubjectCount>[]),
          ),
        ],
      );

      expect(find.byKey(const Key('library_empty')), findsOneWidget);
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(EmptyStateCopy.libraryNoPlans), findsOneWidget);

      await tester.tap(find.text(EmptyStateCopy.addPlan));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
      expect(find.byKey(const Key('name_field')), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('loading shows the shared AppLoading', (tester) async {
      final completer = Completer<List<PlanWithSubjectCount>>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            libraryPlansProvider.overrideWith(
              (ref) => Stream.fromFuture(completer.future),
            ),
          ],
          child: MaterialApp(theme: lightTheme, home: const LibraryScreen()),
        ),
      );
      await tester.pump();

      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('show archived with nothing archived appends the hint', (
      tester,
    ) async {
      await _pumpLibrary(tester, db);

      expect(find.byKey(const Key('library_no_archived')), findsNothing);

      await tester.tap(find.byKey(const Key('show_archived_toggle')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library_no_archived')), findsOneWidget);
      expect(find.text(EmptyStateCopy.libraryNoArchived), findsOneWidget);

      await tester.tap(find.byKey(const Key('show_archived_toggle')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library_no_archived')), findsNothing);

      await _unmount(tester);
    });

    testWidgets('renders with the light theme and with the dark theme without '
        'errors', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await _pumpLibrary(tester, db, theme: theme);

        expect(find.text('General'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await _unmount(tester);
    });

    testWidgets('each card shows its plan lifetime total from completed '
        'sessions only', (tester) async {
      await _pumpLibrary(tester, db);
      final repo = buildPlanRepository(db);
      final general = (await repo.listPlans()).firstWhere(
        (p) => p.name == 'General',
      );
      final bcs = await repo.createPlan(name: 'BCS');
      final physics = await repo.createPlan(name: 'Physics');
      await tester.pumpAndSettle();

      final base = DateTime.utc(2026, 11, 9, 8).millisecondsSinceEpoch;
      await seedSession(
        db,
        id: 'general-1',
        planId: general.id,
        startedAt: base,
        endedAt: base + 60 * 60000,
        segments: [(base, base + 60 * 60000)],
      );
      await seedSession(
        db,
        id: 'bcs-1',
        planId: bcs.id,
        startedAt: base,
        endedAt: base + 150 * 60000,
        segments: [(base, base + 150 * 60000)],
      );
      await seedSession(
        db,
        id: 'physics-running',
        planId: physics.id,
        startedAt: base,
        status: SessionStatus.running,
        segments: [(base, null)],
      );
      await tester.pumpAndSettle();

      expect(_totalInCard(tester, 'General'), '1h 0m');
      expect(_totalInCard(tester, 'BCS'), '2h 30m');
      expect(_totalInCard(tester, 'Physics'), '0m');

      await _unmount(tester);
    });
  });
}

/// The duration text rendered inside the card whose title is [planName].
String _totalInCard(WidgetTester tester, String planName) {
  final Finder card = find.ancestor(
    of: find.text(planName),
    matching: find.byType(PlanCard),
  );
  final Iterable<Text> texts = tester.widgetList<Text>(
    find.descendant(of: card, matching: find.byType(Text)),
  );
  final Iterable<String> durations = texts
      .map((Text text) => text.data)
      .whereType<String>()
      .where((String value) => RegExp(r'^(\d+h )?\d+m$').hasMatch(value));
  return durations.first;
}

/// Pumps the Library screen on its own with the in-memory database override.
Future<void> _pumpLibrary(
  WidgetTester tester,
  AppDatabase db, {
  List<Override> overrides = const [],
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey(theme?.brightness ?? Brightness.light),
      overrides: [appDatabaseProvider.overrideWithValue(db), ...overrides],
      child: MaterialApp(
        theme: theme ?? lightTheme,
        home: const LibraryScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Unmounts the screen so the drift stream is cancelled and its cleanup timer
/// runs before the test framework checks for pending timers.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

/// Taps the edit button inside the card whose title is [planName].
Future<void> _tapPlanEdit(WidgetTester tester, String planName) async {
  final card = find.ancestor(
    of: find.text(planName),
    matching: find.byType(PlanCard),
  );
  expect(card, findsOneWidget);

  await tester.tap(
    find.descendant(
      of: card,
      matching: find.byKey(const Key('plan_card_edit')),
    ),
  );
  await tester.pumpAndSettle();
}
