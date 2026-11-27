import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/dashboard/presentation/day_detail_screen.dart';
import '../../features/logs/presentation/session_detail_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/plans/presentation/library_screen.dart';
import '../../features/plans/presentation/plan_detail_screen.dart';
import '../../features/plans/presentation/subject_detail_screen.dart';
import '../../features/recovery/presentation/set_end_time_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/timer/presentation/screens/focus_screen.dart';
import '../../features/settings/presentation/settings_providers.dart';
import '../widgets/app_shell.dart';
import 'app_routes.dart';
import 'app_destinations.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Pure onboarding gate, kept separate so its whole matrix is unit-testable.
///
/// [onboardingDone] is null while the first settings read is in flight. The
/// app holds on [AppRoutes.launch] until that read resolves, so a fresh
/// install never flashes Today. Once done, onboarding is never shown again.
String? onboardingRedirect({
  required bool? onboardingDone,
  required String location,
}) {
  if (onboardingDone == null) {
    return location == AppRoutes.launch ? null : AppRoutes.launch;
  }
  if (onboardingDone) {
    if (location == AppRoutes.onboarding || location == AppRoutes.launch) {
      return AppRoutes.today;
    }
    return null;
  }
  return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;
}

final routerProvider = Provider<GoRouter>((ref) {
  // One router for the app's lifetime: only the listenable changes, so
  // navigation state (branches, stacks) survives every settings update.
  final ValueNotifier<bool?> onboardingDone = ValueNotifier<bool?>(null);
  final GoRouter router = _buildRouter(onboardingDone);

  ref.listen(onboardingDoneOrNullProvider, (previous, next) {
    if (onboardingDone.value != next) onboardingDone.value = next;
  }, fireImmediately: true);

  ref.onDispose(() {
    router.dispose();
    onboardingDone.dispose();
  });
  return router;
});

GoRouter _buildRouter(ValueNotifier<bool?> onboardingDone) {
  return GoRouter(
    initialLocation: AppRoutes.today,
    navigatorKey: rootNavigatorKey,
    refreshListenable: onboardingDone,
    redirect: (context, state) => onboardingRedirect(
      onboardingDone: onboardingDone.value,
      location: state.matchedLocation,
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell),
        branches: appDestinations
            .map(
              (dest) => StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: dest.path,
                    pageBuilder: (context, state) => NoTransitionPage(
                      key: state.pageKey,
                      child: dest.builder(context),
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
      GoRoute(
        path: AppRoutes.launch,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const Scaffold(body: SizedBox.shrink()),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.focus,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FocusScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.setEndTime}/:sessionId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            SetEndTimeScreen(sessionId: state.pathParameters['sessionId']!),
      ),
      GoRoute(
        path: AppRoutes.library,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const LibraryScreen(),
        routes: [
          GoRoute(
            path: '${AppRoutes.planSegment}/:${AppRoutes.planIdParam}',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => PlanDetailScreen(
              planId: state.pathParameters[AppRoutes.planIdParam]!,
            ),
            routes: [
              GoRoute(
                path:
                    '${AppRoutes.subjectSegment}/:${AppRoutes.subjectIdParam}',
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) => SubjectDetailScreen(
                  planId: state.pathParameters[AppRoutes.planIdParam]!,
                  subjectId: state.pathParameters[AppRoutes.subjectIdParam]!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.sessionNew,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SessionDetailScreen(sessionId: null),
      ),
      GoRoute(
        path: '${AppRoutes.sessionDetail}/:sessionId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            SessionDetailScreen(sessionId: state.pathParameters['sessionId']),
      ),
      GoRoute(
        path: '${AppRoutes.dayDetail}/:date',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            DayDetailScreen(date: state.pathParameters['date']!),
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Page not found',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go(AppRoutes.today),
              child: const Text('Go to Today'),
            ),
          ],
        ),
      ),
    ),
  );
}
