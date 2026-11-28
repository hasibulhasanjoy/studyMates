library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/plan_error_messages.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// The editing mode for the plan/subject sheet.
enum EditMode {
  /// Creating a new plan.
  planCreate,

  /// Editing an existing plan.
  planEdit,

  /// Creating a new subject.
  subjectCreate,

  /// Editing an existing subject.
  subjectEdit,
}

/// Result of a save operation.
class SaveResult {
  const SaveResult({required this.success, this.errorMessage, this.entity});

  final bool success;
  final String? errorMessage;

  /// The saved [Plan] or [Subject] on success; null on failure.
  ///
  /// The sheet passes it back to its caller so the caller can select the
  /// entity it just created (for example the Subject Picker in T-13).
  final Object? entity;

  /// A successful save, carrying the saved [Plan] or [Subject].
  const SaveResult.success({Object? entity})
    : this(success: true, errorMessage: null, entity: entity);

  /// A failed save with an error message.
  const SaveResult.failure(String errorMessage)
    : this(success: false, errorMessage: errorMessage);
}

/// Result of a delete operation.
class DeleteResult {
  const DeleteResult({
    required this.success,
    this.errorMessage,
    this.offerArchiveInstead = false,
  });

  final bool success;
  final String? errorMessage;
  final bool offerArchiveInstead;

  /// A successful delete.
  const DeleteResult.success() : this(success: true, errorMessage: null);

  /// A failed delete with an error message.
  const DeleteResult.failure(
    String errorMessage, {
    bool offerArchiveInstead = false,
  }) : this(
         success: false,
         errorMessage: errorMessage,
         offerArchiveInstead: offerArchiveInstead,
       );
}

/// Result of an archive toggle operation.
class ArchiveResult {
  const ArchiveResult({required this.success, this.errorMessage});

  final bool success;
  final String? errorMessage;

  /// A successful archive toggle.
  const ArchiveResult.success() : this(success: true, errorMessage: null);

  /// A failed archive toggle with an error message.
  const ArchiveResult.failure(String errorMessage)
    : this(success: false, errorMessage: errorMessage);
}

/// Controller that holds ALL form logic for the Add/Edit plan/subject sheet.
///
/// The sheet widget itself should have no business logic — it only calls
/// methods on this controller and reacts to its state.
class PlanSubjectEditController extends StateNotifier<PlanSubjectEditState> {
  PlanSubjectEditController({
    required this.mode,
    required this._planRepository,
    required this._subjectRepository,
    Plan? existingPlan,
    Subject? existingSubject,
    String? initialParentPlanId,
  }) : super(
         PlanSubjectEditState(
           mode: mode,
           name: existingPlan?.name ?? existingSubject?.name ?? '',
           color: existingPlan?.color ?? existingSubject?.color,
           parentPlanId: existingSubject?.planId ?? initialParentPlanId,
           isDefaultPlan: existingPlan?.isDefault ?? false,
           existingPlanId: existingPlan?.id,
           existingSubjectId: existingSubject?.id,
           isArchived:
               existingPlan?.isArchived ?? existingSubject?.isArchived ?? false,
         ),
       );

  final EditMode mode;
  final PlanRepository _planRepository;
  final SubjectRepository _subjectRepository;

  /// The current state, for widgets that only read it.
  ///
  /// [StateNotifier.state] is protected; the sheet widget needs a public
  /// read-only view of it so it can render the form without any logic.
  PlanSubjectEditState get currentState => state;

  /// Updates the name field and clears the name error if it was set.
  void setName(String name) {
    state = state.copyWith(name: name, nameError: null, generalError: null);
  }

  /// Updates the color field (plan mode only; subject mode uses [setColor] or [useParentColor]).
  void setColor(int color) {
    if (mode == EditMode.planCreate || mode == EditMode.planEdit) {
      state = state.copyWith(color: color, generalError: null);
    }
  }

  /// Sets the subject color to a specific swatch color.
  void setColorForSubject(int color) {
    if (mode == EditMode.subjectCreate || mode == EditMode.subjectEdit) {
      state = state.copyWith(color: color, generalError: null);
    }
  }

  /// Sets the subject color to null (inherit parent plan color).
  void useParentColor() {
    if (mode == EditMode.subjectCreate || mode == EditMode.subjectEdit) {
      state = state.copyWith(color: null, generalError: null);
    }
  }

  /// Sets the parent plan for a subject.
  void setParentPlan(String planId) {
    if (mode == EditMode.subjectCreate || mode == EditMode.subjectEdit) {
      state = state.copyWith(parentPlanId: planId, generalError: null);
    }
  }

