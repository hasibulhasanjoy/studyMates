import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';

import 'csv_encoder.dart';
import 'log_export_item.dart';

/// Turns completed logs into the T-35 CSV document.
///
/// Pure Dart. Selection (D1), ordering (D2), local time formatting (D3),
/// minute formatting (D4), empty values (D6) and spreadsheet formula safety
/// (D9) all live here; [CsvEncoder] owns quoting, CRLF and the BOM.
abstract final class LogExportBuilder {
  /// The exact header row required by FR-SET-6, in order.
  static const List<String> exportHeader = <String>[
    'session_id',
    'plan',
    'subject',
    'started_at',
    'ended_at',
    'duration_minutes',
    'paused_minutes',
    'note',
    'source',
  ];

  /// Completed rows, oldest first, with `started_at`/`id` as the sort key.
  ///
  /// RUNNING and PAUSED sessions are dropped defensively even though the
  /// repository already filters them (D1).
  static List<LogExportItem> exportableItems(List<LogExportItem> items) {
    return <LogExportItem>[
      for (final LogExportItem item in items)
        if (item.session.status == SessionStatus.completed) item,
    ];
  }

  /// Builds the full CSV text (header plus one row per completed session).
  ///
  /// [toLocal] converts UTC epoch milliseconds to a [DateTime] whose calendar
  /// fields are the device-local wall clock (the app passes
  /// `ZoneRules.toWallClock`). [nowMs] is only needed for an open segment;
  /// completed sessions have none.
  static String build(
    List<LogExportItem> items, {
    required DateTime Function(int) toLocal,
    required int nowMs,
  }) {
    final List<LogExportItem> sorted = exportableItems(items)
      ..sort(_compareByStartThenId);
    final List<List<String?>> rows = <List<String?>>[];
    for (final LogExportItem item in sorted) {
      final Session session = item.session;
      final Duration active = sessionDuration(session.segments, nowMs);
      // A COMPLETED session always has endedAt (I4); the fallback only keeps a
      // corrupt row exportable instead of throwing.
      final int endedAtMs = session.endedAt ?? session.startedAt;
      final int pausedMs = endedAtMs - session.startedAt - active.inMilliseconds;
      rows.add(<String?>[
        session.id,
        _formulaSafe(item.planName),
        _formulaSafe(item.subjectName ?? ''),
        formatLocalIso(toLocal(session.startedAt)),
        formatLocalIso(toLocal(endedAtMs)),
        formatMinutes(active.inMilliseconds),
        formatMinutes(pausedMs < 0 ? 0 : pausedMs),
        _formulaSafe(session.note ?? ''),
        _sourceLabel(session.source),
      ]);
    }
    return CsvEncoder.encodeDocument(exportHeader, rows);
  }

  /// Formats [local] as `yyyy-MM-ddTHH:mm:ss` by manual zero-padding.
  ///
  /// Deliberately avoids `intl`/`DateFormat`: a Bangla locale could emit
  /// Bengali digits, and the export must stay machine-readable (D3). Only the
  /// calendar fields of [local] are read, so a UTC-carrier wall-clock value
  /// works too.
  static String formatLocalIso(DateTime local) {
    final String year = local.year.toString().padLeft(4, '0');
    return '$year-${_twoDigits(local.month)}-${_twoDigits(local.day)}'
        'T${_twoDigits(local.hour)}:${_twoDigits(local.minute)}'
        ':${_twoDigits(local.second)}';
  }

  /// Formats milliseconds as decimal minutes with exactly two decimals (D4).
  static String formatMinutes(int milliseconds) {
    return (milliseconds / 60000).toStringAsFixed(2);
  }

  static int _compareByStartThenId(LogExportItem a, LogExportItem b) {
    final int byStart = a.session.startedAt.compareTo(b.session.startedAt);
    if (byStart != 0) return byStart;
    return a.session.id.compareTo(b.session.id);
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  /// Prevents Excel/Sheets from evaluating free text as a formula (D9).
  ///
  /// Only the free-text columns (`plan`, `subject`, `note`) go through this;
  /// ids, timestamps, numbers and `source` are left untouched. The apostrophe
  /// is visible in a spreadsheet cell, which is the accepted trade-off.
  static String _formulaSafe(String value) {
    if (value.isEmpty) return value;
    final String first = value.substring(0, 1);
    if (first == '=' || first == '+' || first == '-' || first == '@') {
      return "'$value";
    }
    return value;
  }

  static String _sourceLabel(SessionSource source) {
    return switch (source) {
      SessionSource.timer => 'TIMER',
      SessionSource.manual => 'MANUAL',
    };
  }
}
