import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/active_session_label_provider.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:studymates/features/timer/presentation/widgets/mini_timer_bar.dart';
import 'package:studymates/features/timer/presentation/widgets/mini_timer_bar_view.dart';

Session _session({
  String planId = 'p1',
  String? subjectId,
  SessionStatus status = SessionStatus.running,
}) =>
    Session(
      id: 'session',
      planId: planId,
      subjectId: subjectId,
      startedAt: 1000,
      endedAt: null,
      status: status,
      source: SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: 1000,
      updatedAt: 1000,
      segments: const [],
    );

Future<void> pumpBar(WidgetTester tester, {
  required Stream<Session?> sessionStream,
  Duration elapsed = const Duration(minutes: 5),
  ActiveSessionLabel? label,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeSessionProvider.overrideWith((_) => sessionStream),
        elapsedProvider.overrideWithValue(elapsed),
        activeSessionLabelProvider.overrideWithValue(label ??
            const ActiveSessionLabel(planName: 'BCS', subjectName: 'English')),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => Scaffold(body: const MiniTimerBar()),
            ),
            GoRoute(
              path: '/focus',
              builder: (_, __) => const Scaffold(body: Text('Focus Screen')),
            ),
          ],
        ),
        theme: lightTheme,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> unmountBar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  group('MiniTimerBar', () {
    testWidgets('renders nothing when there is no active session', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream.value(null),
        label: null,
      );

      expect(find.byType(MiniTimerBarView), findsNothing);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('renders nothing while the session stream loads', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: const Stream<Session?>.empty(),
        label: null,
      );

      expect(find.byType(MiniTimerBarView), findsNothing);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('renders nothing when the session stream errors', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream<Session?>.error(Exception('boom')),
        label: null,
      );

      expect(find.byType(MiniTimerBarView), findsNothing);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('shows plan › subject and elapsed for a running session', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream.value(_session(subjectId: 's1')),
        elapsed: const Duration(hours: 1, minutes: 24, seconds: 5),
      );

      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.text('01:24:05'), findsOneWidget);
      expect(find.text('Studying'), findsOneWidget);
      expect(find.byIcon(Symbols.play_arrow), findsOneWidget);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('shows the plan name only when there is no subject', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream.value(_session(subjectId: null)),
        label: const ActiveSessionLabel(planName: 'General', subjectName: null),
      );

      expect(find.text('General'), findsOneWidget);
      expect(find.textContaining('›'), findsNothing);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('shows paused state with dimmed styling', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream.value(_session(
          subjectId: 's1',
          status: SessionStatus.paused,
        )),
        elapsed: const Duration(minutes: 10),
      );

      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.text('00:10:00'), findsOneWidget);
      expect(find.text('Paused'), findsOneWidget);
      expect(find.byIcon(Symbols.pause), findsOneWidget);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('tapping pushes the Focus Screen route', (
      WidgetTester tester,
    ) async {
      await pumpBar(
        tester,
        sessionStream: Stream.value(_session(subjectId: 's1')),
      );

      expect(find.byType(MiniTimerBarView), findsOneWidget);

      await tester.tap(find.byType(MiniTimerBarView));
      await tester.pumpAndSettle();

      expect(find.text('Focus Screen'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await unmountBar(tester);
    });

    testWidgets('shows and hides immediately as the session starts and stops',
      (WidgetTester tester) async {
        final controller = StreamController<Session?>();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeSessionProvider.overrideWith((_) => controller.stream),
              elapsedProvider.overrideWithValue(const Duration(minutes: 3)),
              activeSessionLabelProvider.overrideWithValue(
                const ActiveSessionLabel(planName: 'BCS', subjectName: 'English'),
              ),
            ],
            child: MaterialApp.router(
              routerConfig: GoRouter(
                initialLocation: '/',
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, __) => Scaffold(body: const MiniTimerBar()),
                  ),
                ],
              ),
              theme: lightTheme,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MiniTimerBarView), findsNothing);

        controller.add(_session(subjectId: 's1'));
        await tester.pumpAndSettle();
        expect(find.text('BCS › English'), findsOneWidget);
        expect(find.text('00:03:00'), findsOneWidget);

        controller.add(null);
        await tester.pumpAndSettle();
        expect(find.byType(MiniTimerBarView), findsNothing);
        expect(tester.takeException(), isNull);

        await controller.close();
        await unmountBar(tester);
      },
    );
  });
}
