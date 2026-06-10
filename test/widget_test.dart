import 'package:campus_mart/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame using our new class name.
    await tester.pumpWidget(const CampusMartApp());

    // Verify that our welcome text is on the screen.
    expect(find.text('Welcome to CampusMart'), findsOneWidget);
  });
}