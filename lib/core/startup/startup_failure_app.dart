import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/empty_state_copy.dart';

/// Closes the app so the user can reopen it and retry.
void closeApp() {
  unawaited(SystemNavigator.pop());
}

/// The only UI shown when the local database cannot be opened at startup.
///
/// The real app never starts without its database, so this screen replaces it
/// instead of leaving the user on a blank window. It shows one calm, generic
/// message and a button that closes the app.
class StartupFailureApp extends StatelessWidget {
  /// Creates the startup failure app; [onClose] is called by the button.
  const StartupFailureApp({super.key, required this.onClose});

  /// Called when the user taps `Close app`.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudyMate',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: ThemeMode.system,
      home: Scaffold(
        body: SafeArea(
          child: AppEmptyState(
            icon: Icons.error_outline,
            title: EmptyStateCopy.startupFailureTitle,
            message: EmptyStateCopy.startupFailure,
            actionLabel: EmptyStateCopy.closeApp,
            onAction: onClose,
          ),
        ),
      ),
    );
  }
}
