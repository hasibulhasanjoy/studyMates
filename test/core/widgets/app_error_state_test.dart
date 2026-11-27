import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';

Widget _host(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  group('T-37 AppErrorState', () {
    testWidgets('shows the calm generic line and a retry action', (
      tester,
    ) async {
      await tester.pumpWidget(_host(AppErrorState(onRetry: () {})));

      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
      expect(find.text(EmptyStateCopy.tryAgain), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('fires the retry callback', (tester) async {
      int retries = 0;
      await tester.pumpWidget(
        _host(AppErrorState(onRetry: () => retries += 1)),
      );

      await tester.tap(find.text(EmptyStateCopy.tryAgain));
      await tester.pump();
      expect(retries, 1);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('never renders the raw error or stack trace', (tester) async {
      await tester.pumpWidget(
        _host(
          AppErrorState(
            onRetry: () {},
            error: StateError('boom-detail'),
            stackTrace: StackTrace.fromString('secret-frame'),
          ),
        ),
      );

      expect(find.textContaining('boom-detail'), findsNothing);
      expect(find.textContaining('secret-frame'), findsNothing);
      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('retry meets the touch target', (tester) async {
      await tester.pumpWidget(_host(AppErrorState(onRetry: () {})));

      final Size size = tester.getSize(find.byType(FilledButton));
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('compact passes through to the illustration', (tester) async {
      await tester.pumpWidget(
        _host(AppErrorState(onRetry: () {}, compact: true)),
      );

      final Size size = tester.getSize(
        find.byKey(const Key('empty_state_illustration')),
      );
      expect(size.width, kEmptyIllustrationCompactSize);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('renders in dark mode', (tester) async {
      await tester.pumpWidget(
        _host(AppErrorState(onRetry: () {}), theme: darkTheme),
      );

      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
