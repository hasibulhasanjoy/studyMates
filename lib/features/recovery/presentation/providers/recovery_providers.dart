import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/data/drift_recovery_repository.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/domain/recovery_rules.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

/// Copy shown when a save fails for a reason other than a §15 rule.
const String kSetEndTimeSaveError = "Couldn't save. Please try again.";

/// Copy shown when the session stream itself fails.
const String kSetEndTimeLoadError =
    "Couldn't load this session. Please try again.";

/// Copy shown when a discard fails for a reason other than a §15 rule.
const String kSetEndTimeDiscardError =
    "Couldn't discard. Please try again.";

/// The friendly state for a missing or already finished session.
const String kSetEndTimeUnavailableMessage =
    'This session is already finished.';

/// Builds the Drift-backed [RecoveryRepository] for the Set end time screen.
final recoveryRepositoryProvider = Provider<RecoveryRepository>((ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final SettingsRepository settings = ref.watch(settingsRepositoryProvider);
  final Clock clock = ref.watch(clockProvider);
  final ZoneRules zone = ref.watch(zoneRulesProvider);
  return DriftRecoveryRepository(db, settings, clock, zone: zone);
});

/// The phase of the Set end time screen (ticket T-25).
enum SetEndTimeStatus {
  /// Waiting for the first session emission.
  loading,

  /// An active session is loaded and can be recovered.
  ready,

  /// The session is missing or already finished; show the friendly state.
  unavailable,

  /// The session stream failed; show an error with retry.
  error,

  /// Recovery finished; the screen must close.
  saved,

  /// The session was discarded; the screen must close.
  discarded,
}

/// The live preview of recovering with the selected end time.
final class RecoveryPreview {
  /// Creates a preview.
  const RecoveryPreview({
    required this.durationMs,
    required this.studyDay,
    this.errorMessage,
    this.errorCode,
  });

  /// The duration the recovered session would have, or 0 when invalid.
  final int durationMs;

  /// The study day the session would count toward.
  final DateOnly studyDay;

  /// The exact §15 message when the end time is invalid.
  final String? errorMessage;

  /// The validation code behind [errorMessage], for tests.
  final ValidationCode? errorCode;

  /// Whether this end time can be saved.
  bool get isValid => errorMessage == null;
}

/// Immutable state of the Set end time screen (ticket T-25).
final class SetEndTimeState {
  /// Creates a state.
  const SetEndTimeState({
    required this.status,
    this.details,
    this.selectedEndAt,
    this.preview,
    this.inFlight = false,
    this.failureMessage,
    this.errorMessage,
    this.outcome,
  });

  /// The initial loading state.
  const SetEndTimeState.loading()
    : this(status: SetEndTimeStatus.loading);

  /// Current phase.
  final SetEndTimeStatus status;

  /// The active session and its display data, or null outside [ready].
  final RecoverySessionDetails? details;

  /// The selected end time, UTC epoch milliseconds.
  final int? selectedEndAt;

  /// The preview for [selectedEndAt], or null before loading.
  final RecoveryPreview? preview;

  /// True while a recover/discard call is running.
  final bool inFlight;

  /// A transient snackbar message from a failed attempt.
  final String? failureMessage;

  /// The stream failure shown by the error state.
  final String? errorMessage;

  /// The result of a successful recovery.
  final RecoveryOutcome? outcome;

  /// True when Save can run: ready, idle and a valid preview.
  bool get canSave =>
      status == SetEndTimeStatus.ready &&
      details != null &&
      selectedEndAt != null &&
      preview != null &&
      preview!.isValid &&
      !inFlight;

  /// Returns a copy with the given fields replaced.
  SetEndTimeState copyWith({
    SetEndTimeStatus? status,
    Object? details = _unset,
    Object? selectedEndAt = _unset,
    Object? preview = _unset,
    bool? inFlight,
    Object? failureMessage = _unset,
    Object? errorMessage = _unset,
    Object? outcome = _unset,
  }) {
    return SetEndTimeState(
      status: status ?? this.status,
      details: identical(details, _unset)
          ? this.details
          : details as RecoverySessionDetails?,
      selectedEndAt: identical(selectedEndAt, _unset)
          ? this.selectedEndAt
          : selectedEndAt as int?,
      preview: identical(preview, _unset)
          ? this.preview
          : preview as RecoveryPreview?,
      inFlight: inFlight ?? this.inFlight,
      failureMessage: identical(failureMessage, _unset)
          ? this.failureMessage
          : failureMessage as String?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      outcome: identical(outcome, _unset)
          ? this.outcome
          : outcome as RecoveryOutcome?,
    );
  }

