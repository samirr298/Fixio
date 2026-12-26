import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/additional_charge_model.dart';

void main() {
  group('US-37: AdditionalChargeModel & Validation Tests', () {
    test('1. Total calculation formula computes labour + material + other correctly', () {
      final total = AdditionalChargeModel.calculateTotal(500.0, 750.0, 250.0);
      expect(total, equals(1500.0));
    });

    test('2. Valid model passes validation check', () {
      final model = AdditionalChargeModel(
        id: 'CHG-101',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Replaced corroded junction pipe elbow.',
        category: 'Parts & Materials',
        reason: 'Corrosion discovered behind wall during pipe repair.',
        labourCost: 400.0,
        materialCost: 600.0,
        otherCost: 0.0,
        totalAmount: 1000.0,
        originalBookingAmount: 1200.0,
        createdAt: DateTime.now(),
      );

      expect(model.validate(), isNull);
    });

    test('3. Empty description or reason fails validation', () {
      final emptyDesc = AdditionalChargeModel(
        id: 'CHG-102',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: '   ',
        reason: 'Unforeseen issue',
        labourCost: 500.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 500.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(emptyDesc.validate(), contains('description is required'));

      final emptyReason = AdditionalChargeModel(
        id: 'CHG-103',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Replaced pipe',
        reason: '',
        labourCost: 500.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 500.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(emptyReason.validate(), contains('Reason for additional charges is required'));
    });

    test('4. Negative costs or zero total fails validation', () {
      final negativeCost = AdditionalChargeModel(
        id: 'CHG-104',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Pipe fix',
        reason: 'Corrosion',
        labourCost: -200.0,
        materialCost: 500.0,
        otherCost: 0.0,
        totalAmount: 300.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(negativeCost.validate(), contains('cannot be negative'));

      final zeroTotal = AdditionalChargeModel(
        id: 'CHG-105',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Pipe fix',
        reason: 'Corrosion',
        labourCost: 0.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 0.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(zeroTotal.validate(), contains('must be greater than zero'));
    });

    test('5. Amount exceeding maximum limit (Rs. 50,000) is rejected', () {
      final excessiveAmount = AdditionalChargeModel(
        id: 'CHG-106',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Major overhaul',
        reason: 'Complete replacement',
        labourCost: 30000.0,
        materialCost: 30000.0,
        otherCost: 0.0,
        totalAmount: 60000.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(excessiveAmount.validate(), contains('exceeds maximum allowed limit'));
    });

    test('6. Model requires at least one bookingId or emergencyRequestId reference', () {
      expect(
        () => AdditionalChargeModel(
          id: 'CHG-107',
          bookingId: null,
          emergencyRequestId: null,
          customerId: 'CUST-001',
          technicianId: 'TECH-001',
          technicianName: 'Navam Shrestha',
          description: 'Pipe fix',
          reason: 'Corrosion',
          labourCost: 500.0,
          materialCost: 0.0,
          otherCost: 0.0,
          totalAmount: 500.0,
          originalBookingAmount: 1000.0,
          createdAt: DateTime.now(),
        ),
        throwsArgumentError,
      );
    });

    test('7. Model serialization toMap and fromMap works correctly', () {
      final now = DateTime.now();
      final original = AdditionalChargeModel(
        id: 'CHG-108',
        emergencyRequestId: 'EMG-901',
        customerId: 'CUST-002',
        technicianId: 'TECH-002',
        technicianName: 'Ramesh Thapa',
        description: 'Emergency valve replace',
        category: 'Emergency Parts',
        reason: 'Water main seized',
        labourCost: 800.0,
        materialCost: 1200.0,
        otherCost: 200.0,
        totalAmount: 2200.0,
        originalBookingAmount: 1500.0,
        status: AdditionalChargeStatus.pending,
        createdAt: now,
      );

      final map = original.toMap();
      expect(map['id'], equals('CHG-108'));
      expect(map['emergencyRequestId'], equals('EMG-901'));
      expect(map['totalAmount'], equals(2200.0));
      expect(map['status'], equals('pending'));

      final restored = AdditionalChargeModel.fromMap('CHG-108', map);
      expect(restored.description, equals('Emergency valve replace'));
      expect(restored.totalAmount, equals(2200.0));
      expect(restored.status, equals(AdditionalChargeStatus.pending));
    });

    test('8. Approval status and payment state remain separate', () {
      final approvedRequest = AdditionalChargeModel(
        id: 'CHG-109',
        bookingId: 'BK-1002',
        customerId: 'CUST-003',
        technicianId: 'TECH-003',
        technicianName: 'Navam Shrestha',
        description: 'Geyser element replacement',
        reason: 'Burnt heating element',
        labourCost: 500.0,
        materialCost: 1500.0,
        otherCost: 0.0,
        totalAmount: 2000.0,
        originalBookingAmount: 1000.0,
        status: AdditionalChargeStatus.approved,
        createdAt: DateTime.now(),
      );

      // Verify that status is approved, but payable total is calculated separately from payment completion
      expect(approvedRequest.status, equals(AdditionalChargeStatus.approved));
      final totalPayable = approvedRequest.originalBookingAmount + approvedRequest.totalAmount;
      expect(totalPayable, equals(3000.0));
    });
  });
}
