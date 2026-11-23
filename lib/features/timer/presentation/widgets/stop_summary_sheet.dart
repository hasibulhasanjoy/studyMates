import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/timer_repository.dart';
import '../../domain/subject_picker_logic.dart';
import '../../domain/stop_summary.dart';
import '../../domain/subject_selection.dart';
import '../providers/focus_note_draft_provider.dart';
import '../providers/stop_flow_controller.dart';
import '../timer_providers.dart';
import '../subject_picker_providers.dart';
import '../subject_picker_sheet.dart';

const String _breadcrumb = '\u203A';

enum StopSheetOutcome { saved, discarded, keepGoing }

Future<StopSheetOutcome> showStopSummarySheet(
  BuildContext context,
  StopSummaryData data,
) async {
  final result = await showModalBottomSheet<StopSheetOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StopSummarySheet(data: data),
  );
  return result ?? StopSheetOutcome.keepGoing;
}

class _StopSummarySheet extends ConsumerStatefulWidget {
  const _StopSummarySheet({required this.data});

  final StopSummaryData data;

  @override
  ConsumerState<_StopSummarySheet> createState() => _StopSummarySheetState();
}

class _StopSummarySheetState extends ConsumerState<_StopSummarySheet> {
  late final TextEditingController _noteController;
  SubjectSelection? _selection;
  late final FocusNoteDraftNotifier _draftNotifier;

  @override
  void initState() {
    super.initState();
    _draftNotifier = ref.read(focusNoteDraftProvider.notifier);
    _noteController = TextEditingController(
      text: ref.read(focusNoteDraftProvider),
    )..addListener(_syncDraft);
  }

  @override
  void dispose() {
    _noteController
      ..removeListener(_syncDraft)
      ..dispose();
    super.dispose();
  }

  void _syncDraft() {
    _draftNotifier.set(_noteController.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = ref.watch(stopFlowControllerProvider);
    final session = ref.watch(activeSessionProvider).asData?.value;
    final picker = ref.watch(subjectPickerDataProvider).asData?.value;
    final selection = _selection ?? (session == null
        ? null
        : SubjectSelection(planId: session.planId, subjectId: session.subjectId));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            kScreenPaddingH,
            kSpace24,
            kScreenPaddingH,
            kSpace16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.data.isShort) ...[
                Text(
                  'That was a very short session (under 1 min).',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: kSpace16),
              ] else ...[
                Text('Studied', style: theme.textTheme.labelLarge),
                Text(
                  formatDurationShort(widget.data.activeDuration),
                  style: AppTextStyles.display.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
                const SizedBox(height: kSpace8),
                Text(
                  _summaryTimeLine(widget.data),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.appColors.textSecondary,
                  ),
                ),
                const SizedBox(height: kSpace16),
                TextButton.icon(
                  key: const Key('stop_summary_subject'),
                  onPressed: busy
                      ? null
                      : () async {
                          final picked = await showSubjectPicker(
                            context,
                            current: selection,
                          );
                          if (picked != null && mounted) {
                            setState(() => _selection = picked);
                          }
                        },
                  icon: const Icon(Icons.book_outlined),
                  label: Text(_selectionLabel(picker, selection)),
                ),
                TextField(
                  key: const Key('stop_summary_note'),
                  controller: _noteController,
                  maxLength: 280,
                  maxLines: 3,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    hintText: 'Add a note (optional)',
                  ),
                ),
              ],
              const SizedBox(height: kSpace8),
              FilledButton(
                key: const Key('stop_summary_save'),
                onPressed: busy ? null : _save,
                child: const Text('Save'),
              ),
              if (!widget.data.isShort) ...[
                TextButton(
                  key: const Key('stop_summary_keep_going'),
                  onPressed: busy
                      ? null
                      : () {
                          _syncDraft();
                          Navigator.of(context).pop(StopSheetOutcome.keepGoing);
                        },
                  child: const Text('Keep going'),
                ),
              ],
              TextButton(
                key: const Key('stop_summary_discard'),
                onPressed: busy ? null : _confirmDiscard,
                child: Text(
                  'Discard',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    _syncDraft();
    final session = ref.read(activeSessionProvider).asData?.value;
    final currentSelection = _selection ?? (session == null
        ? null
        : SubjectSelection(planId: session.planId, subjectId: session.subjectId));
    PlanSubjectSelection? changedSelection;
    if (currentSelection != null && session != null &&
        (currentSelection.planId != session.planId ||
            currentSelection.subjectId != session.subjectId)) {
      changedSelection = PlanSubjectSelection(
        planId: currentSelection.planId,
        subjectId: currentSelection.subjectId,
      );
    }
    final result = await ref.read(stopFlowControllerProvider.notifier).save(
      data: widget.data,
      note: _noteController.text.trim(),
      selection: changedSelection,
    );
    if (!mounted) return;
    switch (result) {
      case StopResult.saved:
        Navigator.of(context).pop(StopSheetOutcome.saved);
      case StopResult.alreadyEnded:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This session has already ended.')),
        );
        Navigator.of(context).pop(StopSheetOutcome.saved);
      case StopResult.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't save the session. Try again.")),
        );
      case StopResult.busy:
        break;
    }
  }

  Future<void> _confirmDiscard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard this session?'),
        content: const Text(
          "This removes the session and its time. This can't be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Discard',
              style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(stopFlowControllerProvider.notifier).discard();
      if (mounted) Navigator.of(context).pop(StopSheetOutcome.discarded);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't discard the session. Try again.")),
        );
      }
    }
  }

  String _summaryTimeLine(StopSummaryData data) {
    final started = DateFormat('h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(data.startedAtMs).toLocal(),
    );
    final ended = DateFormat('h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(data.endedAtMs).toLocal(),
    );
    final parts = <String>['Started $started', 'Ended $ended'];
    if (data.pausedDuration >= const Duration(minutes: 1)) {
      parts.add('Paused ${formatDurationShort(data.pausedDuration)}');
    }
    return parts.join(' · ');
  }

  String _selectionLabel(SubjectPickerData? data, SubjectSelection? selection) {
    if (selection == null) return 'No subject';
    final plans = data?.plans ?? const [];
    final subjects = data?.subjects ?? const [];
    final matches = plans.where((item) => item.id == selection.planId);
    final plan = matches.isEmpty ? null : matches.first;
    final subjectMatches = subjects.where(
      (item) => item.id == selection.subjectId,
    );
    final subject = subjectMatches.isEmpty ? null : subjectMatches.first;
    final planName = plan?.name ?? '';
    if (selection.subjectId == null || subject == null) {
      return planName.isEmpty
          ? 'No subject'
          : '$planName $_breadcrumb No subject';
    }
    return '$planName $_breadcrumb ${subject.name}';
  }
}
