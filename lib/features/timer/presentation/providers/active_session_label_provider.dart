import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../timer_providers.dart';
import '../../../plans/domain/plan.dart';
import '../../../plans/domain/subject.dart';
import '../subject_picker_providers.dart';

/// The plan name and optional subject name of the active session.
///
/// Both names are resolved live from the plan and subject streams, so a rename
/// is reflected as soon as the stream re-emits (no caching, no running counter).
final class ActiveSessionLabel {
  const ActiveSessionLabel({required this.planName, this.subjectName});

  final String planName;
  final String? subjectName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveSessionLabel &&
          planName == other.planName &&
          subjectName == other.subjectName;

  @override
  int get hashCode => Object.hash(planName, subjectName);
}

/// Read-only derived provider: the plan › subject label for the active session.
///
/// Returns `null` while loading, on error, or when there is no active session.
/// Watches `activeSessionProvider` together with the live plan and subject
/// streams, so renames update the bar immediately.
final activeSessionLabelProvider = Provider<ActiveSessionLabel?>((ref) {
  final session = ref.watch(activeSessionProvider).asData?.value;
  if (session == null) return null;

  final plans = ref.watch(pickerPlansProvider).asData?.value;
  if (plans == null) return null;

  final subjects = ref.watch(pickerSubjectsProvider).asData?.value;
  if (subjects == null) return null;

  final plan = _firstOf(plans, (Plan p) => p.id == session.planId);
  if (plan == null) return null;

  final subject = session.subjectId == null
      ? null
      : _firstOf(subjects, (Subject s) => s.id == session.subjectId);

  return ActiveSessionLabel(planName: plan.name, subjectName: subject?.name);
});

T? _firstOf<T>(List<T> list, bool Function(T) test) {
  for (final element in list) {
    if (test(element)) return element;
  }
  return null;
}
