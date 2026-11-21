/// The result of the Subject Picker (T-13; functional spec FR-TMR-1, FR-SUB-5).
///
/// A session always needs a plan, so [planId] is required. The subject is
/// optional: [subjectId] is `null` for the "No subject" choice.
///
/// Pure Dart: no Flutter, no Riverpod and no database, so the picker logic
/// (and this value type) can be unit-tested directly and the whole selection
/// can be compared by value.
final class SubjectSelection {
  /// Creates a selection. [subjectId] is null for "No subject".
  const SubjectSelection({required this.planId, this.subjectId});

  /// The chosen plan id (required).
  final String planId;

  /// The chosen subject id, or `null` for "No subject".
  final String? subjectId;

  @override
  bool operator ==(Object other) =>
      other is SubjectSelection &&
      planId == other.planId &&
      subjectId == other.subjectId;

  @override
  int get hashCode => Object.hash(planId, subjectId);

  @override
  String toString() =>
      'SubjectSelection(planId: $planId, subjectId: $subjectId)';
}
