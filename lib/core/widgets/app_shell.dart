import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/app_destinations.dart';
import '../widgets/mini_timer_bar_slot.dart';

/// The scaffold shell that wraps the bottom nav and its three tab branches.
///
/// Placed as the shell builder of [StatefulShellRoute.indexedStack].
class AppShell extends StatelessWidget {
  const AppShell(this.navigationShell, {super.key});

  /// The current [StatefulNavigationShell].
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final currentDest = appDestinations[navigationShell.currentIndex];

    return PopScope(
      // Android system back: on Log or Stats switch to Today; on Today exit.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (navigationShell.currentIndex == 0) {
          // Today: exit the app.
          return;
        }
        // Switch to Today tab.
        navigationShell.goBranch(0, initialLocation: true);
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Mini timer bar slot — shown only for destinations that need it.
            if (currentDest.showsMiniTimerBar) const MiniTimerBarSlot(),
            NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              destinations: appDestinations.map((dest) {
                return NavigationDestination(
                  label: dest.label,
                  icon: Icon(dest.iconOutlined, fill: 0),
                  selectedIcon: Icon(dest.iconFilled, fill: 1),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
