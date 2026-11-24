import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/study_day.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/theme/tokens.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/subject.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../timer/domain/session.dart';
import '../../timer/domain/subject_selection.dart';
import '../../timer/presentation/providers/today_providers.dart';
import '../../timer/presentation/subject_picker_sheet.dart';
import '../domain/edit_rules.dart';
import '../domain/log_session_item.dart';
import '../domain/session_draft.dart';
import 'session_detail_formatters.dart';
import 'session_detail_providers.dart';
import 'widgets/missing_end_banner.dart';
import 'widgets/segment_edit_sheet.dart';
import 'widgets/segment_list_section.dart';
import 'widgets/session_header_card.dart';

/// App-bar title of the Session Detail screen.
const String kSessionScreenTitle = 'Session';

/// Title of the placeholder shown for T-22's manual-add mode.
const String kManualAddPlaceholder = 'Manual add arrives in T-22.';

/// Save action label.
const String kSessionSaveLabel = 'Save';

/// Overflow action label.
const String kSessionOverflowTooltip = 'More actions';

/// Delete menu entry and confirmation label.
const String kSessionDeleteLabel = 'Delete';

/// Delete confirmation title.
const String kSessionDeleteTitle = 'Delete session?';

/// Delete confirmation body.
const String kSessionDeleteContent =
    'This session will be removed from your log.';

/// Dialog cancel action.
const String kSessionCancelLabel = 'Cancel';

/// Dirty-back dialog title (decision D11).
const String kDiscardChangesTitle = 'Discard changes?';

/// Dirty-back discard action (decision D11).
const String kDiscardLabel = 'Discard';

/// Dirty-back keep-editing action (decision D11).
const String kKeepEditingLabel = 'Keep editing';

/// Note field label.
const String kSessionNoteLabel = 'Note';

/// Note field hint.
const String kSessionNoteHint = 'What did you study?';

/// Retry action on a load failure.
const String kSessionRetryLabel = 'Try again';

