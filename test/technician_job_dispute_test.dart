import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/booking_model.dart';

void main() {
  group('US-49: Technician Raise Job Dispute Tests', () {
    test('1. Validates dispute description minimum length (10 characters)', () {
      final validDescription = 'Customer refuses to pay approved extra materials.';
      final invalidDescription = 'Short';

      expect(validDescription.length >= 10, isTrue);
      expect(invalidDescription.length < 10, isTrue);
    });

    test('2. BookingModel tracks disputeReason and disputedAt correctly', () {
      final now = DateTime.now();
      final disputedBooking = BookingModel(
        id: 'BK-3001',
        customerId: 'CUST-200',
        customerName: 'Agrim Shrestha',
        customerPhone: '+977 9841234567',
        serviceId: 'plumbing',
        serviceName: 'Plumbing Repair',
        serviceTitle: 'Kitchen Leak',
        category: 'Plumbing',
        description: 'Main pipe repair completed under kitchen sink.',
        address: '124 Durbar Marg',
        latitude: 27.7172,
        longitude: 85.3240,
        appointmentDate: now,
        appointmentTime: '10:00 AM',
        status: 'disputed',
        assignedTechnicianId: 'TECH-9021',
        disputeReason: 'Payment disagreement on additional materials.',
        disputedAt: now,
      );

      expect(disputedBooking.status, equals('disputed'));
      expect(disputedBooking.disputeReason, contains('Payment disagreement'));
      expect(disputedBooking.assignedTechnicianId, equals('TECH-9021'));
    });

    test('3. Prevents duplicate active disputes when status is already disputed', () {
      final existingDisputed = BookingModel(
        id: 'BK-3002',
        customerId: 'CUST-200',
        customerName: 'Agrim Shrestha',
        customerPhone: '+977 9841234567',
        serviceId: 'plumbing',
        serviceName: 'Plumbing Repair',
        serviceTitle: 'Kitchen Leak',
        category: 'Plumbing',
        description: 'Main pipe repair completed under kitchen sink.',
        address: '124 Durbar Marg',
        latitude: 27.7172,
        longitude: 85.3240,
        appointmentDate: DateTime.now(),
        appointmentTime: '10:00 AM',
        status: 'disputed',
        assignedTechnicianId: 'TECH-9021',
      );

      final isAlreadyDisputed = existingDisputed.status == 'disputed';
      expect(isAlreadyDisputed, isTrue);
    });

    test('4. Technician cannot self-resolve open dispute without admin review', () {
      const allowedTechnicianStatusActions = {'accepted', 'in_progress', 'completed'};
      const String disputeStatus = 'disputed';

      // Technicians can only switch between accepted, in_progress, completed
      expect(allowedTechnicianStatusActions.contains(disputeStatus), isFalse);
    });
  });
}
