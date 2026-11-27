import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../../domain/stats_range.dart';
import '../../domain/stats_range_selection.dart';

/// The current study day, reused from T-14's study-day window (A2).
///
/// The window provider also rolls the day over at the day end, so a screen
/// left open overnight keeps a correct "today".
final todayStudyDayProvider = Provider<DateOnly>((ref) {
  return ref.watch(currentStudyDayWindowProvider).date;
});

/// The raw Stats selection, initialised to Day = today on a cold start (A1).
///
/// No persistence: a new app process (or a new [ProviderContainer]) always
/// begins on Day = today. [effectiveStatsSelectionProvider] applies the
/// future clamp whenever today or the day-start setting changes.
final statsSelectionProvider =
    NotifierProvider<StatsSelectionNotifier, StatsSelection>(
      StatsSelectionNotifier.new,
    );

/// Mode and date navigation for the Stats screen (A3-A6).
final class StatsSelectionNotifier extends Notifier<StatsSelection> {
  @override
  StatsSelection build() {
    return StatsSelection(
      kind: StatsRangeKind.day,
      selectedDate: ref.read(todayStudyDayProvider),
    );
  }

  /// Switches the mode and keeps the selected date, then clamps to today
  /// (A5, A6).
  void setMode(StatsRangeKind mode) {
    final StatsSelection next = _clamped().withMode(mode);
    if (next != state) state = next;
  }

  /// Jumps to the current study day while keeping the selected mode.
  ///
  /// Used by the empty range's "Go to today" action so a past range never
  /// leaves the user with no way back except arrow taps.
  void goToToday() {
    final StatsSelection next = StatsSelection(
      kind: state.kind,
      selectedDate: _today,
    );
    if (next != state) state = next;
  }

  /// Moves one range back; previous is unlimited (A3, A4).
  void previous() {
    final StatsSelection next = _clamped().shifted(-1);
    if (next != state) state = next;
  }

  /// Moves one range forward, or does nothing when the range already reaches
  /// today (A3, A4).
  void next() {
    final StatsSelection current = _clamped();
    if (!current.canGoNext(_today)) return;
    final StatsSelection next = current.shifted(1);
    if (next != state) state = next;
  }

  StatsSelection _clamped() => state.clampedTo(_today);

  DateOnly get _today => ref.read(todayStudyDayProvider);
}

/// The selection actually shown and queried: the raw selection clamped to the
/// current study day (A5).
final effectiveStatsSelectionProvider = Provider<StatsSelection>((ref) {
  final StatsSelection raw = ref.watch(statsSelectionProvider);
  final DateOnly today = ref.watch(todayStudyDayProvider);
  return raw.clampedTo(today);
});
