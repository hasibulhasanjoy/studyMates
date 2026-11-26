import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/plans/presentation/widgets/subject_list_tile.dart';

void main() {
  group('T-10 step 4: SubjectListTile', () {
    final planColor = kSubjectIndigo.toARGB32();

    final subject = Subject(
      id: 'subject-1',
      planId: 'plan-1',
      name: 'English',
      color: null,
      isArchived: false,
      createdAt: 0,
      updatedAt: 0,
    );

    testWidgets('shows the subject name and its total from the provider', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(SubjectListTile(subject: subject, planColor: planColor)),
      );

      expect(find.text('English'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
    });

    testWidgets('a non-zero total renders through the shared formatter', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SubjectListTile(subject: subject, planColor: planColor),
          total: const AsyncData<int>(5400000),
        ),
      );

      expect(find.text('1h 30m'), findsOneWidget);
      expect(find.text('0m'), findsNothing);
    });

    testWidgets('a loading total shows a dash, never a fake zero', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SubjectListTile(subject: subject, planColor: planColor),
          total: const AsyncLoading<int>(),
        ),
      );

      expect(find.text('0m'), findsNothing);
      expect(find.text('–'), findsOneWidget);
    });

    testWidgets('the dot uses the inherited plan color and an explicit '
        'override when one is set', (tester) async {
      await tester.pumpWidget(
        _wrap(SubjectListTile(subject: subject, planColor: planColor)),
      );
      expect(_dotColor(tester), Color(subjectDisplayColor(planColor, null)));

      const override = kSubjectCoral;
      await tester.pumpWidget(
        _wrap(
          SubjectListTile(
            subject: subject.copyWith(color: override.toARGB32()),
            planColor: planColor,
          ),
        ),
      );
      expect(_dotColor(tester), override);
    });

    testWidgets('an archived subject shows the Archived label', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SubjectListTile(
            subject: subject.copyWith(isArchived: true),
            planColor: planColor,
          ),
        ),
      );

      expect(find.text('Archived'), findsOneWidget);
    });

    testWidgets('a normal subject does not show the Archived label', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(SubjectListTile(subject: subject, planColor: planColor)),
      );

      expect(find.text('Archived'), findsNothing);
    });

    testWidgets('the row is at least 48dp high', (tester) async {
      await tester.pumpWidget(
        _wrap(SubjectListTile(subject: subject, planColor: planColor)),
      );

      final row = tester.renderObject<RenderBox>(find.byType(SubjectListTile));
      expect(
        row.size.height,
        greaterThanOrEqualTo(kMinTouchTarget),
        reason: 'the whole row must be a valid tap target',
      );
    });

    testWidgets('a long Latin name does not overflow at text scale 1.3', (
      tester,
    ) async {
      final longName = 'A' * 40;

      await tester.pumpWidget(
        _wrap(
          SubjectListTile(
            subject: subject.copyWith(name: longName),
            planColor: planColor,
          ),
          textScale: 1.3,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(longName), findsOneWidget);
    });

    testWidgets('a Bangla name does not overflow at text scale 1.3', (
      tester,
    ) async {
      const banglaName =
          'ইংরেজি বিষয়ের নাম অনেক লম্বা হয়ে গেলে এটিও ঠিকভাবে '
          'দেখানো উচিত';

      await tester.pumpWidget(
        _wrap(
          SubjectListTile(
            subject: subject.copyWith(name: banglaName),
            planColor: planColor,
          ),
          textScale: 1.3,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(banglaName), findsOneWidget);
    });
  });
}

/// The color of the tile's leading dot.
Color _dotColor(WidgetTester tester) {
  final container = tester.widget<Container>(
    find.byKey(const Key('subject_color_dot')),
  );
  final decoration = container.decoration! as BoxDecoration;
  return decoration.color!;
}

/// Wraps a widget in the app theme with realistic width constraints.
Widget _wrap(
  Widget child, {
  double textScale = 1,
  AsyncValue<int> total = const AsyncData<int>(0),
}) => ProviderScope(
  overrides: [subjectTotalMsProvider.overrideWith((ref, id) => total)],
  child: MaterialApp(
  theme: lightTheme,
  builder: (context, appChild) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: appChild!,
  ),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: child,
        ),
      ),
    ),
  ),
);