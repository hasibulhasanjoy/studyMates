@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/presentation/widgets/session_header_card.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';

const int kPlanArgb = 0xFF5B5BD6;
const int kSubjectArgb = 0xFF2BB5A0;

Widget host({
  String planName = 'General',
  String? subjectName = 'English',
  int planColorArgb = kPlanArgb,
  int? subjectColorArgb = kSubjectArgb,
  int totalDurationMs = 100 * 60 * 1000,
  VoidCallback? onTap,
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: SessionHeaderCard(
            planName: planName,
            subjectName: subjectName,
            planColorArgb: planColorArgb,
            subjectColorArgb: subjectColorArgb,
            studyDate: DateTime.utc(2026, 11, 10),
            totalDurationMs: totalDurationMs,
            onTap: onTap,
          ),
        ),
      ),
    ),
  );
}

Color dotColor(WidgetTester tester) {
  final Iterable<Container> containers = tester.widgetList<Container>(
    find.descendant(
      of: find.byType(SessionHeaderCard),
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
  testWidgets('shows plan, subject, study date and total duration', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(onTap: () {}));

    expect(find.text('General › English'), findsOneWidget);
    expect(find.text('Tue 10 Nov · 1h 40m'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('shows No subject when the session has none', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(subjectName: null, subjectColorArgb: null));
    expect(find.text('General › No subject'), findsOneWidget);
  });

  testWidgets('uses the subject color override, else the plan color', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    expect(dotColor(tester), const Color(kSubjectArgb));

    await tester.pumpWidget(host(subjectColorArgb: null));
    expect(
      dotColor(tester),
      Color(subjectDisplayColor(kPlanArgb, null)),
    );
  });

  testWidgets('tapping opens the picker only when enabled', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(host(onTap: () => taps++));
    await tester.tap(find.byType(SessionHeaderCard));
    expect(taps, 1);

    await tester.pumpWidget(host());
    await tester.tap(find.byType(SessionHeaderCard));
    expect(taps, 1);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('a long subject wraps to at most two lines at scale 1.3', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        planName: 'A very long plan name',
        subjectName: 'A subject with a long name',
        width: 320,
        textScale: 1.3,
        onTap: () {},
      ),
    );
    expect(tester.takeException(), isNull);
    final Text title = tester.widget<Text>(
      find.text('A very long plan name › A subject with a long name'),
    );
    expect(title.maxLines, 2);
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(host(theme: darkTheme, onTap: () {}));
    expect(find.text('General › English'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
