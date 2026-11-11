import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/main.dart';

void main() {
  testWidgets('app boots to the placeholder screen', (WidgetTester tester) async {
    await tester.pumpWidget(const StudyMatesApp());

    expect(find.text('StudyMates'), findsOneWidget);
  });
}
