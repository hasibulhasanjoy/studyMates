import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/timer_repository.dart';
import '../../domain/validation_error.dart';
import '../../../plans/domain/repository_exception.dart';
import '../../data/timer_providers.dart';
import 'start_selection_provider.dart';

/// Fallback copy for unexpected failures (decision D11).
const String _genericStartMessage = 'Couldn\'t start the session. Try again.';

/// The plan or subject disappeared while the timer screen was open.
const String _startNotFoundMessage =
    'The selected plan or subject no longer exists.';

/// §15 `E_OVERLAP` uses `{date}`, `{start}` and `{end}` placeholders, which a
/// start cannot fill, so it gets fixed copy naming the conflict.
const String _startOverlapMessage = 'This time conflicts with another session.';

/// Maps a repository [code] to the message the Today screen shows.
///
/// Returns null for codes this flow does not expect, so the caller falls back
/// to [_genericStartMessage].
String? _knownStartErrorMessage(ValidationCode code) => switch (code) {
  ValidationCode.eActiveExists => ValidationCode.eActiveExists.template,
  ValidationCode.eNotFound => _startNotFoundMessage,
  ValidationCode.eOverlap => _startOverlapMessage,
  ValidationCode.ePlanArchived => ValidationCode.ePlanArchived.template,
  ValidationCode.eSubjectArchived => ValidationCode.eSubjectArchived.template,
  ValidationCode.eSubjectPlanMismatch =>
    ValidationCode.eSubjectPlanMismatch.template,
  _ => null,
};

/// Result of starting a session: either started or rejected with a code and
/// message (decision D11).
sealed class StartResult {
  const StartResult();
}

/// The session was started successfully.
final class Started extends StartResult {
  const Started();
}

/// The start was rejected; [code] and [message] come from §15 or D11.
final class Rejected extends StartResult {
  const Rejected({required this.code, required this.message});

  final String code;
  final String message;
}

/// Controls the Start action on the Today screen.
///
/// Guards against double-tap, calls [TimerRepository.start], maps errors to a
/// [StartResult], and never navigates or vibrates (decision D12).
final startSessionControllerProvider =
    Provider.autoDispose<StartSessionController>((ref) {
      final target = ref.watch(startTargetProvider);
      final repo = ref.watch(timerRepositoryProvider);
      return StartSessionController(target, repo);
    });

class StartSessionController {
  StartSessionController(this._target, this._repo);

  final StartTarget? _target;
  final TimerRepository _repo;

  bool _isInProgress = false;

  /// Whether a start call is currently in flight.
  bool get isInProgress => _isInProgress;

  /// Starts a session with the resolved plan/subject target.
  ///
  /// Returns [Started] on success, or [Rejected] with a specific message for
  /// every repository error the user can act on (`E_ACTIVE_EXISTS`,
  /// `E_NOT_FOUND`, `E_OVERLAP`, `E_PLAN_ARCHIVED`, `E_SUBJECT_ARCHIVED` and
  /// `E_SUBJECT_PLAN_MISMATCH`). Unexpected failures keep the generic D11
  /// message. Never navigates or vibrates.
  Future<StartResult> start() async {
    if (_isInProgress) {
      return const Rejected(
        code: 'E_ACTIVE_EXISTS',
        message: 'A session is already being started.',
      );
    }

    final target = _target;
    if (target == null) {
      return const Rejected(code: 'E_NO_TARGET', message: _genericStartMessage);
    }

    _isInProgress = true;
    try {
      await _repo.start(planId: target.plan.id, subjectId: target.subject?.id);
      return const Started();
    } on RepositoryException catch (e) {
      final String? message = _knownStartErrorMessage(e.code);
      if (message == null) {
        return const Rejected(code: 'E_UNKNOWN', message: _genericStartMessage);
      }
      return Rejected(code: e.code.code, message: message);
    } catch (_) {
      return const Rejected(code: 'E_UNKNOWN', message: _genericStartMessage);
    } finally {
      _isInProgress = false;
    }
  }
}
