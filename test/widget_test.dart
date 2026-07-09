import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:hallify/main.dart';

void main() {
  testWidgets('Hallify app loads successfully', (WidgetTester tester) async {
    // Build the app
    await tester.pumpWidget(const HallifyApp());

    // Verify that Splash screen text appears
    expect(find.text('HALLIFY'), findsOneWidget);
  });
}
