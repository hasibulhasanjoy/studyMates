import 'package:flutter/material.dart';

/// Placeholder for the mini timer bar (T-16).
///
/// A zero-height wrapper with a known key so tests can assert its
/// presence on Log/Stats and its absence on Today.
class MiniTimerBarSlot extends StatelessWidget {
  const MiniTimerBarSlot({super.key});

  @override
  Widget build(BuildContext context) {
    // T-16 replaces this stub with the real mini-timer bar.
    return SizedBox.shrink(key: const Key('mini_timer_slot'));
  }
}
