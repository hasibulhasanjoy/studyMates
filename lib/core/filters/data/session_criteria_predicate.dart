import 'package:drift/drift.dart';

import '../../db/app_database.dart';
import '../domain/session_filter.dart';

/// Builds the WHERE predicate shared by the Log and Stats queries (T-33).
///
/// One implementation keeps the two screens in agreement: a subject wins over
/// a plan (decision D3), [SessionCriteria.startedFromMs] is inclusive and
/// [SessionCriteria.startedToMsExclusive] exclusive, both on
/// `sessions.started_at`. Callers AND this with their own bounds (the Stats
/// window, for example), so a filter can only narrow a read.
Expression<bool> buildSessionCriteriaPredicate(
  AppDatabase db,
  SessionCriteria criteria,
) {
  Expression<bool> predicate = const Constant<bool>(true);
  final String? subjectId = criteria.subjectId;
  final String? planId = criteria.planId;
  if (subjectId != null) {
    predicate = predicate & db.sessions.subjectId.equals(subjectId);
  } else if (planId != null) {
    predicate = predicate & db.sessions.planId.equals(planId);
  }
  final int? fromMs = criteria.startedFromMs;
  if (fromMs != null) {
    predicate = predicate & db.sessions.startedAt.isBiggerOrEqualValue(fromMs);
  }
  final int? toMs = criteria.startedToMsExclusive;
  if (toMs != null) {
    predicate = predicate & db.sessions.startedAt.isSmallerThanValue(toMs);
  }
  return predicate;
}
