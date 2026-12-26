import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:fixio/model/additional_charge_model.dart';
import 'package:fixio/repository/additional_charge_repository.dart';
import 'package:fixio/view/booking/customer_additional_charge_card.dart';

void main() {
  testWidgets('pending additional charges stay out of the approved total', (
    tester,
  ) async {
    final charges = _ChargesRepository([
      _charge(
        id: 'approved',
        status: AdditionalChargeStatus.approved,
        totalAmount: 5,
      ),
      _charge(
        id: 'pending',
        status: AdditionalChargeStatus.pending,
        totalAmount: 10,
      ),
    ]);

    await tester.pumpWidget(
      Provider<AdditionalChargeRepository>.value(
        value: charges,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdditionalChargeRequestsPanel(
                bookingId: 'booking-1',
                baseAmountNpr: 100,
                currentUserId: 'tech-1',
                isTechnician: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NPR 105.00'), findsOneWidget);
    expect(find.textContaining('Pending proposals (excluded)'), findsOneWidget);
    expect(find.text('NPR 115.00'), findsNothing);
  });
}

AdditionalChargeModel _charge({
  required String id,
  required AdditionalChargeStatus status,
  required double totalAmount,
}) => AdditionalChargeModel(
  id: id,
  bookingId: 'booking-1',
  customerId: 'customer-1',
  technicianId: 'tech-1',
  technicianName: 'Technician',
  description: 'Additional service work',
  reason: 'The existing part is damaged.',
  labourCost: totalAmount,
  materialCost: 0,
  otherCost: 0,
  totalAmount: totalAmount,
  originalBookingAmount: 100,
  status: status,
  createdAt: DateTime.utc(2026, 12, 1),
);

class _ChargesRepository implements AdditionalChargeRepository {
  const _ChargesRepository(this.charges);

  final List<AdditionalChargeModel> charges;

  @override
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(charges);

  @override
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
    String emergencyRequestId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
