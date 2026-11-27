import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_loading.dart';

Widget _host(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  group('T-37 AppLoading', () {
    testWidgets('shows one progress indicator without settling', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const AppLoading()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('full and compact sizes come from tokens', (tester) async {
      await tester.pumpWidget(_host(const AppLoading()));
      final Size full = tester.getSize(
        find.descendant(
          of: find.byType(AppLoading),
          matching: find.byType(SizedBox),
        ),
      );
      expect(full.width, kLoadingIndicatorSize);

      await tester.pumpWidget(_host(const AppLoading(compact: true)));
      final Size compact = tester.getSize(
        find.descendant(
          of: find.byType(AppLoading),
          matching: find.byType(SizedBox),
        ),
      );
      expect(compact.width, kLoadingIndicatorCompactSize);
      expect(compact.width, lessThan(full.width));
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('renders in dark mode', (tester) async {
      await tester.pumpWidget(
        _host(const AppLoading(compact: true), theme: darkTheme),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
