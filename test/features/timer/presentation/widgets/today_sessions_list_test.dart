import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';
import 'package:studymates/features/timer/presentation/widgets/today_sessions_list.dart';

import '../../../../support/tz_zone_rules.dart';

TodaySessionRow row({
  required String sessionId,
  required String planId,
  String? subjectId,
  required String title,
  required int colorArgb,
  required int startedAtMs,
  required int endedAtMs,
  required int durationMs,
}) => TodaySessionRow(
  sessionId: sessionId,
  planId: planId,
  subjectId: subjectId,
  title: title,
  colorArgb: colorArgb,
  startedAtMs: startedAtMs,
  endedAtMs: endedAtMs,
  durationMs: durationMs,
);

void main() {
  group('TodaySessionsList', () {
    late ZoneRules zone;

    setUpAll(() {
      tzdata.initializeTimeZones();
      zone = TzZoneRules(tz.UTC);
    });

    testWidgets('shows header and rows', (tester) async {
      final rows = [
        row(
          sessionId: 's1',
          planId: 'p1',
          subjectId: 'subj1',
          title: 'English',
          colorArgb: 0xFF5B5BD6,
          startedAtMs: DateTime.utc(2026, 11, 11, 8, 0).millisecondsSinceEpoch,
          endedAtMs: DateTime.utc(2026, 11, 11, 9, 10).millisecondsSinceEpoch,
          durationMs: 70 * 60 * 1000,
        ),
        row(
          sessionId: 's2',
          planId: 'p1',
          title: 'Math',
          colorArgb: 0xFF2BB5A0,
          startedAtMs: DateTime.utc(2026, 11, 11, 10, 0).millisecondsSinceEpoch,
          endedAtMs: DateTime.utc(2026, 11, 11, 11, 30).millisecondsSinceEpoch,
          durationMs: 90 * 60 * 1000,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodaySessionsList(rows: rows, zone: zone),
          ),
        ),
      );

      expect(find.text("Today's sessions"), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Math'), findsOneWidget);
      expect(find.text('8:00 AM – 9:10 AM'), findsOneWidget);
      expect(find.text('10:00 AM – 11:30 AM'), findsOneWidget);
      expect(find.text('1h 10m'), findsOneWidget);
      expect(find.text('1h 30m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rows appear in the order given', (tester) async {
      final rows = [
        row(
          sessionId: 's1',
          planId: 'p1',
          title: 'First',
          colorArgb: 0xFF5B5BD6,
          startedAtMs: DateTime.utc(2026, 11, 11, 8, 0).millisecondsSinceEpoch,
          endedAtMs: DateTime.utc(2026, 11, 11, 9, 0).millisecondsSinceEpoch,
          durationMs: 60 * 60 * 1000,
        ),
        row(
          sessionId: 's2',
          planId: 'p1',
          title: 'Second',
          colorArgb: 0xFF2BB5A0,
          startedAtMs: DateTime.utc(2026, 11, 11, 10, 0).millisecondsSinceEpoch,
          endedAtMs: DateTime.utc(2026, 11, 11, 11, 0).millisecondsSinceEpoch,
          durationMs: 60 * 60 * 1000,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodaySessionsList(rows: rows, zone: zone),
          ),
        ),
      );

      final first = tester.getTopLeft(find.text('First'));
      final second = tester.getTopLeft(find.text('Second'));
      expect(first.dy, lessThan(second.dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the shared idle empty state with an add action', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodaySessionsList(
              rows: const [],
              zone: zone,
              onAddPastSession: () => taps++,
            ),
          ),
        ),
      );

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(EmptyStateCopy.todayIdle), findsOneWidget);
      expect(find.text(EmptyStateCopy.addPastSession), findsOneWidget);

      await tester.tap(find.text(EmptyStateCopy.addPastSession));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('while active, explains that the session appears after stop', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodaySessionsList(
              rows: const [],
              zone: zone,
              isActive: true,
              onAddPastSession: () {},
            ),
          ),
        ),
      );

      expect(find.text(EmptyStateCopy.todayRunning), findsOneWidget);
      expect(find.text(EmptyStateCopy.addPastSession), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('long titles ellipsize', (tester) async {
      final rows = [
        row(
          sessionId: 's1',
          planId: 'p1',
          title: 'A very long subject name that should ellipsize',
          colorArgb: 0xFF5B5BD6,
          startedAtMs: DateTime.utc(2026, 11, 11, 8, 0).millisecondsSinceEpoch,
          endedAtMs: DateTime.utc(2026, 11, 11, 9, 0).millisecondsSinceEpoch,
          durationMs: 60 * 60 * 1000,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodaySessionsList(rows: rows, zone: zone),
          ),
        ),
      );

      expect(
        find.text('A very long subject name that should ellipsize'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in both light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: TodaySessionsList(
                rows: [
                  row(
                    sessionId: 's1',
                    planId: 'p1',
                    title: 'English',
                    colorArgb: 0xFF5B5BD6,
                    startedAtMs: DateTime.utc(
                      2026,
                      11,
                      11,
                      8,
                      0,
                    ).millisecondsSinceEpoch,
                    endedAtMs: DateTime.utc(
                      2026,
                      11,
                      11,
                      9,
                      0,
                    ).millisecondsSinceEpoch,
                    durationMs: 60 * 60 * 1000,
                  ),
                ],
                zone: zone,
              ),
            ),
          ),
        );

        expect(find.text('English'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('renders at text scale 1.3 without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: TodaySessionsList(
              rows: [
                row(
                  sessionId: 's1',
                  planId: 'p1',
                  title: 'English',
                  colorArgb: 0xFF5B5BD6,
                  startedAtMs: DateTime.utc(
                    2026,
                    11,
                    11,
                    8,
                    0,
                  ).millisecondsSinceEpoch,
                  endedAtMs: DateTime.utc(
                    2026,
                    11,
                    11,
                    9,
                    0,
                  ).millisecondsSinceEpoch,
                  durationMs: 60 * 60 * 1000,
                ),
              ],
              zone: zone,
            ),
          ),
        ),
      );

      expect(find.text('English'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
