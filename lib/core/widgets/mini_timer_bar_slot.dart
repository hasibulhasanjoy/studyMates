import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/features/timer/presentation/widgets/mini_timer_bar.dart';

/// The slot reserved above the bottom nav for the mini-timer bar.
///
/// T-16 replaces the T-07 stub with the real mini-timer bar. The shell
/// ([AppShell]) renders this slot only for destinations whose
/// [AppDestination.showsMiniTimerBar] flag is true (Log and Stats), so the
/// bar never appears on Today or on the full-screen Focus Screen route.
class MiniTimerBarSlot extends ConsumerWidget {
  const MiniTimerBarSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const MiniTimerBar();
  }
}
