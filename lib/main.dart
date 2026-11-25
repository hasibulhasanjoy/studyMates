import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/db/app_database.dart';
import 'core/db/database_location.dart';
import 'core/lifecycle/app_lifecycle_provider.dart';
import 'core/theme/theme.dart';
import 'core/router/app_router.dart';
import 'core/widgets/undo_snackbar_host.dart';
import 'features/timer/presentation/timer_external_change_listener.dart';
import 'features/timer/presentation/timer_providers.dart';
import 'features/timer/presentation/providers/timer_notification_coordinator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase(openAppConnection());
  await db.doWhenOpened((executor) async {});
  runApp(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const StudyMatesApp(),
    ),
  );
}

class StudyMatesApp extends ConsumerWidget {
  const StudyMatesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    // Keep the lifecycle observer and the active-session stream warm from app
    // start so an active session is restored silently on launch (T-12, §8.3).
    // `listen` (not `watch`) so neither a lifecycle change nor a session change
    // rebuilds the whole app; screens read these where they actually need them.
    ref.listen(appLifecycleProvider, (_, __) {});
    ref.listen(activeSessionProvider, (_, __) {});

    // T-17: keep the persistent timer notification in sync with the active
    // session, the setting and the permission state. Lives for the whole app
    // (not autoDispose) so a state change while the app is in the background
    // still triggers a sync.
    ref.listen(timerNotificationCoordinatorProvider, (_, __) {});

    return TimerExternalChangeListener(
      child: MaterialApp.router(
        title: 'StudyMates',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) =>
            UndoSnackbarHost(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
