@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/presentation/providers/recovery_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/tz_zone_rules.dart';

/// Tuesday 10 November 2026, UTC.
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

  Object? recoverError;
  Object? discardError;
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
    if (recoverError != null) throw recoverError!;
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
    if (discardError != null) throw discardError!;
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

RecoverySessionDetails runningDetails({
  List<OccupiedRange> others = const <OccupiedRange>[],
}) {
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
      segments: <Segment>[
        Segment(id: 'a', startAt: start, endAt: null),
      ],
    ),
    planName: 'BCS',
    planColorArgb: 0xFF5B5BD6,
    subjectName: null,
    subjectColorArgb: null,
    others: others,
  );
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late FakeRecoveryRepository repo;
  late ProviderContainer container;
  late ProviderSubscription<SetEndTimeState> subscription;
  late SetEndTimeController controller;
  late int nowMs;

  setUp(() {
    repo = FakeRecoveryRepository();
    nowMs = at(11, 7);
    container = ProviderContainer(
      overrides: [
        recoveryRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(() => nowMs),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        dayStartMinutesProvider.overrideWithValue(240),
      ],
    );
    addTearDown(container.dispose);
  });

  void listen() {
    final provider = setEndTimeControllerProvider('s1');
    subscription = container.listen<SetEndTimeState>(
      provider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    controller = container.read(provider.notifier);
  }

  test('starts loading and becomes ready with the running default', () async {
    nowMs = at(10, 22, 45, 30);
    listen();
    expect(controller.state.status, SetEndTimeStatus.loading);

    repo.controller.add(runningDetails());

    final SetEndTimeState state = controller.state;
    expect(state.status, SetEndTimeStatus.ready);
    expect(state.details!.planName, 'BCS');
    expect(state.selectedEndAt, at(10, 22, 45));
    expect(state.preview!.durationMs, const Duration(hours: 2, minutes: 45).inMilliseconds);
    expect(state.preview!.studyDay, const DateOnly(2026, 11, 10));
    expect(state.canSave, isTrue);
  });

  test('a paused session defaults to its exact pause instant', () async {
    listen();
    repo.controller.add(pausedDetails());

    final SetEndTimeState state = controller.state;
    expect(state.selectedEndAt, pauseExact);
    expect(
      state.preview!.durationMs,
      const Duration(minutes: 70, seconds: 12, milliseconds: 345).inMilliseconds,
    );
    expect(controller.defaultEndAt(), pauseExact);
  });

  test('setDate keeps the time of day and drops sub-minute precision', () async {
    nowMs = at(11, 7);
    listen();
    repo.controller.add(pausedDetails());

    controller.setDate(const DateOnly(2026, 11, 11));

    expect(controller.state.selectedEndAt, at(11, 21, 30));
    expect(controller.state.preview!.errorCode, ValidationCode.eFuture);
    expect(controller.state.canSave, isFalse);
  });

  test('setTimeOfDay keeps the date and uses minute precision', () async {
    listen();
    repo.controller.add(pausedDetails());

    controller.setTimeOfDay(22 * 60);

    expect(controller.state.selectedEndAt, at(10, 22));
    expect(controller.state.preview!.isValid, isTrue);
    expect(
      controller.state.preview!.durationMs,
      const Duration(minutes: 100).inMilliseconds,
    );
  });

  test('an end before the start is exact §15 copy and blocks Save', () async {
    listen();
    repo.controller.add(pausedDetails());

    controller.setTimeOfDay(19 * 60);

    expect(
      controller.state.preview!.errorMessage,
      'End time must be after start time.',
    );
    expect(controller.state.canSave, isFalse);
    await controller.save();
    expect(repo.recoverCalls, 0);
  });

  test('an end in the future is exact §15 copy and blocks Save', () async {
    listen();
    repo.controller.add(pausedDetails());

    controller.setDate(const DateOnly(2026, 11, 12));

    expect(controller.state.preview!.errorMessage, 'Time cannot be in the future.');
    expect(controller.state.canSave, isFalse);
  });

  test('an overlap shows the formatted conflict and blocks Save', () async {
    listen();
    repo.controller.add(
      pausedDetails(
        others: <OccupiedRange>[
          OccupiedRange(
            sessionId: 'other',
            startedAt: at(10, 21, 20),
            endedAt: at(10, 22),
          ),
        ],
      ),
    );

    controller.setTimeOfDay(22 * 60);

    expect(
      controller.state.preview!.errorMessage,
      'This overlaps your session on Tue 10 Nov, 9:20 PM-10:00 PM.',
    );
    expect(controller.state.preview!.errorCode, ValidationCode.eOverlap);
    expect(controller.state.canSave, isFalse);
  });

  test('save passes the selected end and becomes saved', () async {
    repo.outcome = RecoveryOutcome(
      durationMs: const Duration(minutes: 70).inMilliseconds,
      endedAt: pauseExact,
      studyDay: const DateOnly(2026, 11, 10),
    );
    listen();
    repo.controller.add(pausedDetails());

    await controller.save();

    expect(repo.recoverCalls, 1);
    expect(repo.lastEndAt, pauseExact);
    expect(controller.state.status, SetEndTimeStatus.saved);
    expect(controller.state.outcome, repo.outcome);
    expect(controller.state.inFlight, isFalse);

    // A late null from the session stream must not overwrite the terminal state.
    repo.controller.add(null);
    expect(controller.state.status, SetEndTimeStatus.saved);
  });

  test('a save failure shows the exact message and keeps the selection', () async {
    final OccupiedRange conflict = OccupiedRange(
      sessionId: 'other',
      startedAt: at(10, 21, 20),
      endedAt: at(10, 22),
    );
    repo.recoverError = RecoveryException(
      ValidationCode.eOverlap,
      conflict: conflict,
    );
    listen();
    repo.controller.add(pausedDetails());
    controller.setTimeOfDay(22 * 60);

    await controller.save();

    expect(
      controller.state.failureMessage,
      'This overlaps your session on Tue 10 Nov, 9:20 PM-10:00 PM.',
    );
    expect(controller.state.status, SetEndTimeStatus.ready);
    expect(controller.state.selectedEndAt, at(10, 22));
    expect(controller.state.canSave, isTrue);
  });

  test('an unknown save failure uses the generic message', () async {
    repo.recoverError = StateError('disk');
    listen();
    repo.controller.add(pausedDetails());

    await controller.save();

    expect(controller.state.failureMessage, kSetEndTimeSaveError);
    expect(controller.state.status, SetEndTimeStatus.ready);
    expect(controller.state.details, isNotNull);
  });

  test('a session finished elsewhere turns into the unavailable state', () async {
    repo.recoverError = const RecoveryException(ValidationCode.eSessionNotActive);
    listen();
    repo.controller.add(pausedDetails());

    await controller.save();

    expect(controller.state.status, SetEndTimeStatus.unavailable);
    expect(controller.state.failureMessage, isNull);
  });

  test('double-tapping Save runs recover once', () async {
    repo.recoverGate = Completer<RecoveryOutcome>();
    repo.outcome = RecoveryOutcome(
      durationMs: 1,
      endedAt: pauseExact,
      studyDay: const DateOnly(2026, 11, 10),
    );
    listen();
    repo.controller.add(pausedDetails());

    final Future<void> first = controller.save();
    expect(controller.state.inFlight, isTrue);
    await controller.save();
    expect(repo.recoverCalls, 1);

    // The completion emits null while the call is still in flight.
    repo.controller.add(null);
    expect(controller.state.inFlight, isTrue);
    expect(controller.state.status, SetEndTimeStatus.ready);

    repo.recoverGate!.complete(repo.outcome);
    await first;
    expect(controller.state.status, SetEndTimeStatus.saved);
  });

  test('finishNow on a paused session saves the exact pause instant', () async {
    repo.outcome = RecoveryOutcome(
      durationMs: const Duration(minutes: 70).inMilliseconds,
      endedAt: pauseExact,
      studyDay: const DateOnly(2026, 11, 10),
    );
    listen();
    repo.controller.add(pausedDetails());

    await controller.finishNow();

    expect(repo.lastEndAt, pauseExact);
    expect(controller.state.status, SetEndTimeStatus.saved);
  });

  test('discard deletes the session state', () async {
    listen();
    repo.controller.add(pausedDetails());

    await controller.discard();

    expect(repo.discardCalls, 1);
    expect(controller.state.status, SetEndTimeStatus.discarded);
  });

  test('a discard failure uses the generic discard message', () async {
    repo.discardError = StateError('disk');
    listen();
    repo.controller.add(pausedDetails());

    await controller.discard();

    expect(controller.state.failureMessage, kSetEndTimeDiscardError);
    expect(controller.state.status, SetEndTimeStatus.ready);
    expect(controller.state.inFlight, isFalse);
  });

  test('a discard of an already finished session becomes unavailable', () async {
    repo.discardError = const RecoveryException(ValidationCode.eSessionNotActive);
    listen();
    repo.controller.add(pausedDetails());

    await controller.discard();

    expect(controller.state.status, SetEndTimeStatus.unavailable);
  });

  test('a null emission means the session is already finished', () async {
    listen();
    repo.controller.add(null);

    expect(controller.state.status, SetEndTimeStatus.unavailable);
    expect(controller.state.details, isNull);
  });

  test('a stream error can be retried and then loads', () async {
    listen();
    repo.controller.addError(StateError('boom'));

    expect(controller.state.status, SetEndTimeStatus.error);
    expect(controller.state.errorMessage, kSetEndTimeLoadError);

    controller.retry();
    expect(controller.state.status, SetEndTimeStatus.loading);

    repo.controller.add(pausedDetails());
    expect(controller.state.status, SetEndTimeStatus.ready);
  });
}