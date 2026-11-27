import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/main.dart';

import 'core/db/db_test_utils.dart';
import 'support/onboarding_test_support.dart';

void main() {
  testWidgets('app boots to the Today screen', (
    WidgetTester tester,
  ) async {
    final db = openMemoryDb();
    await db.select(db.plans).get();
    await markOnboardingDone(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const StudyMatesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Today'), findsWidgets);
    expect(find.textContaining('Placeholder'), findsNothing);

    await db.close();
  });
}