  static const Object _unset = Object();
}

/// Drives one Set end time screen for [sessionId] (ticket T-25).
final class SetEndTimeController extends Notifier<SetEndTimeState> {
  /// Creates the controller for [sessionId].
  SetEndTimeController(this.sessionId);

  /// The session being recovered.
  final String sessionId;

  late final RecoveryRepository _repo;
  late final ZoneRules _zone;
  late final Clock _clock;
  late final int _dayStartMinutes;

  StreamSubscription<RecoverySessionDetails?>? _subscription;

  /// True once saved/discarded (or found unavailable after a race), so late
  /// stream emissions cannot overwrite the terminal state.
  bool _terminal = false;

  @override
  SetEndTimeState build() {
    _repo = ref.read(recoveryRepositoryProvider);
    _zone = ref.read(zoneRulesProvider);
    _clock = ref.read(clockProvider);
    _dayStartMinutes = ref.read(dayStartMinutesProvider);
    _subscribe();
    ref.onDispose(() {
      unawaited(_subscription?.cancel());
      _subscription = null;
    });
    return const SetEndTimeState.loading();
  }

  /// Restarts the session stream after a load error.
  void retry() {
    if (_terminal) return;
    state = const SetEndTimeState.loading();
    _subscribe();
  }

  /// The session's default end: the exact pause time when paused, otherwise
  /// now floored to the minute.
  int? defaultEndAt() {
    final RecoverySessionDetails? details = state.details;
    if (details == null) return null;
    return RecoveryRules.defaultEndAt(
      status: details.session.status,
      segments: details.session.segments,
      now: _clock(),
    );
  }

  /// Keeps the selected time of day and replaces the date.
  void setDate(DateOnly date) {
    final int? selected = state.selectedEndAt;
    final RecoverySessionDetails? details = state.details;
    if (selected == null || details == null || state.inFlight) return;
    final DateTime wall = _zone.toWallClock(selected);
    if (DateOnly.fromWallClock(wall) == date) return;
    final int minuteOfDay = wall.hour * 60 + wall.minute;
    _select(_zone.fromWallClock(date, minuteOfDay));
  }

  /// Keeps the selected date and replaces the time of day, minute precision.
  void setTimeOfDay(int minuteOfDay) {
    assert(minuteOfDay >= 0 && minuteOfDay <= 1439);
    final int? selected = state.selectedEndAt;
    final RecoverySessionDetails? details = state.details;
    if (selected == null || details == null || state.inFlight) return;
    final DateTime wall = _zone.toWallClock(selected);
    _select(
      _zone.fromWallClock(DateOnly.fromWallClock(wall), minuteOfDay),
    );
  }

  /// Completes a paused session at its exact stored pause time.
  Future<void> finishNow() async {
    final RecoverySessionDetails? details = state.details;
    if (details == null || state.inFlight) return;
    final int endAt = RecoveryRules.defaultEndAt(
      status: details.session.status,
      segments: details.session.segments,
      now: _clock(),
    );
    _select(endAt);
    await save();
  }

  /// Saves the recovery with [selectedEndAt].
  Future<void> save() async {
    final RecoverySessionDetails? details = state.details;
    final int? endAt = state.selectedEndAt;
    if (details == null || endAt == null || state.inFlight) return;
    if (state.preview == null || !state.preview!.isValid) return;

    state = state.copyWith(
      inFlight: true,
      failureMessage: null,
      errorMessage: null,
    );
    try {
      final RecoveryOutcome outcome = await _repo.recover(sessionId, endAt);
      if (!ref.mounted) return;
      _terminal = true;
      state = state.copyWith(
        status: SetEndTimeStatus.saved,
        outcome: outcome,
        inFlight: false,
      );
    } on RecoveryException catch (error) {
      if (!ref.mounted) return;
      if (_isGone(error.code)) {
        _terminal = true;
        state = state.copyWith(
          status: SetEndTimeStatus.unavailable,
          inFlight: false,
          failureMessage: null,
        );
        return;
      }
      state = state.copyWith(
        inFlight: false,
        failureMessage: _messageFor(error.code, error.conflict),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        inFlight: false,
        failureMessage: kSetEndTimeSaveError,
      );
    }
  }

