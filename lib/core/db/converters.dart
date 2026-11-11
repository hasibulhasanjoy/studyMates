import 'package:drift/drift.dart';

/// Status of a study session.
///
/// Stored in the database as the exact uppercase strings below.
enum SessionStatus {
  running,
  paused,
  completed;

  /// The exact string persisted in the `status` column.
  String get storedValue => name.toUpperCase();

  /// Parses a stored string, failing loudly on unknown values.
  static SessionStatus fromStored(String value) {
    for (final status in SessionStatus.values) {
      if (status.storedValue == value) return status;
    }
    throw ArgumentError.value(
      value,
      'status',
      'Unknown stored SessionStatus string',
    );
  }
}

/// Where a study session came from.
///
/// Stored in the database as the exact uppercase strings below.
enum SessionSource {
  timer,
  manual;

  /// The exact string persisted in the `source` column.
  String get storedValue => name.toUpperCase();

  /// Parses a stored string, failing loudly on unknown values.
  static SessionSource fromStored(String value) {
    for (final source in SessionSource.values) {
      if (source.storedValue == value) return source;
    }
    throw ArgumentError.value(
      value,
      'source',
      'Unknown stored SessionSource string',
    );
  }
}

/// Stores [SessionStatus] as the exact uppercase strings
/// (`RUNNING`, `PAUSED`, `COMPLETED`); fails loudly on unknown strings.
class SessionStatusConverter extends TypeConverter<SessionStatus, String> {
  const SessionStatusConverter();

  @override
  String toSql(SessionStatus value) => value.storedValue;

  @override
  SessionStatus fromSql(String fromDb) => SessionStatus.fromStored(fromDb);
}

/// Stores [SessionSource] as the exact uppercase strings
/// (`TIMER`, `MANUAL`); fails loudly on unknown strings.
class SessionSourceConverter extends TypeConverter<SessionSource, String> {
  const SessionSourceConverter();

  @override
  String toSql(SessionSource value) => value.storedValue;

  @override
  SessionSource fromSql(String fromDb) => SessionSource.fromStored(fromDb);
}
