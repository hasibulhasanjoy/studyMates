import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/study_day.dart';
import '../../../core/domain/time/zone_rules.dart';
import 'log_session_item.dart';

/// One study-day group of the Log list: its date, its rows and its total.
final class LogDayGroup {
  /// Creates a group; [items] is copied into an unmodifiable list.
  LogDayGroup({
    required this.studyDay,
    required List<LogSessionItem> items,
    required this.total,
  }) : items = List.unmodifiable(items);

  /// The study day the group belongs to (functional spec §11).
  final DateOnly studyDay;

  /// Rows of the group, newest first (decision D7).
  final List<LogSessionItem> items;

  /// Sum of the rows that count toward the day total (decision D3).
  final Duration total;

  @override
  String toString() => 'LogDayGroup($studyDay, ${items.length} items, $total)';
}

/// Groups log rows into study days (ticket T-19, functional spec §11).
///
/// Pure: day attribution is computed at read time from `started_at` and the
/// current `day_start_minutes` setting; nothing day-related is stored, so
/// changing the setting regroups the same rows (decision D16).
abstract final class LogGrouper {
  /// Groups [items] into study days, newest day first.
  ///
  /// When [hasMore] is true the caller has an extra lookahead row that is
  /// not part of [items], so the oldest group might be incomplete and its
  /// total wrong: that group is dropped (decision D11). The lookahead row
  /// itself never reaches this method.
  static List<LogDayGroup> group(
    List<LogSessionItem> items, {
    required int dayStartMinutes,
    required ZoneRules zone,
    required bool hasMore,
  }) {
    final Map<DateOnly, List<LogSessionItem>> byDay =
        <DateOnly, List<LogSessionItem>>{};
    for (final LogSessionItem item in items) {
      final DateOnly day = StudyDay.studyDayOf(
        item.session.startedAt,
        dayStartMinutes,
        zone,
      );
      byDay.putIfAbsent(day, () => <LogSessionItem>[]).add(item);
    }

    final List<DateOnly> days = byDay.keys.toList()
      ..sort((DateOnly a, DateOnly b) => b.compareTo(a));
    if (hasMore && days.isNotEmpty) {
      days.removeLast();
    }

    return <LogDayGroup>[
      for (final DateOnly day in days) _groupOf(day, byDay[day]!),
    ];
  }

  static LogDayGroup _groupOf(DateOnly day, List<LogSessionItem> items) {
    final List<LogSessionItem> sorted = List<LogSessionItem>.of(items)
      ..sort((LogSessionItem a, LogSessionItem b) {
        final int byStart = b.session.startedAt.compareTo(a.session.startedAt);
        if (byStart != 0) return byStart;
        // Deterministic tie-break for rows started at the same instant.
        return b.session.id.compareTo(a.session.id);
      });

    Duration total = Duration.zero;
    for (final LogSessionItem item in sorted) {
      if (item.countsTowardDayTotal) total += item.activeDuration;
    }

    return LogDayGroup(studyDay: day, items: sorted, total: total);
  }
}
