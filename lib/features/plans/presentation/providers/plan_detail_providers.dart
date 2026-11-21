import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/plan.dart';
import '../../domain/subject.dart';
import 'library_providers.dart';

/// Watches the plan with [planId].
///
/// Emits `null` when the plan no longer exists, so a detail screen can pop
/// safely instead of showing an error.
final planByIdProvider = StreamProvider.autoDispose.family<Plan?, String>(
  (ref, planId) => ref.watch(planRepositoryProvider).watchPlan(planId),
);

/// Watches every subject of [planId], **including archived ones**, ordered by
/// name.
///
/// The screens filter archived subjects themselves, so the "Show archived"
/// toggle needs no new query.
final subjectsOfPlanProvider = StreamProvider.autoDispose
    .family<List<Subject>, String>(
      (ref, planId) => ref
          .watch(subjectRepositoryProvider)
          .watchSubjects(planId, includeArchived: true),
    );

/// Watches the subject with [subjectId].
///
/// Emits `null` when the subject no longer exists.
final subjectByIdProvider = StreamProvider.autoDispose.family<Subject?, String>(
  (ref, subjectId) =>
      ref.watch(subjectRepositoryProvider).watchSubject(subjectId),
);
