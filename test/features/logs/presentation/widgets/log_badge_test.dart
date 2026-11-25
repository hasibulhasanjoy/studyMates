@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/logs/presentation/widgets/log_badge.dart';

Widget host(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? lightTheme,
  home: Scaffold(body: Center(child: child)),
);

ShapeDecoration decorationOf(WidgetTester tester) {
  final DecoratedBox box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: find.byType(LogBadge),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );
  return box.decoration as ShapeDecoration;
}

void main() {
  group('LogBadge', () {
    testWidgets('renders the label as a single line of label text', (
      tester,
    ) async {
      await tester.pumpWidget(host(const LogBadge(label: 'MANUAL')));

      final Text text = tester.widget<Text>(find.text('MANUAL'));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.style?.fontFamily, 'Inter');
      expect(text.style?.fontSize, 13);
      expect(tester.takeException(), isNull);
    });

    testWidgets('neutral tone uses quiet secondary colors', (tester) async {
      await tester.pumpWidget(host(const LogBadge(label: 'MANUAL')));

      final ColorScheme scheme = lightTheme.colorScheme;
      expect(
        tester.widget<Text>(find.text('MANUAL')).style?.color,
        scheme.onSurfaceVariant,
      );
      expect(decorationOf(tester).color, scheme.surfaceContainerHighest);
      expect(decorationOf(tester).shape, isA<StadiumBorder>());
    });

    testWidgets('warning tone uses the warning color in both themes', (
      tester,
    ) async {
      for (final (ThemeData theme, AppColors colors)
          in <(ThemeData, AppColors)>[
            (lightTheme, AppColors.light),
            (darkTheme, AppColors.dark),
          ]) {
        await tester.pumpWidget(
          host(
            const LogBadge(
              label: 'Still running or missing end',
              tone: LogBadgeTone.warning,
            ),
            theme: theme,
          ),
        );
        // Let the theme animation settle so the new palette is applied.
        await tester.pump(kDurationNormal);

        expect(
          tester
              .widget<Text>(find.text('Still running or missing end'))
              .style
              ?.color,
          colors.warning,
        );
        expect(
          decorationOf(tester).color,
          colors.warning.withValues(alpha: kWarningBadgeBackgroundAlpha / 255),
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tappable badge keeps a 48dp target and reports taps', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        host(
          LogBadge(
            label: 'Still running or missing end',
            tone: LogBadgeTone.warning,
            onTap: () => taps++,
          ),
        ),
      );

      expect(
        tester.getSize(find.byType(LogBadge)).height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      expect(
        tester.getSize(find.byType(LogBadge)).width,
        greaterThanOrEqualTo(kMinTouchTarget),
      );

      await tester.tap(find.text('Still running or missing end'));
      expect(taps, 1);
    });

    testWidgets('long labels ellipsize in a narrow slot', (tester) async {
      await tester.pumpWidget(
        host(
          const SizedBox(
            width: 120,
            child: LogBadge(
              label: 'Still running or missing end',
              tone: LogBadgeTone.warning,
            ),
          ),
        ),
      );

      expect(find.text('Still running or missing end'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('survives a 1.3 text scale without overflowing', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const Scaffold(
            body: Center(
              child: LogBadge(
                label: 'NEEDS REVIEW',
                tone: LogBadgeTone.warning,
              ),
            ),
          ),
        ),
      );

      expect(find.text('NEEDS REVIEW'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
