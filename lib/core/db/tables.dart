import 'package:drift/drift.dart';

import 'converters.dart';

/// Projects (spec §7.1).
@DataClassName('ProjectRow')
@TableIndex.sql(
  // Case-insensitive unique name; covers archived projects too
  // (deliberately no partial index, spec §7.2).
  'CREATE UNIQUE INDEX idx_projects_name_lower_unique ON projects (lower(name))',
)
class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get color => integer()();
  TextColumn get icon => text()();
  BoolColumn get isArchived =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Subjects (spec §7.1). `color` is null to inherit the project color.
@DataClassName('SubjectRow')
@TableIndex.sql(
  // Case-insensitive unique subject name per project; includes archived rows.
  'CREATE UNIQUE INDEX idx_subjects_project_name_lower_unique '
  'ON subjects (project_id, lower(name))',
)
class Subjects extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().references(Projects, #id,
      onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  IntColumn get color => integer().nullable()();
  BoolColumn get isArchived =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Study sessions (spec §7.1). Timestamps are UTC epoch milliseconds.
@DataClassName('SessionRow')
@TableIndex(name: 'idx_sessions_started_at', columns: {#startedAt})
@TableIndex(name: 'idx_sessions_status', columns: {#status})
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().references(Projects, #id,
      onDelete: KeyAction.restrict)();
  TextColumn get subjectId => text().nullable().references(Subjects, #id,
      onDelete: KeyAction.restrict)();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  TextColumn get status => text().map(const SessionStatusConverter())();
  TextColumn get source => text().map(const SessionSourceConverter())();
  TextColumn get note => text().nullable()();
  BoolColumn get needsReview =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Timed segments of a session (spec §7.1). `endAt` null means open.
@DataClassName('SegmentRow')
@TableIndex(name: 'idx_session_segments_session_start',
    columns: {#sessionId, #startAt})
@TableIndex(name: 'idx_session_segments_start_at', columns: {#startAt})
class SessionSegments extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text().references(Sessions, #id,
      onDelete: KeyAction.cascade)();
  IntColumn get startAt => integer()();
  IntColumn get endAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Key-value settings (spec §7.1). No seed rows here; defaults are T-06.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {key};
}

