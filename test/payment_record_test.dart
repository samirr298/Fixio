import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/earnings_record_model.dart';

void main() {
  group('US-38: Payment & Earnings Record Status Tests', () {
    test('1. Distinguishes payment states correctly', () {
      final pendingCash = EarningsRecordModel(
        id: 'PAY-101',
        technicianId: 'TECH-9021',
        bookingId: 'BK-1001',
        serviceTitle: 'Emergency Pipe Leak Repair',
        grossAmount: 1250.0,
        platformFee: 125.0,
        netAmount: 1125.0,
        paymentStatus: 'pending',
        paymentMethod: 'Cash on Completion',
        completedAt: DateTime.now(),
      );

      expect(pendingCash.isPending, isTrue);
      expect(pendingCash.isPaid, isFalse);
      expect(pendingCash.isElectronicPayment, isFalse);
      expect(pendingCash.canConfirmCash, isTrue);

      final confirmedCash = EarningsRecordModel(
        id: 'PAY-102',
        technicianId: 'TECH-9021',
        bookingId: 'BK-1002',
        serviceTitle: 'Drain Cleaning',
        grossAmount: 850.0,
        platformFee: 85.0,
        netAmount: 765.0,
        paymentStatus: 'cash_confirmed',
        paymentMethod: 'Cash on Completion',
        completedAt: DateTime.now(),
      );

      expect(confirmedCash.isCashConfirmed, isTrue);
      expect(confirmedCash.isPaid, isTrue);
      expect(confirmedCash.canConfirmCash, isFalse);
    });

    test('2. Electronic third-party payments prevent manual cash confirmation', () {
      final esewaPayment = EarningsRecordModel(
        id: 'PAY-103',
        technicianId: 'TECH-9021',
        bookingId: 'BK-1003',
        serviceTitle: 'Water Heater Fix',
        grossAmount: 2000.0,
        platformFee: 200.0,
        netAmount: 1800.0,
        paymentStatus: 'pending',
        paymentMethod: 'eSewa Digital Wallet',
        completedAt: DateTime.now(),
      );

      expect(esewaPayment.isElectronicPayment, isTrue);
      expect(esewaPayment.canConfirmCash, isFalse);

      final cardPayment = EarningsRecordModel(
        id: 'PAY-104',
        technicianId: 'TECH-9021',
        bookingId: 'BK-1004',
        serviceTitle: 'Electrical Wiring',
        grossAmount: 1500.0,
        platformFee: 150.0,
        netAmount: 1350.0,
        paymentStatus: 'pending',
        paymentMethod: 'Credit Card Online',
        completedAt: DateTime.now(),
      );

      expect(cardPayment.isElectronicPayment, isTrue);
      expect(cardPayment.canConfirmCash, isFalse);
    });

    test('3. Model serialization toMap and fromMap supports cash_confirmed', () {
      final now = DateTime.now();
      final original = EarningsRecordModel(
        id: 'PAY-105',
        technicianId: 'TECH-9021',
        bookingId: 'BK-1005',
        serviceTitle: 'AC Repair',
        grossAmount: 3000.0,
        platformFee: 300.0,
        netAmount: 2700.0,
        paymentStatus: 'cash_confirmed',
        paymentMethod: 'Cash on Completion',
        completedAt: now,
        notes: 'Cash received upon completion',
      );

      final map = original.toMap();
      expect(map['paymentStatus'], equals('cash_confirmed'));
      expect(map['paymentMethod'], equals('Cash on Completion'));
      expect(map['notes'], equals('Cash received upon completion'));

      final restored = EarningsRecordModel.fromMap('PAY-105', map);
      expect(restored.isCashConfirmed, isTrue);
      expect(restored.isPaid, isTrue);
      expect(restored.netAmount, equals(2700.0));
    });
  });
}
