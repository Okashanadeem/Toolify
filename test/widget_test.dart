import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_tools/main.dart';

void main() {
  testWidgets('Home page, sidebar, and About page render properly',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyToolsApp());

    expect(find.text('My Tools'), findsOneWidget);
    expect(find.text('Welcome to My Tools'), findsOneWidget);
    expect(find.text('Monthly Rate List'), findsOneWidget);
    expect(find.text('Late Attendance Tracker'), findsOneWidget);

    // Open the sidebar drawer
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    final aboutTile = find.text('About / Contact Developer');
    expect(aboutTile, findsOneWidget);

    // Navigate to About page
    await tester.tap(aboutTile);
    await tester.pumpAndSettle();

    expect(find.text('About Developer'), findsOneWidget);
    expect(find.text('Made by Okasha Nadeem'), findsOneWidget);
    expect(find.text('https://okashadev.vercel.app'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('03013343169'), 100);
    expect(find.text('03013343169'), findsOneWidget);
  });
}
