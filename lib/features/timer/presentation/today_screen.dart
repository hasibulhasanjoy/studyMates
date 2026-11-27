import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/settings_action.dart';
import '../../recovery/presentation/widgets/pending_session_banner.dart';
import './timer_providers.dart';
import '../domain/session.dart';
import '../domain/subject_selection.dart';
import '../domain/today_summary.dart';
import './providers/start_selection_provider.dart';
import './providers/start_session_controller.dart';
import './providers/today_providers.dart';
import 'widgets/active_session_card.dart';
import 'widgets/notification_permission_hint.dart';
import 'widgets/start_card.dart';
import 'subject_picker_sheet.dart';
import 'widgets/today_sessions_list.dart';
import 'widgets/today_total_card.dart';

/// The Today tab (home screen).
///
/// Composes the total card, start/active card, and sessions list. Owns
/// navigation (Focus Screen, Settings), haptics, snackbar, and lifecycle
/// handling for study-day rollover.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(currentStudyDayWindowProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final window = ref.watch(currentStudyDayWindowProvider);
    final greeting = ref.watch(greetingProvider);
    final activeAsync = ref.watch(activeSessionProvider);
    final summaryAsync = ref.watch(todaySummaryProvider);

    final dateText = DateFormat('EEE, d MMM')
        .format(zoneToDateTime(window.date));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header: greeting + date + gear
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kScreenPaddingH,
                kSpace12,
                kScreenPaddingH,
                kSpace8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting,
                          style: AppTextStyles.headline.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: kSpace4),
                        Text(
                          dateText,
                          style: AppTextStyles.body.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SettingsAction(),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: kScreenPaddingH,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Unfinished-session warning (T-24), if any.
                    const PendingSessionBannerSlot(),

                    // Today total + stacked bar
                    summaryAsync.when(
                      data: (TodaySummary summary) => TodayTotalCard(
                        totalMs: summary.totalMs,
                        stack: summary.stack,
                      ),
                      loading: () =>
                          TodayTotalCard(totalMs: null, stack: const []),
                      error: (_, __) =>
                          TodayTotalCard(totalMs: null, stack: const []),
                    ),
                    const SizedBox(height: kSpace16),

                    // One-time notification permission hint (assumption 12).
                    const NotificationPermissionHint(),
                    const SizedBox(height: kSpace16),

                    // Start card or active session card, animated height.
                    AnimatedSize(
                      key: const Key('today_status_card_animator'),
                      duration: kMotionMedium,
                      curve: kMotionCurveTransition,
                      alignment: Alignment.topCenter,
                      child: activeAsync.when(
                        data: (Session? session) {
                          if (session == null) {
                            return const _StartCardWrapper();
                          }
                          final elapsed = ref.watch(elapsedProvider);
                          return ActiveSessionCard(
                            isRunning:
                                session.status == SessionStatus.running,
                            elapsed: elapsed,
                            onOpen: () => context.push(AppRoutes.focus),
                          );
                        },
                        loading: () => const _StartCardWrapper(),
                        error: (_, __) => const _StartCardWrapper(),
                      ),
                    ),
                    const SizedBox(height: kSpace16),

                    // Sessions list
                    summaryAsync.when(
                      data: (TodaySummary summary) => TodaySessionsList(
                        rows: summary.rows,
                        zone: ref.watch(zoneRulesProvider),
                        isActive: activeAsync.asData?.value != null,
                        onAddPastSession: () =>
                            context.push(AppRoutes.sessionNew),
                      ),
                      loading: () => const AppLoading(
                        key: Key('today_sessions_loading'),
                        compact: true,
                      ),
                      error: (error, stackTrace) => AppErrorState(
                        key: const Key('today_sessions_error'),
                        error: error,
                        stackTrace: stackTrace,
                        compact: true,
                        onRetry: () => ref.invalidate(todaySummaryProvider),
                      ),
                    ),
                    const SizedBox(height: kSpace32), // clear bottom nav
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wraps [StartCard] with the provider reads it needs.
class _StartCardWrapper extends ConsumerWidget {
  const _StartCardWrapper();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(startTargetProvider);
    final controller = ref.watch(startSessionControllerProvider);

    if (target == null) {
      return const SizedBox.shrink();
    }

    return StartCard(
      plan: target.plan,
      subject: target.subject,
      onTapChip: () => _openPicker(context, ref, target),
      onStart: () => _startSession(context, ref, controller),
      isStarting: controller.isInProgress,
    );
  }

  Future<void> _openPicker(
    BuildContext context,
    WidgetRef ref,
    StartTarget current,
  ) async {
    final selection = await showSubjectPicker(
      context,
      current: SubjectSelection(
        planId: current.plan.id,
        subjectId: current.subject?.id,
      ),
    );
    if (selection != null && context.mounted) {
      ref
          .read(startSelectionProvider.notifier)
          .select(selection.planId, subjectId: selection.subjectId);
    }
  }

  Future<void> _startSession(
    BuildContext context,
    WidgetRef ref,
    StartSessionController controller,
  ) async {
    HapticFeedback.lightImpact();

    final result = await controller.start();
    if (!context.mounted) return;

    switch (result) {
      case Started():
        context.push(AppRoutes.focus);
      case Rejected(code: 'E_ACTIVE_EXISTS', message: final message):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      case Rejected():
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't start the session. Try again."),
          ),
        );
    }
  }
}

/// Converts a [DateOnly] to a [DateTime] for display.
DateTime zoneToDateTime(DateOnly date) =>
    DateTime(date.year, date.month, date.day);
