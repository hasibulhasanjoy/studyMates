import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/tokens.dart';
import '../timer_providers.dart';
import '../../domain/session.dart';
import '../providers/active_session_label_provider.dart';
import 'mini_timer_bar_view.dart';

/// The connected mini timer bar shown above the bottom nav on the Log and
/// Stats tabs while a session is active.
///
/// Watches [activeSessionProvider], [activeSessionLabelProvider] and
/// [elapsedProvider]. Returns [SizedBox.shrink()] when there is no active
/// session or while the stream loads/errors, so no UI flickers and the
/// autoDispose ticker stops when the bar is hidden (FR-TMR-9, R1, R6, R9).
class MiniTimerBar extends ConsumerWidget {
  const MiniTimerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(activeSessionProvider).when(
      data: (Session? session) {
        if (session == null) return const SizedBox.shrink();
        return _buildBar(context, ref, session);
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildBar(BuildContext context, WidgetRef ref, Session session) {
    final label = ref.watch(activeSessionLabelProvider);
    if (label == null) return const SizedBox.shrink();

    final elapsed = ref.watch(elapsedProvider);
    final isPaused = session.status == SessionStatus.paused;

    return AnimatedSwitcher(
      duration: kDurationFast,
      switchInCurve: kCurveDefault,
      switchOutCurve: kCurveDefault,
      child: MiniTimerBarView(
        key: ValueKey(session.id),
        label: label.subjectName == null
            ? label.planName
            : '${label.planName} › ${label.subjectName}',
        elapsed: elapsed,
        isPaused: isPaused,
        onTap: () => context.push(AppRoutes.focus),
      ),
    );
  }
}