  /// Deletes the session and its time.
  Future<void> discard() async {
    if (state.inFlight || state.details == null) return;
    state = state.copyWith(
      inFlight: true,
      failureMessage: null,
      errorMessage: null,
    );
    try {
      await _repo.discard(sessionId);
      if (!ref.mounted) return;
      _terminal = true;
      state = state.copyWith(
        status: SetEndTimeStatus.discarded,
        inFlight: false,
      );
    } on RecoveryException catch (error) {
      if (!ref.mounted) return;
      if (_isGone(error.code)) {
        _terminal = true;
        state = state.copyWith(
          status: SetEndTimeStatus.unavailable,
          inFlight: false,
          failureMessage: null,
        );
        return;
      }
      state = state.copyWith(
        inFlight: false,
        failureMessage: _messageFor(error.code, error.conflict),
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        inFlight: false,
        failureMessage: kSetEndTimeDiscardError,
      );
    }
  }

  void _subscribe() {
    unawaited(_subscription?.cancel());
    _subscription = _repo.watch(sessionId).listen(
      _onDetails,
      onError: _onStreamError,
    );
  }

  void _onDetails(RecoverySessionDetails? details) {
    if (!ref.mounted || _terminal) return;
    // A successful save completes the session, which makes the stream emit
    // null before `recover` returns. Do not flash the unavailable state.
    if (state.inFlight) return;
    if (details == null) {
      state = const SetEndTimeState(
        status: SetEndTimeStatus.unavailable,
      );
      return;
    }
    if (state.details == null) {
      final int endAt = RecoveryRules.defaultEndAt(
        status: details.session.status,
        segments: details.session.segments,
        now: _clock(),
      );
      state = SetEndTimeState(
        status: SetEndTimeStatus.ready,
        details: details,
        selectedEndAt: endAt,
        preview: _preview(details, endAt),
      );
      return;
    }
    final int? selected = state.selectedEndAt;
    state = state.copyWith(
      status: SetEndTimeStatus.ready,
      details: details,
      preview: selected == null ? null : _preview(details, selected),
    );
  }

  void _onStreamError(Object error, StackTrace stackTrace) {
    if (!ref.mounted || _terminal || state.inFlight) return;
    state = state.copyWith(
      status: SetEndTimeStatus.error,
      errorMessage: kSetEndTimeLoadError,
    );
  }

  void _select(int endAt) {
    final RecoverySessionDetails? details = state.details;
    if (details == null) return;
    state = state.copyWith(
      selectedEndAt: endAt,
      preview: _preview(details, endAt),
      failureMessage: null,
    );
  }

  RecoveryPreview _preview(RecoverySessionDetails details, int endAt) {
    final int nowMs = _clock();
    final DateOnly studyDay = StudyDay.studyDayOf(
      details.session.startedAt,
      _dayStartMinutes,
      _zone,
    );
    final RecoveryResult result = RecoveryRules.plan(
      status: details.session.status,
      segments: details.session.segments,
      startedAt: details.session.startedAt,
      endAt: endAt,
      now: nowMs,
      others: details.others,
    );
    if (result is RecoveryPlanned) {
      return RecoveryPreview(
        durationMs: result.durationMs,
        studyDay: studyDay,
      );
    }
    final RecoveryRejected rejected = result as RecoveryRejected;
    return RecoveryPreview(
      durationMs: 0,
      studyDay: studyDay,
      errorMessage: _messageFor(rejected.code, rejected.conflict),
      errorCode: rejected.code,
    );
  }

  String _messageFor(ValidationCode code, OccupiedRange? conflict) {
    if (code == ValidationCode.eOverlap && conflict != null) {
      return buildOverlapIssue(
        conflict,
        nowMs: _clock(),
        zone: _zone,
      ).message;
    }
    return code.template;
  }

  bool _isGone(ValidationCode code) =>
      code == ValidationCode.eNotFound ||
      code == ValidationCode.eSessionNotActive;
}

/// Controller of the Set end time screen for one session id.
final setEndTimeControllerProvider = NotifierProvider.autoDispose
    .family<SetEndTimeController, SetEndTimeState, String>(
  SetEndTimeController.new,
);