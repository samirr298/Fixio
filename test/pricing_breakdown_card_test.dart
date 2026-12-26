import 'package:fixio/widgets/common/pricing_breakdown_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the saved breakdown and marks approximate travel', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PricingBreakdownCard(
            snapshot: {
              'totalPaisa': 125050,
              'components': [
                {
                  'key': 'base_service',
                  'label': 'Base service',
                  'amountPaisa': 100000,
                },
                {
                  'key': 'travel_fee',
                  'label': 'Travel fee',
                  'amountPaisa': 25050,
                },
              ],
              'distance': {'method': 'straight_line_approximation'},
            },
          ),
        ),
      ),
    );

    expect(find.text('Base service'), findsOneWidget);
    expect(find.text('NPR 1000'), findsOneWidget);
    expect(find.text('NPR 250.50'), findsOneWidget);
    expect(find.text('NPR 1250.50'), findsOneWidget);
    expect(
      find.text('Travel distance is an approximate straight-line estimate.'),
      findsOneWidget,
    );
  });
}
