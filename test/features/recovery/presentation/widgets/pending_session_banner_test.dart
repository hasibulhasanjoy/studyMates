import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/recovery/presentation/widgets/pending_session_banner.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/tz_zone_rules.dart';

const String _title = 'Unfinished session from Tue 10 Nov, 8:00 PM';
const PendingSessionInfo _pending = PendingSessionInfo(
  sessionId: 's1',
  startedAtMs: 1794340800000,
);

Widget _host({
  required Widget child,
  ThemeData? theme,
  PendingSessionInfo? pending = _pending,
  TzZoneRules? zone,
}) {
  return ProviderScope(
    overrides: [
      pendingSessionProvider.overrideWithValue(pending),
      zoneRulesProvider.overrideWithValue(zone ?? TzZoneRules(tz.UTC)),
    ],
    child: MaterialApp(
      theme: theme ?? lightTheme,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  testWidgets('the slot renders nothing without a pending session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        pending: null,
        child: const PendingSessionBannerSlot(),
      ),
    );

    expect(find.byType(PendingSessionBanner), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the exact title and the Set end time label', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(child: const PendingSessionBannerSlot()),
    );

    expect(find.text(_title), findsOneWidget);
    expect(find.text(kPendingBannerActionLabel), findsOneWidget);
    expect(find.byType(PendingSessionBanner), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping opens /end-time/:sessionId on the router', (
    WidgetTester tester,
  ) async {
    final GoRouter router = GoRouter(
      initialLocation: '/today',
      routes: <RouteBase>[
        GoRoute(
          path: '/today',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: PendingSessionBannerSlot()),
        ),
        GoRoute(
          path: '/end-time/:sessionId',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            body: Text('end time ${state.pathParameters['sessionId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pendingSessionProvider.overrideWithValue(_pending),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(PendingSessionBanner));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('end time s1'), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.matches.last.matchedLocation,
      '/end-time/s1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders in the light and dark themes from the extension', (
    WidgetTester tester,
  ) async {
    for (final (ThemeData theme, AppColors colors) in <
      (ThemeData, AppColors)
    >[(lightTheme, AppColors.light), (darkTheme, AppColors.dark)]) {
      await tester.pumpWidget(
        _host(
          theme: theme,
          child: const PendingSessionBanner(title: _title, onTap: _noop),
        ),
      );
      // MaterialApp animates theme changes; finish it before reading colors.
      await tester.pump(const Duration(milliseconds: 300));

      final Material material = tester.widget<Material>(
        find.descendant(
          of: find.byType(PendingSessionBanner),
          matching: find.byType(Material),
        ),
      );
      expect(
        material.color,
        colors.warning.withValues(
          alpha: kPendingBannerBackgroundAlpha / 255,
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('lays out at 320dp and text scale 1.3 with a 48dp target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: PendingSessionBanner(title: _title, onTap: _noop),
            ),
          ),
        ),
      ),
    );

    expect(find.text(_title), findsOneWidget);
    expect(
      tester.getSize(find.byType(PendingSessionBanner)).height,
      greaterThanOrEqualTo(kMinTouchTarget),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('is one button semantics node labelled with the title', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(
      _host(
        child: const PendingSessionBanner(title: _title, onTap: _noop),
      ),
    );

    final SemanticsData data = tester
        .getSemantics(find.byType(PendingSessionBanner))
        .getSemanticsData();
    expect(data.label, '$_title $kPendingBannerActionLabel');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(
      find.bySemanticsLabel('$_title $kPendingBannerActionLabel'),
      findsOneWidget,
    );

    handle.dispose();
  });

  testWidgets('the slot applies the injected zone to the started_at', (
    WidgetTester tester,
  ) async {
    final TzZoneRules newYork = TzZoneRules(tz.getLocation('America/New_York'));
    await tester.pumpWidget(
      _host(
        zone: newYork,
        pending: const PendingSessionInfo(
          sessionId: 's1',
          startedAtMs: 1794358800000,
        ),
        child: const PendingSessionBannerSlot(),
      ),
    );

    expect(
      find.text('Unfinished session from Tue 10 Nov, 8:00 PM'),
      findsOneWidget,
    );
  });
}

void _noop() {}
