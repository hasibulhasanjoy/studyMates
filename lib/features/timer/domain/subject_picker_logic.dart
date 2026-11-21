/// Pure logic for the Subject Picker sheet (T-13; UI spec §5.3, functional spec
/// FR-TMR-1/8, FR-SUB-5).
///
/// No Flutter, no Riverpod and no database: every decision the picker makes
/// (what is visible, how it sorts, how search narrows it, what the Recent row
/// and the pre-selection contain) lives here so the widget only renders.
library;

import '../../plans/domain/plan.dart';
import '../../plans/domain/subject.dart';
import 'subject_selection.dart';

/// Maximum number of chips shown in the "Recent" row (decision D7).
const int kMaxRecentChips = 4;

/// A plan together with the subjects to show under it in the picker.
final class PickerPlanGroup {
  const PickerPlanGroup({
    required this.plan,
    required this.subjects,
    required this.showNoSubjectRow,
  });

  /// The plan (always non-archived).
  final Plan plan;

  /// The subjects to show, already filtered and sorted by name.
  final List<Subject> subjects;

  /// Whether the "No subject" row is offered under this plan.
  ///
  /// False only when the search matched subjects but not the plan name
  /// (decision D6).
  final bool showNoSubjectRow;

  @override
  bool operator ==(Object other) =>
      other is PickerPlanGroup &&
      plan == other.plan &&
      showNoSubjectRow == other.showNoSubjectRow &&
      _listEquals(subjects, other.subjects);

  @override
  int get hashCode =>
      Object.hash(plan, showNoSubjectRow, Object.hashAll(subjects));

  @override
  String toString() =>
      'PickerPlanGroup(${plan.name}, ${subjects.length} subjects, '
      'noSubject: $showNoSubjectRow)';
}

/// The immutable data the picker needs, combined from several providers.
///
/// [plans] and [subjects] are the non-archived lists the providers expose, but
/// the logic functions below still apply decision D4 defensively, so an
/// archived row in either list is simply ignored.
final class SubjectPickerData {
  const SubjectPickerData({
    required this.plans,
    required this.subjects,
    required this.recentSelections,
    required this.lastUsed,
  });

  final List<Plan> plans;
  final List<Subject> subjects;

  /// The validated Recent chips, most relevant first, already capped.
  final List<SubjectSelection> recentSelections;

  /// The raw last-used pair from settings, or null.
  final SubjectSelection? lastUsed;
}

/// Builds the visible picker groups for [query] (decisions D3–D6).
///
/// [plans] and [subjects] may include archived rows; D4 is applied here: an
/// archived plan is dropped, and a subject is visible only when it is not
/// archived and its plan is not archived.
///
/// * Empty query: every visible plan is shown, each with all its visible
///   subjects and a "No subject" row (plans with zero subjects included).
/// * Non-empty query: a plan name match shows the plan with ALL its visible
///   subjects plus a "No subject" row; otherwise only the subjects whose name
///   matches are shown, with no "No subject" row. Groups that end up empty are
///   hidden.
List<PickerPlanGroup> buildPickerGroups({
  required List<Plan> plans,
  required List<Subject> subjects,
  required String query,
}) {
  final visiblePlans = plans.where((p) => !p.isArchived).toList()
    ..sort(_byPlanName);
  final visiblePlanIds = {for (final plan in visiblePlans) plan.id};
  final visibleSubjects = subjects
      .where((s) => !s.isArchived && visiblePlanIds.contains(s.planId))
      .toList();

  List<Subject> subjectsOf(String planId) =>
      visibleSubjects.where((s) => s.planId == planId).toList()
        ..sort(_bySubjectName);

  final normalizedQuery = query.trim().toLowerCase();

  if (normalizedQuery.isEmpty) {
    return [
      for (final plan in visiblePlans)
        PickerPlanGroup(
          plan: plan,
          subjects: subjectsOf(plan.id),
          showNoSubjectRow: true,
        ),
    ];
  }

  final groups = <PickerPlanGroup>[];
  for (final plan in visiblePlans) {
    final allSubjects = subjectsOf(plan.id);
    if (plan.name.toLowerCase().contains(normalizedQuery)) {
      groups.add(
        PickerPlanGroup(
          plan: plan,
          subjects: allSubjects,
          showNoSubjectRow: true,
        ),
      );
      continue;
    }
    final matching = allSubjects
        .where((s) => s.name.toLowerCase().contains(normalizedQuery))
        .toList();
    if (matching.isEmpty) continue;
    groups.add(
      PickerPlanGroup(plan: plan, subjects: matching, showNoSubjectRow: false),
    );
  }
  return groups;
}

