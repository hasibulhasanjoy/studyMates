import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/main.dart';

void main() {
  testWidgets('app boots to the placeholder screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: StudyMatesApp()));
    await tester.pumpAndSettle();

    // App boots to Today placeholder screen (T-14)
    expect(find.textContaining('Today'), findsWidgets);
    expect(find.textContaining('Placeholder'), findsOneWidget);
  });
}
