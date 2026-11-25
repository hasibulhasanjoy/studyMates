import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/theme/theme.dart';
import 'package:studymates/core/widgets/undo_snackbar_host.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/pending_undo.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/presentation/providers/undo_controller.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../helpers/fake_clock.dart';
import '../../support/tz_zone_rules.dart';

class MockSessionEditRepository extends Mock
    implements SessionEditRepository {}

int ms(int hour, int minute) =>
    DateTime.utc(2026, 11, 11, hour, minute).millisecondsSinceEpoch;

SessionSnapshot snapshot() {
  return SessionSnapshot(
    id: 's1',
    planId: 'plan-1',
    subjectId: 'sub-1',
    startedAt: ms(8, 0),
    endedAt: ms(10, 0),
    status: SessionStatus.completed,
    source: SessionSource.timer,
    note: 'original',
    needsReview: true,
    createdAt: ms(7, 0),
    updatedAt: ms(10, 0),
    segments: <SegmentSnapshot>[
      SegmentSnapshot(id: 's1-seg-0', startAt: ms(8, 0), endAt: ms(8, 40)),
      SegmentSnapshot(id: 's1-seg-1', startAt: ms(9, 10), endAt: ms(10, 0)),
    ],
  );
}

Widget _home({bool withDismiss = false}) {
  return Scaffold(
    body: Builder(
      builder: (BuildContext context) => Center(
        child: withDismiss
            ? TextButton(
                onPressed: () =>
                    ScaffoldMessenger.of(context).hideCurrentSnackBar(),
                child: const Text('dismiss'),
              )
            : const Text('home'),
      ),
    ),
  );
}

Future<ProviderContainer> _pumpHost(
  WidgetTester tester, {
  required MockSessionEditRepository repository,
  Widget? home,
}) async {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      sessionEditRepositoryProvider.overrideWithValue(repository),
      clockProvider.overrideWithValue(FakeClock(ms(12, 0)).call),
      zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: lightTheme,
        home: home ?? _home(),
        builder: (BuildContext context, Widget? child) =>
            UndoSnackbarHost(child: child ?? const SizedBox.shrink()),
      ),
    ),
  );
  return container;
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    registerFallbackValue(snapshot());
  });

  late MockSessionEditRepository repository;

  setUp(() {
    repository = MockSessionEditRepository();
  });

  testWidgets('W1 shows the five second Undo snackbar for a pending undo',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    expect(find.byType(SnackBar), findsNothing);

    container.read(undoControllerProvider.notifier)
        .register(UndoKind.edited, snapshot());
    await tester.pump();

    expect(find.text('Session updated'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    final SnackBar snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.duration, kUndoSnackBarDuration);
    expect(snackBar.duration, const Duration(seconds: 5));
    expect(snackBar.persist, isFalse);
    expect(snackBar.behavior, SnackBarBehavior.floating);
    expect(snackBar.action!.label, 'Undo');
  });

  testWidgets('W2 the timeout expires the pending undo and hides it',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    container.read(undoControllerProvider.notifier)
        .register(UndoKind.deleted, snapshot());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Session deleted'), findsNothing);
    expect(container.read(undoControllerProvider), isNull);
  });

  testWidgets('W3 tapping Undo restores once and shows no failure',
      (WidgetTester tester) async {
    when(() => repository.restoreSession(any()))
        .thenAnswer((_) async => const EditOutcome());
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    container.read(undoControllerProvider.notifier)
        .register(UndoKind.deleted, snapshot());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Undo'));
    await tester.pump();

    verify(() => repository.restoreSession(any())).called(1);
    expect(container.read(undoControllerProvider), isNull);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Session deleted'), findsNothing);
    expect(find.text(kUndoFailedMessage), findsNothing);
  });

  testWidgets('W4 a rejected undo shows the §15 message without Undo',
      (WidgetTester tester) async {
    when(() => repository.restoreSession(any())).thenAnswer(
      (_) async => throw const SessionEditException(
        ValidationCode.eActiveExists,
      ),
    );
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    container.read(undoControllerProvider.notifier)
        .register(UndoKind.edited, snapshot());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Finish or discard your current session first.'),
      findsOneWidget,
    );
    expect(find.text('Undo'), findsNothing);
    expect(container.read(undoControllerProvider), isNull);
  });

  testWidgets('W5 a newer change replaces the visible snackbar',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    final UndoController controller =
        container.read(undoControllerProvider.notifier);
    controller.register(UndoKind.edited, snapshot());
    await tester.pump();
    expect(find.text('Session updated'), findsOneWidget);

    controller.register(UndoKind.deleted, snapshot());
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Session deleted'), findsOneWidget);
    expect(find.text('Session updated'), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(undoControllerProvider), isNull);
  });

  testWidgets('W6 dismissing the snackbar expires the pending undo',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
      home: _home(withDismiss: true),
    );
    container.read(undoControllerProvider.notifier)
        .register(UndoKind.pauseRemoved, snapshot());
    await tester.pump();
    expect(find.text('Pause removed'), findsOneWidget);

    await tester.tap(find.text('dismiss'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pause removed'), findsNothing);
    expect(container.read(undoControllerProvider), isNull);
  });

  testWidgets('W7 a stale token never clears a newer pending undo',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    final UndoController controller =
        container.read(undoControllerProvider.notifier);
    final int first = controller.register(UndoKind.edited, snapshot());
    await tester.pump();
    final int second = controller.register(UndoKind.deleted, snapshot());
    expect(second, greaterThan(first));

    controller.expire(first);
    expect(container.read(undoControllerProvider)!.token, second);
  });

  testWidgets('W8 unmounting the host with a visible snackbar is safe',
      (WidgetTester tester) async {
    final ProviderContainer container = await _pumpHost(
      tester,
      repository: repository,
    );
    container.read(undoControllerProvider.notifier)
        .register(UndoKind.deleted, snapshot());
    await tester.pump();
    expect(find.text('Session deleted'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
    // The closed callback ran after the host was gone without throwing.
    expect(tester.takeException(), isNull);
  });
}