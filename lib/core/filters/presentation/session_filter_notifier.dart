import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/session_filter.dart';

/// The screen a filter belongs to (ticket T-33, decision D13).
///
/// Log and Stats keep independent filters: narrowing one never narrows the
/// other, so switching tabs does not silently change what a screen shows.
enum FilterTarget {
  /// The Log screen (plan, subject and date range).
  log,

  /// The Stats screen (plan or subject, no date range).
  stats,
}

/// The Log screen's filter; starts empty on every cold start (decision D14).
final NotifierProvider<SessionFilterNotifier, SessionFilter> logFilterProvider =
    NotifierProvider<SessionFilterNotifier, SessionFilter>(
      SessionFilterNotifier.new,
    );

/// The Stats screen's filter; starts empty on every cold start (D14).
final NotifierProvider<SessionFilterNotifier, SessionFilter> statsFilterProvider =
    NotifierProvider<SessionFilterNotifier, SessionFilter>(
      SessionFilterNotifier.new,
    );

/// Returns the filter provider for [target] (decision D13).
NotifierProvider<SessionFilterNotifier, SessionFilter> filterProviderFor(
  FilterTarget target,
) {
  return switch (target) {
    FilterTarget.log => logFilterProvider,
    FilterTarget.stats => statsFilterProvider,
  };
}

/// Mutations for one screen's [SessionFilter] (ticket T-33).
///
/// The notifier never resolves stale plan/subject ids: dropping an id that
/// no longer exists is a read-time concern of the resolved provider (D14),
/// so a temporary empty repository can never wipe the user's selection.
final class SessionFilterNotifier extends Notifier<SessionFilter> {
  @override
  SessionFilter build() => SessionFilter();

  /// Replaces any scope with [planId].
  void selectPlan(String planId) {
    final SessionFilter next = state.withPlan(planId);
    if (next != state) state = next;
  }

  /// Replaces any scope with [subjectId].
  void selectSubject(String subjectId) {
    final SessionFilter next = state.withSubject(subjectId);
    if (next != state) state = next;
  }

  /// Removes the plan/subject scope, keeping any date range.
  void clearScope() {
    final SessionFilter next = state.withoutScope();
    if (next != state) state = next;
  }

  /// Sets the inclusive study-day range [from]..[to], keeping the scope.
  void setDateRange(DateTime from, DateTime to) {
    final SessionFilter next = state.withDateRange(from, to);
    if (next != state) state = next;
  }

  /// Removes the date range, keeping the scope.
  void clearDateRange() {
    final SessionFilter next = state.withoutDateRange();
    if (next != state) state = next;
  }

  /// Removes every filter.
  void clearAll() {
    if (!state.isEmpty) state = SessionFilter();
  }
}
