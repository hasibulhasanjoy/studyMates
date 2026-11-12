library;

import 'plan.dart';

/// A [Plan] plus its count of non-archived subjects.
///
/// Used by [PlanRepository.watchPlansWithSubjectCount] so the Library screen
/// can show a subject count in one query without N+1 reads.
final class PlanWithSubjectCount {
  const PlanWithSubjectCount({required this.plan, required this.subjectCount});

  /// The plan entity.
  final Plan plan;

  /// Number of non-archived subjects belonging to this plan.
  final int subjectCount;

  @override
  bool operator ==(Object other) =>
      other is PlanWithSubjectCount &&
      plan == other.plan &&
      subjectCount == other.subjectCount;

  @override
  int get hashCode => Object.hash(plan, subjectCount);

  @override
  String toString() =>
      'PlanWithSubjectCount($plan, subjectCount=$subjectCount)';
}
