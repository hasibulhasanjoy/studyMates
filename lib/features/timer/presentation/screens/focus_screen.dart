import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/motion/reduce_motion.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/services/wakelock_service.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../data/timer_providers.dart';
import '../../domain/session.dart';
import '../providers/focus_note_draft_provider.dart';
import '../providers/stop_flow_controller.dart';
import '../subject_picker_providers.dart';
import '../../../plans/domain/plan.dart';
import '../../../plans/domain/subject.dart';
import '../timer_providers.dart';
import '../widgets/focus_controls.dart';
import '../widgets/pulsing_ring.dart';
import '../widgets/stop_summary_sheet.dart';

class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  bool _actionBusy = false;
  bool _noteExpanded = false;
  late final TextEditingController _noteController;
  WakelockService? _wakelockService;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(
      text: ref.read(focusNoteDraftProvider),
    )..addListener(_updateDraft);
    _wakelockService = ref.read(wakelockServiceProvider);
    ref.listenManual<bool>(keepScreenOnProvider, (_, enabled) {
      _setWakelock(enabled);
    }, fireImmediately: true);
  }

  void _updateDraft() {
    ref.read(focusNoteDraftProvider.notifier).set(_noteController.text);
  }

  Future<void> _setWakelock(bool enabled) async {
    final service = _wakelockService;
    if (service == null) return;
    try {
      if (enabled) {
        await service.enable();
      } else {
        await service.disable();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _noteController
      ..removeListener(_updateDraft)
      ..dispose();
    _wakelockService?.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeSessionProvider);
    final session = activeAsync.asData?.value;
    if (activeAsync.hasValue && session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.today);
      });
      return const Scaffold(body: SizedBox.shrink());
    }
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final elapsed = ref.watch(elapsedProvider);
    final pausedTotal = ref.watch(pausedTotalProvider);
    final isPaused = session.status == SessionStatus.paused;
    final theme = Theme.of(context);
    final started = DateFormat('h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(session.startedAt).toLocal(),
    );
    final label = _sessionLabel(session);

    return PopScope(
      canPop: true,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kScreenPaddingH,
                  vertical: kSpace8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Minimize',
                      onPressed: _minimize,
                      icon: const Icon(Symbols.close),
                    ),
                    const SizedBox(width: kSpace8),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kScreenPaddingH,
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: kSpace16),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: kFocusRingMaxSize,
                        ),
                        child: LayoutBuilder(
                          builder: (
                            BuildContext context,
                            BoxConstraints constraints,
                          ) {
                            return PulsingRing(
                              isRunning: !isPaused,
                              size: constraints.maxWidth,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedSize(
                                    duration: motionDuration(
                                      context,
                                      kMotionMedium,
                                    ),
                                    curve: kMotionCurveTransition,
                                    child: isPaused
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: kSpace8,
                                            ),
                                            child: Text(
                                              'Paused',
                                              style: theme
                                                  .textTheme
                                                  .titleMedium,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      formatDurationClock(elapsed),
                                      style: AppTextStyles.timer.copyWith(
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: kSpace16),
                      Text(
                        _startedLine(started, pausedTotal),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: kSpace24),
                      FocusControls(
                        isPaused: isPaused,
                        isBusy: _actionBusy,
                        onPrimary: () => _togglePause(session),
                        onStop: () => _stop(session),
                      ),
                      const SizedBox(height: kSpace16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _noteExpanded = !_noteExpanded;
                          }),
                          icon: Icon(_noteExpanded ? Symbols.expand_less : Symbols.add),
                          label: const Text('Add a note (optional)'),
                        ),
                      ),
                      if (_noteExpanded)
                        TextField(
                          key: const Key('focus_note_field'),
                          controller: _noteController,
                          maxLength: 280,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: 'Add a note (optional)',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _startedLine(String started, Duration paused) {
    final parts = <String>['Started $started'];
    if (paused >= const Duration(minutes: 1)) {
      parts.add('Paused ${formatDurationShort(paused)}');
    }
    return parts.join(' · ');
  }

  String _sessionLabel(Session session) {
    final plans = ref.watch(pickerPlansProvider).asData?.value ?? const <Plan>[];
    final subjects =
        ref.watch(pickerSubjectsProvider).asData?.value ?? const <Subject>[];
    final planMatches = plans.where((Plan item) => item.id == session.planId);
    if (planMatches.isEmpty) return 'No subject';
    final subjectId = session.subjectId;
    final subjectMatches = subjectId == null
        ? const <Subject>[]
        : subjects.where((Subject item) => item.id == subjectId);
    if (subjectMatches.isEmpty) return '${planMatches.first.name} › No subject';
    return '${planMatches.first.name} › ${subjectMatches.first.name}';
  }

  Future<void> _togglePause(Session session) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final repository = ref.read(timerRepositoryProvider);
      final haptics = ref.read(hapticsServiceProvider);
      if (session.status == SessionStatus.paused) {
        await repository.resume();
      } else {
        await repository.pause();
      }
      await haptics.light();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't update the timer. Try again.")),
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _stop(Session session) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final stopAt = ref.read(clockProvider)();
      final data = ref.read(stopFlowControllerProvider.notifier).prepare(stopAt);
      await ref.read(hapticsServiceProvider).medium().catchError((_) {});
      if (!mounted) return;
      final outcome = await showStopSummarySheet(context, data);
      if (!mounted) return;
      if (outcome == StopSheetOutcome.keepGoing) return;
      context.go(AppRoutes.today);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't stop the timer. Try again.")),
        );
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  void _minimize() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.today);
    }
  }
}
