import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fixio/widgets/common/custom_primary_button.dart';

void main() {
  testWidgets('CustomPrimaryButton shows loading state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomPrimaryButton(
            text: 'Submit',
            onPressed: null,
            isLoading: true,
          ),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Submit'), findsNothing);
  });
}