/// Validates [raw] against [plans] and [subjects] (decisions D4, D9).
///
/// * null raw → null.
/// * Plan missing or archived → null.
/// * A valid pair → [raw] itself.
/// * Subject missing, archived, or belonging to another plan → plan-only.
SubjectSelection? validateSelection({
  required SubjectSelection? raw,
  required List<Plan> plans,
  required List<Subject> subjects,
}) {
  if (raw == null) return null;
  final plan = _findPlan(plans, raw.planId);
  if (plan == null || plan.isArchived) return null;

  final subjectId = raw.subjectId;
  if (subjectId == null) return raw;

  final subject = _findSubject(subjects, subjectId);
  if (subject == null || subject.isArchived || subject.planId != plan.id) {
    return SubjectSelection(planId: plan.id);
  }
  return raw;
}

/// Builds the Recent list (decision D7).
///
/// The last-used pair from settings comes first (when it is still valid), then
/// distinct `(planId, subjectId)` pairs from the sessions table in the order
/// given (most recent first). Any pair that is invalid — plan archived or
/// missing, subject archived or missing, or a subject that does not belong to
/// the plan — is dropped. The result is capped at [limit] entries.
List<SubjectSelection> buildRecentSelections({
  required SubjectSelection? lastUsed,
  required List<SubjectSelection> fromSessions,
  required List<Plan> plans,
  required List<Subject> subjects,
  int limit = kMaxRecentChips,
}) {
  final result = <SubjectSelection>[];
  final seen = <String>{};

  void consider(SubjectSelection candidate) {
    if (!_isValidPair(candidate, plans, subjects)) return;
    final key = '${candidate.planId}\u0000${candidate.subjectId ?? ''}';
    if (!seen.add(key)) return;
    result.add(candidate);
  }

  if (lastUsed != null) consider(lastUsed);
  for (final pair in fromSessions) {
    consider(pair);
  }
  return result.take(limit).toList();
}

/// Resolves the pair to pre-select (decision D9).
///
/// Uses the validated last-used pair; degrades to plan-only when only the
/// subject is invalid. When the plan is invalid (or there is no last-used
/// pair) it falls back to the default plan with no subject, or null when no
/// default plan exists.
SubjectSelection? resolveInitialSelection({
  required SubjectSelection? lastUsed,
  required List<Plan> plans,
  required List<Subject> subjects,
}) {
  final validated = validateSelection(
    raw: lastUsed,
    plans: plans,
    subjects: subjects,
  );
  if (validated != null) return validated;

  final fallback = _firstWhereOrNull(
    plans,
    (p) => p.isDefault && !p.isArchived,
  );
  if (fallback == null) return null;
  return SubjectSelection(planId: fallback.id);
}

/// Whether a pair is fully valid and may appear in the Recent row.
bool _isValidPair(
  SubjectSelection selection,
  List<Plan> plans,
  List<Subject> subjects,
) {
  final plan = _findPlan(plans, selection.planId);
  if (plan == null || plan.isArchived) return false;
  final subjectId = selection.subjectId;
  if (subjectId == null) return true;
  final subject = _findSubject(subjects, subjectId);
  return subject != null && !subject.isArchived && subject.planId == plan.id;
}

Plan? _findPlan(List<Plan> plans, String id) =>
    _firstWhereOrNull(plans, (p) => p.id == id);

Subject? _findSubject(List<Subject> subjects, String id) =>
    _firstWhereOrNull(subjects, (s) => s.id == id);

T? _firstWhereOrNull<T>(List<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

int _byPlanName(Plan a, Plan b) =>
    a.name.toLowerCase().compareTo(b.name.toLowerCase());

int _bySubjectName(Subject a, Subject b) =>
    a.name.toLowerCase().compareTo(b.name.toLowerCase());

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