/// Session Detail / Edit (ticket T-21).
///
/// A `null` [sessionId] is T-22's manual-add mode and intentionally shows a
/// placeholder until that ticket replaces it.
class SessionDetailScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [sessionId].
  const SessionDetailScreen({super.key, required this.sessionId});

  /// The session UUID, or `null` for manual-add mode (T-22).
  final String? sessionId;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  SessionDetailArgs? _args;
  final TextEditingController _note = TextEditingController();
  ProviderSubscription<SessionDetailState>? _subscription;
  bool _popScheduled = false;
  bool _forcePop = false;

  @override
  void initState() {
    super.initState();
    final String? id = widget.sessionId;
    if (id == null) return;
    final SessionDetailArgs args = SessionDetailArgs(id);
    _args = args;
    _subscription = ref.listenManual<SessionDetailState>(
      sessionDetailControllerProvider(args),
      _onStateChanged,
    );
    Future<void>.microtask(
      () => ref.read(sessionDetailControllerProvider(args).notifier).load(),
    );
  }

  @override
  void dispose() {
    _subscription?.close();
    _note.dispose();
    super.dispose();
  }

  void _onStateChanged(
    SessionDetailState? previous,
    SessionDetailState next,
  ) {
    if (!mounted) return;
    if (next.status == SessionDetailStatus.saved ||
        next.status == SessionDetailStatus.deleted) {
      _popAfterFrame();
    }
    final String? error = next.errorMessage;
    if (error != null &&
        error != previous?.errorMessage &&
        next.status == SessionDetailStatus.ready) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
    final String note = next.draft?.note ?? '';
    if (note != _note.text) {
      _note.value = TextEditingValue(
        text: note,
        selection: TextSelection.collapsed(offset: note.length),
      );
    }
  }

  void _popAfterFrame() {
    if (_popScheduled) return;
    _popScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    await ref
        .read(sessionDetailControllerProvider(_args!).notifier)
        .save();
  }

  Future<void> _editSegment(DraftSegment segment) async {
    final DraftSegment? edited = await showSegmentEditSheet(
      context,
      segment: segment,
    );
    if (edited == null || !mounted) return;
    ref
        .read(sessionDetailControllerProvider(_args!).notifier)
        .updateSegment(edited);
  }

  Future<void> _addSegment() async {
    final SessionDetailController controller = ref.read(
      sessionDetailControllerProvider(_args!).notifier,
    );
    final DraftSegment segment = controller.newSegmentDraft();
    final DraftSegment? edited = await showSegmentEditSheet(
      context,
      segment: segment,
    );
    if (edited == null || !mounted) return;
    controller.addSegment(edited);
  }

  Future<void> _pickSubject(SessionDraft draft) async {
    final SubjectSelection? selection = await showSubjectPicker(
      context,
      current: SubjectSelection(
        planId: draft.planId,
        subjectId: draft.subjectId,
      ),
    );
    if (selection == null || !mounted) return;
    ref
        .read(sessionDetailControllerProvider(_args!).notifier)
        .setSubjectSelection(selection);
  }

  Future<void> _confirmDelete() async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text(kSessionDeleteTitle),
            content: const Text(kSessionDeleteContent),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(kSessionCancelLabel),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(kSessionDeleteLabel),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    await ref
        .read(sessionDetailControllerProvider(_args!).notifier)
        .deleteSession();
  }

  Future<void> _confirmDiscard() async {
    final bool discard =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text(kDiscardChangesTitle),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(kKeepEditingLabel),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(kDiscardLabel),
              ),
            ],
          ),
        ) ??
        false;
    if (!discard || !mounted) return;
    setState(() => _forcePop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final SessionDetailArgs? args = _args;
    if (args == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('New session')),
        body: const Center(child: Text(kManualAddPlaceholder)),
      );
    }

    final SessionDetailState state = ref.watch(
      sessionDetailControllerProvider(args),
    );

    return PopScope<void>(
      canPop: _forcePop || !state.isDirty,
      onPopInvokedWithResult: (bool didPop, void result) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(kSessionScreenTitle),
          actions: <Widget>[
            TextButton(
              onPressed: state.canSave ? _save : null,
              child: const Text(kSessionSaveLabel),
            ),
            if (state.canDelete)
              PopupMenuButton<String>(
                tooltip: kSessionOverflowTooltip,
                onSelected: (String value) {
                  if (value == kSessionDeleteLabel) _confirmDelete();
                },
                itemBuilder: (BuildContext context) =>
                    const <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: kSessionDeleteLabel,
                        child: Text(kSessionDeleteLabel),
                      ),
                    ],
              ),
          ],
        ),
        body: _body(state),
      ),
    );
  }

  Widget _body(SessionDetailState state) {
    switch (state.status) {
      case SessionDetailStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case SessionDetailStatus.notFound:
      case SessionDetailStatus.error:
        return _ErrorBody(
          message: state.errorMessage ?? '',
          onRetry: () => ref
              .read(sessionDetailControllerProvider(_args!).notifier)
              .load(),
        );
      case SessionDetailStatus.ready:
      case SessionDetailStatus.saved:
      case SessionDetailStatus.deleted:
        final SessionDraft? draft = state.draft;
        final LogSessionItem? original = state.original;
        if (draft == null || original == null) {
          return _ErrorBody(
            message: state.errorMessage ?? '',
            onRetry: () => ref
                .read(sessionDetailControllerProvider(_args!).notifier)
                .load(),
          );
        }
        return _editor(state, draft, original);
    }
  }

  Widget _editor(
    SessionDetailState state,
    SessionDraft draft,
    LogSessionItem original,
  ) {
    final ThemeData theme = Theme.of(context);
    final ZoneRules zone = ref.watch(zoneRulesProvider);
    final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
    final Plan? plan = ref
        .watch(sessionPlanProvider(draft.planId))
        .asData
        ?.value;
    final String? subjectId = draft.subjectId;
    final Subject? subject = subjectId == null
        ? null
        : ref.watch(sessionSubjectProvider(subjectId)).asData?.value;
    final bool sameSubject = subjectId == original.session.subjectId;
    final int? subjectColor = subjectId == null
        ? null
        : subject?.color ?? (sameSubject ? original.subjectColorArgb : null);
    final int startMs = draft.firstStartMs ?? original.session.startedAt;
    final DateOnly studyDay = StudyDay.studyDayOf(
      startMs,
      dayStartMinutes,
      zone,
    );
    final DateTime studyDate = DateTime.utc(
      studyDay.year,
      studyDay.month,
      studyDay.day,
    );
    final DateTime? shift = state.studyDayShift;

    return ListView(
      padding: const EdgeInsets.all(kScreenPaddingH),
      children: <Widget>[
        if (state.isReadOnly) ...<Widget>[
          MissingEndBanner(
            message: original.session.status == SessionStatus.paused
                ? kPausedMissingEndMessage
                : kRunningMissingEndMessage,
            onSetEndTime: () =>
                context.push(AppRoutes.setEndTimePath(original.id)),
          ),
          const SizedBox(height: kSpace12),
        ],
        SessionHeaderCard(
          planName: plan?.name ?? original.planName,
          subjectName: draft.subjectId == null
              ? null
              : subject?.name ?? original.subjectName,
          planColorArgb: plan?.color ?? original.planColorArgb,
          subjectColorArgb: subjectColor,
          studyDate: studyDate,
          totalDurationMs: draft.totalDurationMs,
          onTap: state.isReadOnly ? null : () => _pickSubject(draft),
        ),
        if (shift != null) ...<Widget>[
          const SizedBox(height: kSpace8),
          Text(
            formatStudyDayShift(shift),
            style: AppTextStyles.label.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        const SizedBox(height: kSpace16),
        TextField(
          controller: _note,
          readOnly: state.isReadOnly,
          minLines: 3,
          maxLines: 3,
          maxLength: EditRules.maxNoteRunes,
          onChanged: (String value) => ref
              .read(sessionDetailControllerProvider(_args!).notifier)
              .setNote(value),
          decoration: InputDecoration(
            labelText: kSessionNoteLabel,
            hintText: kSessionNoteHint,
            alignLabelWithHint: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(kRadiusButton),
            ),
          ),
        ),
        const SizedBox(height: kSpace16),
        SegmentListSection(
          segments: draft.segments,
          zone: zone,
          issues: state.issues,
          readOnly: state.isReadOnly,
          onEdit: state.isReadOnly ? null : _editSegment,
          onDelete: state.isReadOnly
              ? null
              : (String key) => ref
                    .read(sessionDetailControllerProvider(_args!).notifier)
                    .removeSegment(key),
          onMerge: state.isReadOnly
              ? null
              : (String key) => ref
                    .read(sessionDetailControllerProvider(_args!).notifier)
                    .mergeWithNext(key),
          onAdd: state.isReadOnly ? null : _addSegment,
        ),
        const SizedBox(height: kSpace32),
      ],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kSpace24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace16),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text(kSessionRetryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
