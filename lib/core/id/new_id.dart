import 'package:uuid/uuid.dart';

/// Generates a new UUID v4 string used as a primary key.
///
/// IDs are always supplied by callers; the drift tables have no column
/// defaults for ids.
String newId() => const Uuid().v4();
