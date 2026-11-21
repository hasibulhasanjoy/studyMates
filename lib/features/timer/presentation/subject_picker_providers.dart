import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../plans/domain/plan.dart';
import '../../plans/domain/subject.dart';
import '../../plans/presentation/plan_subject_edit_sheet.dart';
import '../../plans/presentation/providers/library_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/timer_providers.dart';
import '../domain/subject_picker_logic.dart';
import '../domain/subject_selection.dart';

/// Non-archived plans for the picker.
///
/// Archived plans are excluded here (decision D4). The picker logic also
/// applies D4 defensively, so a filtered or unfiltered list both work, but the
/// provider is the natural place to drop rows the user must never see.
final pickerPlansProvider = StreamProvider.autoDispose<List<Plan>>((ref) {
  final repo = ref.watch(planRepositoryProvider);
  return repo.watchPlans();
});

/// Non-archived subjects across all plans.
///
/// Archived subjects are excluded here (decision D4); see [pickerPlansProvider]
/// for why the logic is defensive too.
final pickerSubjectsProvider = StreamProvider.autoDispose<List<Subject>>((ref) {
  final repo = ref.watch(subjectRepositoryProvider);
  return repo.watchAllSubjects();
});

/// Distinct `(planId, subjectId)` pairs used by sessions, most recent first.
final pickerRecentPairsProvider =
    StreamProvider.autoDispose<List<SubjectSelection>>((ref) {
      final repo = ref.watch(timerRepositoryProvider);
      return repo.watchRecentSelections();
    });

/// The combined picker data: plans, subjects, recent pairs and the last-used
/// pair, all resolved into one [AsyncValue].
///
/// This provider holds no picker logic: the transforms live in
/// `subject_picker_logic.dart`. The UI handles loading (a centred progress
/// indicator) and error (a friendly line) states.
final subjectPickerDataProvider =
    Provider.autoDispose<AsyncValue<SubjectPickerData>>((ref) {
      final plansAsync = ref.watch(pickerPlansProvider);
      final subjectsAsync = ref.watch(pickerSubjectsProvider);
      final recentPairsAsync = ref.watch(pickerRecentPairsProvider);
      final settingsAsync = ref.watch(appSettingsProvider);

      final error =
          plansAsync.error ??
          subjectsAsync.error ??
          recentPairsAsync.error ??
          settingsAsync.error;
      if (error != null) {
        return AsyncError(error, StackTrace.empty);
      }

      if (!plansAsync.hasValue ||
          !subjectsAsync.hasValue ||
          !recentPairsAsync.hasValue ||
          !settingsAsync.hasValue) {
        return const AsyncLoading<SubjectPickerData>();
      }

      final plans = plansAsync.requireValue;
      final settings = settingsAsync.requireValue;

      // D4: a subject is visible only when its plan is not archived. Archived
      // plans are already gone from [plans], so a subject whose plan is not in
      // that set is dropped here.
      final planIds = {for (final plan in plans) plan.id};
      final subjects = subjectsAsync.requireValue
          .where((subject) => planIds.contains(subject.planId))
          .toList(growable: false);

      final lastPlanId = settings.lastPlanId;
      final lastUsed = lastPlanId == null
          ? null
          : SubjectSelection(
              planId: lastPlanId,
              subjectId: settings.lastSubjectId,
            );

      final recents = buildRecentSelections(
        lastUsed: lastUsed,
        fromSessions: recentPairsAsync.requireValue,
        plans: plans,
        subjects: subjects,
      );

      return AsyncData(
        SubjectPickerData(
          plans: plans,
          subjects: subjects,
          recentSelections: recents,
          lastUsed: lastUsed,
        ),
      );
    });

/// The pair to pre-select in the picker (decision D9): the validated last-used
/// pair, degrading to plan-only or the default plan as needed.
///
/// T-14 reads this to fill the "Plan › Subject" chip on Today; it also drives
/// the current-selection highlight inside the sheet. Null while loading or when
/// there is no default plan.
final initialSubjectSelectionProvider = Provider.autoDispose<SubjectSelection?>(
  (ref) {
    final data = ref.watch(subjectPickerDataProvider).value;
    if (data == null) return null;
    return resolveInitialSelection(
      lastUsed: data.lastUsed,
      plans: data.plans,
      subjects: data.subjects,
    );
  },
);

/// The "create subject" flow used by the picker's "+ New subject" button.
///
/// Returns the new selection when a subject was created, or null when the user
/// cancelled. The default implementation opens the T-09 Add sheet in subject
/// mode with the parent plan pre-filled; tests override this provider with a
/// fake to avoid the sheet.
typedef CreateSubjectFlow = Future<SubjectSelection?> Function(
  BuildContext context, {
  required String initialPlanId,
});

/// Default [CreateSubjectFlow]: opens the T-09 Add/Edit sheet for a new subject
/// in [initialPlanId] and maps the saved [Subject] into a [SubjectSelection].
final createSubjectFlowProvider = Provider<CreateSubjectFlow>((ref) {
  return (BuildContext context, {required String initialPlanId}) async {
    final result = await showPlanSubjectEditSheet(context, initialPlanId);
    if (result is Subject) {
      return SubjectSelection(planId: result.planId, subjectId: result.id);
    }
    return null;
  };
});
