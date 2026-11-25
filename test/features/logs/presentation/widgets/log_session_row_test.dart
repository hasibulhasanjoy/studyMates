@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/presentation/widgets/log_badge.dart';
import 'package:studymates/features/logs/presentation/widgets/log_session_row.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/log_test_data.dart';
import '../../../../support/tz_zone_rules.dart';

/// Teal, subject color index 1 in the theme tokens.
const int kTealArgb = 0xFF2BB5A0;

late ZoneRules testZone;

Widget host(
  LogSessionItem item, {
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
  VoidCallback? onTap,
  VoidCallback? onIncompleteTap,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: LogSessionRow(
            item: item,
            zone: testZone,
            onTap: onTap,
            onIncompleteTap: onIncompleteTap,
          ),
        ),
      ),
    ),
  );
}

Color dotColor(WidgetTester tester) {
  final Iterable<Container> containers = tester.widgetList<Container>(
    find.descendant(
      of: find.byType(LogSessionRow),
      matching: find.byType(Container),
    ),
  );
  final Container dot = containers.firstWhere((Container container) {
    final Decoration? decoration = container.decoration;
    return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
  });
  return (dot.decoration! as BoxDecoration).color!;
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    testZone = TzZoneRules(tz.UTC);
  });

  final LogSessionItem completed = testCompletedItem(
    id: 's1',
    start: DateTime.utc(2026, 11, 10, 8),
    end: DateTime.utc(2026, 11, 10, 10),
  );

  group('LogSessionRow', () {
    testWidgets('shows plan, subject, range and active duration', (
      tester,
    ) async {
      await tester.pumpWidget(host(completed));

      expect(find.text('BCS \u203A English'), findsOneWidget);
      expect(find.text('8:00 AM \u2013 10:00 AM \u00B7 2h 0m'), findsOneWidget);
      expect(find.byType(LogBadge), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('uses the subject color when it overrides the plan', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            subjectColorArgb: kTealArgb,
          ),
        ),
      );

      expect(dotColor(tester), const Color(kTealArgb));
    });

    testWidgets('inherits the plan color when the subject has none', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            planColorArgb: kTestPlanColor,
          ),
        ),
      );

      expect(
        dotColor(tester),
        Color(subjectDisplayColor(kTestPlanColor, null)),
      );
    });

    testWidgets('a session without a subject shows only the plan', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            subjectName: null,
          ),
        ),
      );

      expect(find.text('BCS'), findsOneWidget);
      expect(find.textContaining('\u203A'), findsNothing);
    });

    testWidgets('marks a manual session', (tester) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            source: SessionSource.manual,
          ),
        ),
      );

      expect(find.text(kLogManualBadgeLabel), findsOneWidget);
      expect(find.text(kLogNeedsReviewBadgeLabel), findsNothing);
    });

    testWidgets('marks a session that needs review', (tester) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            needsReview: true,
          ),
        ),
      );

      expect(find.text(kLogNeedsReviewBadgeLabel), findsOneWidget);
      expect(find.text(kLogManualBadgeLabel), findsNothing);
    });

    testWidgets('warns about an unfinished session and hides its duration', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(testRunningItem(id: 's1', start: DateTime.utc(2026, 11, 10, 8))),
      );

      expect(find.text(kLogIncompleteBadgeLabel), findsOneWidget);
      expect(find.text('8:00 AM \u2013 \u2026'), findsOneWidget);
      expect(find.textContaining('\u00B7'), findsNothing);
    });

    testWidgets('tapping the warning badge opens recovery, not detail', (
      tester,
    ) async {
      int rowTaps = 0;
      int badgeTaps = 0;
      await tester.pumpWidget(
        host(
          testRunningItem(id: 's1', start: DateTime.utc(2026, 11, 10, 8)),
          onTap: () => rowTaps += 1,
          onIncompleteTap: () => badgeTaps += 1,
        ),
      );

      expect(
        tester.getSize(find.byType(LogBadge)).height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      await tester.tap(find.text(kLogIncompleteBadgeLabel));
      await tester.pump(kDurationFast);

      expect(badgeTaps, 1);
      expect(rowTaps, 0);
    });

    testWidgets('fits all three badges in a narrow row at 1.3 scale', (
      tester,
    ) async {
      final LogSessionItem base = testCompletedItem(
        id: 's1',
        start: DateTime.utc(2026, 11, 10, 8),
        end: DateTime.utc(2026, 11, 10, 9),
        source: SessionSource.manual,
        needsReview: true,
      );
      await tester.pumpWidget(
        host(
          LogSessionItem(
            session: base.session,
            planName: 'BCS',
            planColorArgb: base.planColorArgb,
            subjectName: '\u0997\u09A3\u09BF\u09A4',
            subjectColorArgb: null,
          ),
          width: 320,
          textScale: 1.3,
        ),
      );

      expect(find.text(kLogManualBadgeLabel), findsOneWidget);
      expect(find.text(kLogNeedsReviewBadgeLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping the row calls onTap', (tester) async {
      int taps = 0;
      await tester.pumpWidget(host(completed, onTap: () => taps += 1));

      await tester.tap(find.byType(LogSessionRow));
      await tester.pump(kDurationFast);

      expect(taps, 1);
    });

    testWidgets('keeps a 64 dp row with a 48 dp tap target', (tester) async {
      await tester.pumpWidget(host(completed));

      expect(
        tester.getSize(find.byType(LogSessionRow)).height,
        greaterThanOrEqualTo(kLogRowMinHeight),
      );
      expect(
        tester.getSize(find.byType(InkWell)).height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
    });

    testWidgets('ellipsizes a title that does not fit', (tester) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
            planName:
                'A very long plan name that cannot possibly fit on one line',
          ),
          width: 240,
        ),
      );

      expect(tester.takeException(), isNull);
      final Text title = tester.widget<Text>(
        find.textContaining('A very long plan name'),
      );
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);
    });

    testWidgets('renders in the dark theme', (tester) async {
      await tester.pumpWidget(
        host(
          testCompletedItem(
            id: 's1',
            start: DateTime.utc(2026, 11, 10, 8),
            end: DateTime.utc(2026, 11, 10, 9),
          ),
          theme: darkTheme,
        ),
      );

      expect(find.text('BCS \u203A English'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
