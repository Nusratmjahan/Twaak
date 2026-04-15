import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myskinapp/features/home/home_screen.dart';
import 'package:myskinapp/core/feature_card.dart';

void main() {
  testWidgets('Home screen shows feature entries', (WidgetTester tester) async {
    // Pump HomeScreen directly to avoid router/Firebase complexity.
    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );

    // Allow first frame.
    await tester.pump();

    // Check that the HomeScreen title appears
    expect(find.text('MySkinApp'), findsOneWidget);

    // Check that the feature grid has 4 cards and their labels are present within cards
    final cards = find.byType(FeatureCard);
    expect(cards, findsNWidgets(4));
    expect(find.descendant(of: cards, matching: find.text('SKin AI')),
        findsOneWidget);
    expect(find.descendant(of: cards, matching: find.text('Products')),
        findsOneWidget);
    expect(find.descendant(of: cards, matching: find.text('Journal')),
        findsOneWidget);
    expect(find.descendant(of: cards, matching: find.text('Consultation')),
        findsOneWidget);
  });
}
