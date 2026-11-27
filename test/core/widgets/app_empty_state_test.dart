import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';

Widget _host(Widget child, {ThemeData? theme, double? textScale}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? appChild) {
      if (textScale == null) return appChild!;
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      );
    },
    home: Scaffold(body: child),
  );
}

void main() {
  group('T-37 AppEmptyState', () {
    testWidgets('shows the message and optional title', (tester) async {
      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'A title',
            message: 'A friendly line.',
          ),
        ),
      );

      expect(find.text('A title'), findsOneWidget);
      expect(find.text('A friendly line.'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('hides the action when no label is given', (tester) async {
      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNothing);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('fires the action once and meets the touch target', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(
          AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
            actionLabel: 'Add a session',
            onAction: () => taps += 1,
          ),
        ),
      );

      final Size size = tester.getSize(find.byType(FilledButton));
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));

      await tester.tap(find.text('Add a session'));
      await tester.pump();
      expect(taps, 1);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('compact uses a smaller illustration', (tester) async {
      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
          ),
        ),
      );
      final Size normal = tester.getSize(
        find.byKey(const Key('empty_state_illustration')),
      );

      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
            compact: true,
          ),
        ),
      );
      final Size compact = tester.getSize(
        find.byKey(const Key('empty_state_illustration')),
      );

      expect(normal.width, kEmptyIllustrationSize);
      expect(compact.width, kEmptyIllustrationCompactSize);
      expect(compact.width, lessThan(normal.width));
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('survives 360x480 at 1.3 text scale', (tester) async {
      tester.view.physicalSize = const Size(360, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _host(
          AppEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No subjects yet',
            message:
                'No subjects in this plan yet. Add one to see what you study.',
            actionLabel: 'Add subject',
            onAction: () {},
          ),
          textScale: 1.3,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Add subject'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('does not nest a scroll view inside a ListView', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          ListView(
            children: const <Widget>[
              AppEmptyState(
                icon: Icons.menu_book_outlined,
                message: 'A friendly line.',
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('A friendly line.'), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('renders in light and dark themes', (tester) async {
      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
            actionLabel: 'Try again',
            onAction: _noop,
          ),
        ),
      );
      expect(find.text('A friendly line.'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          const AppEmptyState(
            icon: Icons.menu_book_outlined,
            message: 'A friendly line.',
            actionLabel: 'Try again',
            onAction: _noop,
          ),
          theme: darkTheme,
        ),
      );
      expect(find.text('A friendly line.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}

void _noop() {}
