import 'package:flutter_test/flutter_test.dart';
import 'package:my_tools/main.dart';

void main() {
  testWidgets('My Tools app renders Home page and tools list',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyToolsApp());

    expect(find.text('My Tools'), findsOneWidget);
    expect(find.text('Welcome to My Tools'), findsOneWidget);
    expect(find.text('Monthly Rate List'), findsOneWidget);
    expect(find.text('Late Attendance Tracker'), findsOneWidget);
  });
}
