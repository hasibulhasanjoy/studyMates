import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/app_routes.dart';

/// The gear icon button that opens Settings from any tab.
///
/// Used in the app bar of all three tabs.  48 × 48 px minimum touch target
/// comes from the underlying [IconButton] defaults.
class SettingsAction extends StatelessWidget {
  const SettingsAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.settings_rounded),
      tooltip: AppNavLabels.settings,
      onPressed: () => GoRouter.of(context).push(AppRoutes.settings),
    );
  }
}
