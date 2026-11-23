import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/stop_summary.dart';
import 'package:studymates/features/timer/domain/timer_exceptions.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/providers/focus_note_draft_provider.dart';
import 'package:studymates/features/timer/presentation/providers/stop_flow_controller.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

Session _session() => Session(
  id: 'session',
  planId: 'plan',
  subjectId: null,
  startedAt: 1000,
  endedAt: null,
  status: SessionStatus.running,
  source: SessionSource.timer,
  note: null,
  needsReview: false,
  createdAt: 1000,
  updatedAt: 1000,
  segments: const [Segment(id: 'segment', startAt: 1000, endAt: null)],
);

void main() {
  late _MockTimerRepository repository;
  late ProviderContainer container;
  late int now;

  setUp(() {
    repository = _MockTimerRepository();
    now = 2000;
    container = ProviderContainer(
      overrides: [
        timerRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => now),
        minSessionSecondsProvider.overrideWithValue(60),
        activeSessionProvider.overrideWith((ref) => Stream.value(_session())),
      ],
    );
  });

  tearDown(() => container.dispose());

  Future<StopSummaryData> prepared(int stopAt) async {
    container.listen(activeSessionProvider, (_, __) {});
    await container.read(activeSessionProvider.future);
    return container.read(stopFlowControllerProvider.notifier).prepare(stopAt);
  }

  test('prepare computes against the supplied stopAt', () async {
    final data = await prepared(31 * 60 * 1000 + 1000);
    now = 99 * 60 * 1000;
    expect(data.stopAtMs, 31 * 60 * 1000 + 1000);
    expect(data.activeDuration, const Duration(minutes: 31));
  });

  test('save preserves stopAt, trims note, and clears draft on success', () async {
    final data = await prepared(5000);
    when(() => repository.stop(
      stopAtMs: 5000,
      note: 'hello',
      selection: null,
    )).thenAnswer((_) async => _session());
    container.read(focusNoteDraftProvider.notifier).set(' draft ');

    final result = await container
        .read(stopFlowControllerProvider.notifier)
        .save(data: data, note: '  hello  ');

    expect(result, StopResult.saved);
    verify(() => repository.stop(
      stopAtMs: 5000,
      note: 'hello',
      selection: null,
    )).called(1);
    expect(container.read(focusNoteDraftProvider), isEmpty);
  });

  test('empty note saves as null', () async {
    final data = await prepared(5000);
    when(() => repository.stop(
      stopAtMs: 5000,
      note: null,
      selection: null,
    )).thenAnswer((_) async => _session());

    await container.read(stopFlowControllerProvider.notifier).save(
      data: data,
      note: '  ',
    );

    verify(() => repository.stop(
      stopAtMs: 5000,
      note: null,
      selection: null,
    )).called(1);
  });

  test('invalid transition maps to alreadyEnded', () async {
    final data = await prepared(5000);
    when(() => repository.stop(
      stopAtMs: 5000,
      note: null,
      selection: null,
    )).thenThrow(const InvalidTransitionException(from: 'none', action: 'stop'));

    final result = await container
        .read(stopFlowControllerProvider.notifier)
        .save(data: data);

    expect(result, StopResult.alreadyEnded);
  });

  test('double save is ignored while first save is in progress', () async {
    final data = await prepared(5000);
    final completer = Completer<Session>();
    when(() => repository.stop(
      stopAtMs: 5000,
      note: null,
      selection: null,
    )).thenAnswer((_) => completer.future);
    final controller = container.read(stopFlowControllerProvider.notifier);

    final first = controller.save(data: data);
    final second = await controller.save(data: data);
    expect(second, StopResult.busy);
    completer.complete(_session());
    expect(await first, StopResult.saved);
    verify(() => repository.stop(
      stopAtMs: 5000,
      note: null,
      selection: null,
    )).called(1);
  });

  test('discard calls repository and clears draft', () async {
    when(repository.discard).thenAnswer((_) async {});
    container.read(focusNoteDraftProvider.notifier).set('draft');

    await container.read(stopFlowControllerProvider.notifier).discard();

    verify(repository.discard).called(1);
    expect(container.read(focusNoteDraftProvider), isEmpty);
  });
}
