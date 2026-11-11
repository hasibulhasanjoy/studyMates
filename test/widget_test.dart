import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/main.dart';

void main() {
  testWidgets('app boots to the placeholder screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: StudyMatesApp()),
    );

    expect(find.text('StudyMates'), findsOneWidget);
  });
}
