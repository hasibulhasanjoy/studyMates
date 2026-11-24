@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/presentation/widgets/log_day_header.dart';

Widget host(
  Widget child, {
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('LogDayHeader', () {
    testWidgets('shows the date label and the day total', (tester) async {
      await tester.pumpWidget(
        host(
          const LogDayHeader(
            label: 'Today',
            total: Duration(hours: 1, minutes: 40),
          ),
        ),
      );

      expect(find.text('Today'), findsOneWidget);
      expect(find.text('1h 40m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows zero as 0m', (tester) async {
      await tester.pumpWidget(
        host(const LogDayHeader(label: 'Yesterday', total: Duration.zero)),
      );

      expect(find.text('0m'), findsOneWidget);
    });

    testWidgets('puts the label left of the total', (tester) async {
      await tester.pumpWidget(
        host(
          const LogDayHeader(label: 'Wed, 4 Nov', total: Duration(minutes: 45)),
        ),
      );

      expect(
        tester.getCenter(find.text('Wed, 4 Nov')).dx,
        lessThan(tester.getCenter(find.text('45m')).dx),
      );
    });

    testWidgets('renders in both themes', (tester) async {
      for (final ThemeData theme in <ThemeData>[lightTheme, darkTheme]) {
        await tester.pumpWidget(
          host(
            const LogDayHeader(label: 'Today', total: Duration(minutes: 45)),
            theme: theme,
          ),
        );

        expect(find.text('Today'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('ellipsizes a long label and keeps the total visible', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LogDayHeader(
            label: 'Wednesday, 4 November 2026 - a very long day label',
            total: Duration(minutes: 45),
          ),
          width: 220,
          textScale: 1.3,
        ),
      );

      expect(find.text('45m'), findsOneWidget);
      final Text label = tester.widget<Text>(find.textContaining('Wednesday'));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });
  });
}
