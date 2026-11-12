import 'package:flutter/material.dart';

/// The slot reserved above the bottom nav for the mini-timer bar.
///
/// T-16 replaces this stub with the real mini-timer bar widget.
/// The key is intentionally kept so tests can assert the slot exists.
class MiniTimerBarSlot extends StatelessWidget {
  const MiniTimerBarSlot({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.shrink(key: const Key('mini_timer_slot'));
  }
}
