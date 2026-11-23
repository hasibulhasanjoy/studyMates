import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../features/settings/presentation/settings_providers.dart';
import '../../data/timer_providers.dart';
import '../../domain/stop_summary.dart';
import '../../domain/timer_exceptions.dart';
import '../../domain/timer_repository.dart';
import '../timer_providers.dart';
import 'focus_note_draft_provider.dart';

final stopFlowControllerProvider =
    NotifierProvider<StopFlowController, bool>(StopFlowController.new);

enum StopResult { saved, alreadyEnded, failed, busy }

class StopFlowController extends Notifier<bool> {
  @override
  bool build() => false;

  StopSummaryData prepare(int stopAtMs) {
    final session = ref.read(activeSessionProvider).asData?.value;
    if (session == null) {
      throw StateError('There is no active session to stop.');
    }
    return buildStopSummary(
      segments: session.segments,
      stopAtMs: stopAtMs,
      minSessionSeconds: ref.read(minSessionSecondsProvider),
    );
  }

  Future<StopResult> save({
    required StopSummaryData data,
    String? note,
    PlanSubjectSelection? selection,
  }) async {
    if (state) return StopResult.busy;
    state = true;
    try {
      final trimmed = note?.trim();
      await ref.read(timerRepositoryProvider).stop(
        stopAtMs: data.stopAtMs,
        note: trimmed == null || trimmed.isEmpty ? null : trimmed,
        selection: selection,
      );
      ref.read(focusNoteDraftProvider.notifier).clear();
      return StopResult.saved;
    } on InvalidTransitionException {
      return StopResult.alreadyEnded;
    } catch (_) {
      return StopResult.failed;
    } finally {
      state = false;
    }
  }

  Future<void> discard() async {
    if (state) return;
    state = true;
    try {
      await ref.read(timerRepositoryProvider).discard();
      ref.read(focusNoteDraftProvider.notifier).clear();
    } finally {
      state = false;
    }
  }
}