  /// Saves the plan or subject.
  ///
  /// Performs local validation (trim, 1-40 chars) for fast feedback before
  /// calling the repository. Maps domain errors through [planErrorMessage].
  /// Never throws to the UI; returns a [SaveResult] and puts errors in state.
  Future<SaveResult> save() async {
    // Local validation for fast feedback
    final trimmedName = state.name.trim();
    if (trimmedName.isEmpty || trimmedName.runes.length > 40) {
      state = state.copyWith(
        nameError: planErrorMessage(NameValidationException.eNameEmpty()),
        isSaving: false,
      );
      return const SaveResult.failure('Enter a name of 1 to 40 characters.');
    }

    state = state.copyWith(isSaving: true, nameError: null, generalError: null);

    try {
      if (mode == EditMode.planCreate) {
        final plan = await _planRepository.createPlan(
          name: trimmedName,
          color: state.color ?? 0xFF5B5BD6, // Default Indigo
          icon: 'book',
        );
        state = state.copyWith(isSaving: false);
        return SaveResult.success(entity: plan);
      } else if (mode == EditMode.planEdit) {
        if (state.existingPlanId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        var savedPlan = await _planRepository.renamePlan(
          state.existingPlanId!,
          trimmedName,
        );
        // Then persist a colour change (plans always have a concrete colour).
        final newColor = state.color;
        if (newColor != null && newColor != savedPlan.color) {
          savedPlan = await _planRepository.setPlanColor(
            state.existingPlanId!,
            newColor,
          );
        }
        state = state.copyWith(isSaving: false);
        return SaveResult.success(entity: savedPlan);
      } else if (mode == EditMode.subjectCreate) {
        if (state.parentPlanId == null) {
          state = state.copyWith(
            isSaving: false,
            generalError: 'Please select a parent plan.',
          );
          return const SaveResult.failure('Please select a parent plan.');
        }
        final subject = await _subjectRepository.createSubject(
          planId: state.parentPlanId!,
          name: trimmedName,
          color: state.color, // null means inherit parent plan color
        );
        state = state.copyWith(isSaving: false);
        return SaveResult.success(entity: subject);
      } else if (mode == EditMode.subjectEdit) {
        if (state.existingSubjectId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        if (state.parentPlanId == null) {
          state = state.copyWith(
            isSaving: false,
            generalError: 'Please select a parent plan.',
          );
          return const SaveResult.failure('Please select a parent plan.');
        }

        // If parent plan changed, move subject
        final currentSubject = await _subjectRepository.getSubject(
          state.existingSubjectId!,
        );
        if (currentSubject != null &&
            currentSubject.planId != state.parentPlanId) {
          // Move subject to new plan
          await _subjectRepository.moveSubject(
            state.existingSubjectId!,
            state.parentPlanId!,
          );
        }
        // Then rename
        var saved = await _subjectRepository.renameSubject(
          state.existingSubjectId!,
          trimmedName,
        );
        // Then persist a colour override change (null clears it).
        if (currentSubject != null && currentSubject.color != state.color) {
          saved = await _subjectRepository.setSubjectColor(
            state.existingSubjectId!,
            state.color,
          );
        }
        state = state.copyWith(isSaving: false);
        return SaveResult.success(entity: saved);
      }

      state = state.copyWith(isSaving: false);
      return const SaveResult.success();
    } on RepositoryException catch (e) {
      final message = planErrorMessage(e);
      // Name conflicts are name errors; everything else is a general error.
      if (e.code == ValidationCode.eNameTaken) {
        state = state.copyWith(isSaving: false, nameError: message);
      } else {
        state = state.copyWith(isSaving: false, generalError: message);
      }
      return SaveResult.failure(message);
    } on NameValidationException catch (e) {
      final message = planErrorMessage(e);
      state = state.copyWith(isSaving: false, nameError: message);
      return SaveResult.failure(message);
    } catch (e) {
      final message = planErrorMessage(e);
      state = state.copyWith(isSaving: false, generalError: message);
      return SaveResult.failure(message);
    }
  }

  /// Toggles the archive state of the plan or subject.
  ///
  /// Refused for the default plan. Returns an [ArchiveResult].
  Future<ArchiveResult> toggleArchive() async {
    if (state.isDefaultPlan) {
      final message = planErrorMessage(
        const RepositoryException(ValidationCode.eDefaultPlan, ''),
      );
      state = state.copyWith(generalError: message);
      return ArchiveResult.failure(message);
    }

    state = state.copyWith(isSaving: true, generalError: null);

    try {
      if (mode == EditMode.planEdit) {
        if (state.existingPlanId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        await _planRepository.setPlanArchived(
          state.existingPlanId!,
          archived: !state.isArchived,
        );
      } else if (mode == EditMode.subjectEdit) {
        if (state.existingSubjectId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        await _subjectRepository.setSubjectArchived(
          state.existingSubjectId!,
          archived: !state.isArchived,
        );
      } else {
        // Cannot archive in create mode
        state = state.copyWith(isSaving: false);
        return const ArchiveResult.success();
      }

      state = state.copyWith(isSaving: false, isArchived: !state.isArchived);
      return const ArchiveResult.success();
    } on RepositoryException catch (e) {
      final message = planErrorMessage(e);
      state = state.copyWith(isSaving: false, generalError: message);
      return ArchiveResult.failure(message);
    } catch (e) {
      final message = planErrorMessage(e);
      state = state.copyWith(isSaving: false, generalError: message);
      return ArchiveResult.failure(message);
    }
  }

  /// Deletes the plan or subject.
  ///
  /// For the default plan, refuses without calling the repository.
  /// On E_HAS_SESSIONS sets offerArchiveInstead = true and the error message.
  /// Returns a [DeleteResult].
  Future<DeleteResult> delete() async {
    if (state.isDefaultPlan) {
      final message = planErrorMessage(
        const RepositoryException(ValidationCode.eDefaultPlan, ''),
      );
      state = state.copyWith(generalError: message);
      return DeleteResult.failure(message, offerArchiveInstead: false);
    }

    state = state.copyWith(isSaving: true, generalError: null);

    try {
      if (mode == EditMode.planEdit) {
        if (state.existingPlanId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        await _planRepository.deletePlan(state.existingPlanId!);
      } else if (mode == EditMode.subjectEdit) {
        if (state.existingSubjectId == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'This item no longer exists.',
          );
        }
        await _subjectRepository.deleteSubject(state.existingSubjectId!);
      } else {
        // Cannot delete in create mode
        state = state.copyWith(isSaving: false);
        return const DeleteResult.success();
      }

      state = state.copyWith(isSaving: false);
      return const DeleteResult.success();
    } on RepositoryException catch (e) {
      final message = planErrorMessage(e);
      final offerArchive = e.code == ValidationCode.eHasSessions;
      state = state.copyWith(
        isSaving: false,
        generalError: message,
        offerArchiveInstead: offerArchive,
      );
      return DeleteResult.failure(message, offerArchiveInstead: offerArchive);
    } catch (e) {
      final message = planErrorMessage(e);
      state = state.copyWith(isSaving: false, generalError: message);
      return DeleteResult.failure(message);
    }
  }
}

/// State for the plan/subject edit controller.
class PlanSubjectEditState {
  const PlanSubjectEditState({
    required this.mode,
    this.name = '',
    this.color,
    this.parentPlanId,
    this.isSaving = false,
    this.nameError,
    this.generalError,
    this.isArchived = false,
    this.isDefaultPlan = false,
    this.offerArchiveInstead = false,
    this.existingPlanId,
    this.existingSubjectId,
  });

  final EditMode mode;
  final String name;
  final int? color;
  final String? parentPlanId;
  final bool isSaving;
  final String? nameError;
  final String? generalError;
  final bool isArchived;
  final bool isDefaultPlan;
  final bool offerArchiveInstead;
  final String? existingPlanId;
  final String? existingSubjectId;

  PlanSubjectEditState copyWith({
    EditMode? mode,
    String? name,
    Object? color = _unset,
    Object? parentPlanId = _unset,
    bool? isSaving,
    Object? nameError = _unset,
    Object? generalError = _unset,
    bool? isArchived,
    bool? isDefaultPlan,
    bool? offerArchiveInstead,
    String? existingPlanId,
    String? existingSubjectId,
  }) {
    return PlanSubjectEditState(
      mode: mode ?? this.mode,
      name: name ?? this.name,
      color: identical(color, _unset) ? this.color : color as int?,
      parentPlanId: identical(parentPlanId, _unset)
          ? this.parentPlanId
          : parentPlanId as String?,
      isSaving: isSaving ?? this.isSaving,
      nameError: identical(nameError, _unset)
          ? this.nameError
          : nameError as String?,
      generalError: identical(generalError, _unset)
          ? this.generalError
          : generalError as String?,
      isArchived: isArchived ?? this.isArchived,
      isDefaultPlan: isDefaultPlan ?? this.isDefaultPlan,
      offerArchiveInstead: offerArchiveInstead ?? this.offerArchiveInstead,
      existingPlanId: existingPlanId ?? this.existingPlanId,
      existingSubjectId: existingSubjectId ?? this.existingSubjectId,
    );
  }

  static const Object _unset = Object();
}
