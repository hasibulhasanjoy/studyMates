import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/db/app_database.dart';
import 'core/db/database_location.dart';
import 'core/lifecycle/app_lifecycle_provider.dart';
import 'core/theme/theme.dart';
import 'core/router/app_router.dart';
import 'core/widgets/undo_snackbar_host.dart';
import 'features/recovery/presentation/providers/launch_sequence_controller.dart';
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

class StudyMatesApp extends ConsumerStatefulWidget {
  const StudyMatesApp({super.key});

  @override
  ConsumerState<StudyMatesApp> createState() => _StudyMatesAppState();
}

class _StudyMatesAppState extends ConsumerState<StudyMatesApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // T-26: run the launch sequence once per cold start. It must not run
    // inside initState, because Riverpod forbids modifying a provider during
    // a widget life-cycle. The first frame cannot show the T-24 banner yet
    // (the active-session stream is still loading), and from the second frame
    // on the sequence is `running`, which suppresses the banner (D6).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(launchSequenceControllerProvider.notifier)
            .run(LaunchTrigger.launch),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(
      ref
          .read(launchSequenceControllerProvider.notifier)
          .run(LaunchTrigger.resume),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
