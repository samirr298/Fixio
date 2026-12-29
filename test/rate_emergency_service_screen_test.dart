import 'dart:async';

import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/view/rating/rate_emergency_service_screen.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('submits once and returns to the completed request', (
    tester,
  ) async {
    final repository = _FakeEmergencyRepository()
      ..submission = Completer<void>();
    final viewModel = EmergencyViewModel(emergencyRepository: repository);
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_app(viewModel, readOnly: false));
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();

    final lastStar = find.byIcon(Icons.star_outline_rounded).last;
    await tester.ensureVisible(lastStar);
    await tester.tap(lastStar);
    await tester.ensureVisible(find.text('Submit Emergency Review'));
    await tester.tap(find.text('Submit Emergency Review'));
    await tester.pump();

    expect(repository.submitCount, 1);
    expect(find.text('Submitting Feedback...'), findsOneWidget);

    repository.submission!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Review submitted'), findsOneWidget);
    await tester.tap(find.text('Back to completed request').last);
    await tester.pumpAndSettle();

    expect(find.text('Completed request'), findsOneWidget);
    expect(repository.submitCount, 1);
  });

  testWidgets('shows an existing review without a submit action', (
    tester,
  ) async {
    final repository = _FakeEmergencyRepository()
      ..review = {
        'stars': 5,
        'compliments': ['Professional'],
        'reviewText': 'Arrived promptly.',
        'moderationStatus': 'pending',
      };
    final viewModel = EmergencyViewModel(emergencyRepository: repository);
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_app(viewModel, readOnly: true));
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();

    expect(find.text('Your submitted review'), findsOneWidget);
    expect(find.text('5 out of 5'), findsOneWidget);
    expect(find.text('Submit Emergency Review'), findsNothing);
    expect(repository.submitCount, 0);
  });
}

Widget _app(EmergencyViewModel viewModel, {required bool readOnly}) =>
    ChangeNotifierProvider<EmergencyViewModel>.value(
      value: viewModel,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Completed request'),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => RateEmergencyServiceScreen(
                          orderId: 'request-1',
                          technicianId: 'technician-1',
                          technicianName: 'Technician',
                          serviceTitle: 'Repair',
                          readOnly: readOnly,
                        ),
                      ),
                    ),
                    child: const Text('Open review'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

class _FakeEmergencyRepository implements EmergencyRepository {
  Completer<void>? submission;
  Map<String, dynamic>? review;
  int submitCount = 0;

  @override
  Future<void> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  }) {
    submitCount++;
    return submission?.future ?? Future<void>.value();
  }

  @override
  Future<Map<String, dynamic>?> getEmergencyReview(String requestId) async =>
      review;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
