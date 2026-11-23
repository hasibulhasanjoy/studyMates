import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/timer_repository.dart';
import '../../domain/validation_error.dart';
import '../../../plans/domain/repository_exception.dart';
import '../../data/timer_providers.dart';
import 'start_selection_provider.dart';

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
  /// Returns [Started] on success, or [Rejected] with the §15 message for
  /// `E_ACTIVE_EXISTS` or the generic D11 message for any other error. Never
  /// navigates or vibrates.
  Future<StartResult> start() async {
    if (_isInProgress) {
      return const Rejected(
        code: 'E_ACTIVE_EXISTS',
        message: 'A session is already being started.',
      );
    }

    final target = _target;
    if (target == null) {
      return const Rejected(
        code: 'E_NO_TARGET',
        message: 'Couldn\'t start the session. Try again.',
      );
    }

    _isInProgress = true;
    try {
      await _repo.start(planId: target.plan.id, subjectId: target.subject?.id);
      return const Started();
    } on RepositoryException catch (e) {
      if (e.code == ValidationCode.eActiveExists) {
        return Rejected(code: e.code.code, message: e.message);
      }
      return const Rejected(
        code: 'E_UNKNOWN',
        message: 'Couldn\'t start the session. Try again.',
      );
    } catch (_) {
      return const Rejected(
        code: 'E_UNKNOWN',
        message: 'Couldn\'t start the session. Try again.',
      );
    } finally {
      _isInProgress = false;
    }
  }
}
