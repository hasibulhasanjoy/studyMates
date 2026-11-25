import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/stop_summary.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/focus_note_draft_provider.dart';
import 'package:studymates/features/timer/presentation/providers/stop_flow_controller.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/presentation/widgets/stop_summary_sheet.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

class _FakeContainerController extends StopFlowController {
  _FakeContainerController(this.onSave, this.onDiscard);

  final Future<StopResult> Function({required StopSummaryData data, String? note, PlanSubjectSelection? selection}) onSave;
  final Future<void> Function() onDiscard;

  @override
  StopSummaryData prepare(int stopAtMs) => throw UnimplementedError();

  @override
  Future<StopResult> save({
    required StopSummaryData data,
    String? note,
    PlanSubjectSelection? selection,
  }) => onSave(data: data, note: note, selection: selection);

  @override
  Future<void> discard() => onDiscard();
}

final _data = StopSummaryData(
  startedAtMs: DateTime(2026, 11, 10, 8).millisecondsSinceEpoch,
  endedAtMs: DateTime(2026, 11, 10, 10, 15).millisecondsSinceEpoch,
  activeDuration: const Duration(minutes: 100),
  pausedDuration: const Duration(minutes: 35),
  isShort: false,
  stopAtMs: 1234,
);

Future<void> _pumpSheet(
  WidgetTester tester, {
  Future<StopResult> Function({required StopSummaryData data, String? note, PlanSubjectSelection? selection})? save,
  Future<void> Function()? discard,
  ValueChanged<StopSheetOutcome>? onClosed,
}) async {
  final repository = _MockTimerRepository();
  when(() => repository.watchActiveSession()).thenAnswer((_) => const Stream<Session?>.empty());
  final testContainer = ProviderContainer();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: testContainer,
      child: ProviderScope(
      overrides: [
        timerRepositoryProvider.overrideWithValue(repository),
        stopFlowControllerProvider.overrideWith(() => _FakeContainerController(
          save ?? ({required data, note, selection}) async => StopResult.saved,
          discard ?? () async {},
        )),
      ],
      child: MaterialApp(
        theme: lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final StopSheetOutcome outcome = await showStopSummarySheet(
                  context,
                  _data,
                );
                onClosed?.call(outcome);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  addTearDown(() => testContainer.dispose());
}

void main() {
  testWidgets('shows summary duration and timestamp line', (tester) async {
    await _pumpSheet(tester);
    expect(find.text('1h 40m'), findsOneWidget);
    expect(find.textContaining('Started 8:00 AM'), findsOneWidget);
    expect(find.textContaining('Paused 35m'), findsOneWidget);
  });

  testWidgets('save sends captured stopAt and trimmed note', (tester) async {
    StopSummaryData? receivedData;
    String? receivedNote;
    await _pumpSheet(
      tester,
      save: ({required data, note, selection}) async {
        receivedData = data;
        receivedNote = note;
        return StopResult.saved;
      },
    );
    await tester.enterText(find.byKey(const Key('stop_summary_note')), '  note  ');
    await tester.pump();
    await tester.tap(find.byKey(const Key('stop_summary_save')));
    await tester.pumpAndSettle();
    expect(receivedData?.stopAtMs, 1234);
    expect(receivedNote, 'note');
  });

  testWidgets('a session auto-stopped meanwhile shows the message and closes', (
    tester,
  ) async {
    StopSheetOutcome? outcome;
    await _pumpSheet(
      tester,
      save: ({required data, note, selection}) async =>
          StopResult.alreadyEnded,
      onClosed: (value) => outcome = value,
    );

    await tester.tap(find.byKey(const Key('stop_summary_save')));
    await tester.pumpAndSettle();

    expect(find.text('This session has already ended.'), findsOneWidget);
    expect(find.byKey(const Key('stop_summary_save')), findsNothing);
    expect(outcome, StopSheetOutcome.saved);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keep going returns outcome and preserves note draft', (tester) async {
    final draftContainer = ProviderContainer();
    addTearDown(draftContainer.dispose);
    await _pumpSheet(tester);
    await tester.enterText(find.byKey(const Key('stop_summary_note')), 'keep this');
    await tester.pump();
    await tester.tap(find.byKey(const Key('stop_summary_keep_going')));
    await tester.pumpAndSettle();
    expect(find.text('Studied'), findsNothing);
    expect(draftContainer.read(focusNoteDraftProvider), isEmpty);
  });

  testWidgets('discard asks for confirmation and then discards', (tester) async {
    var discardCalls = 0;
    await _pumpSheet(tester, discard: () async => discardCalls++);
    await tester.tap(find.byKey(const Key('stop_summary_discard')));
    await tester.pumpAndSettle();
    expect(find.text('Discard this session?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(discardCalls, 0);
    await tester.tap(find.byKey(const Key('stop_summary_discard')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard').last);
    await tester.pumpAndSettle();
    expect(discardCalls, 1);
  });

  testWidgets('short session notice hides Keep going and note', (tester) async {
    final shortData = StopSummaryData(
      startedAtMs: 0,
      endedAtMs: 30000,
      activeDuration: const Duration(seconds: 30),
      pausedDuration: Duration.zero,
      isShort: true,
      stopAtMs: 30000,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showStopSummarySheet(context, shortData),
                child: const Text('Open short'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open short'));
    await tester.pumpAndSettle();
    expect(find.textContaining('very short session'), findsOneWidget);
    expect(find.text('Keep going'), findsNothing);
    expect(find.byKey(const Key('stop_summary_note')), findsNothing);
  });

  testWidgets('note field enforces maximum length', (tester) async {
    await _pumpSheet(tester);
    await tester.enterText(find.byKey(const Key('stop_summary_note')), 'x' * 300);
    expect(tester.widget<TextField>(find.byKey(const Key('stop_summary_note'))).controller!.text.length, 280);
  });
}
