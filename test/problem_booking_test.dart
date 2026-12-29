import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/service_problem_model.dart';
import 'package:fixio/services/service_problem_firestore_service.dart';

void main() {
  test('calculates labour range with travel included once', () {
    final estimate = LabourEstimate.calculate(
      minLabourHours: 1.5,
      maxLabourHours: 2.5,
      hourlyRatePaisa: 50000,
      travelFeePaisa: 20000,
    );

    expect(estimate.minimumPaisa, 95000);
    expect(estimate.maximumPaisa, 145000);
  });

  test('missing pricing configuration returns no estimate', () async {
    final service = ServiceProblemFirestoreService(
      firestore: FakeFirebaseFirestore(),
    );
    const problem = ServiceProblem(
      id: 'plumbing_leaking_tap',
      serviceId: 'plumbing',
      name: 'Leaking tap',
      minLabourHours: 0.5,
      maxLabourHours: 1,
    );

    expect(await service.getEstimate(problem), isNull);
  });

  test('Other bookings require inspection and preserve photos', () {
    final booking =
        const BookingDraft(
          serviceName: 'Plumbing',
          description: 'Water is leaking behind the kitchen cabinet.',
          address: '12 Example Street',
          accessNotes: '',
          latitude: 27.7,
          longitude: 85.3,
          problemId: 'plumbing_other',
          problemName: 'Other',
        ).toBooking(
          id: 'booking-1',
          customerId: 'customer-1',
          customerName: 'Customer',
          customerPhone: '9800000000',
          appointmentDate: DateTime(2026, 12, 30),
          appointmentTime: '11:30 AM',
          photoUrls: const [
            'https://res.cloudinary.com/fixio/image/upload/problem.jpg',
          ],
        );

    expect(booking.pricingStatus, 'pendingInspection');
    expect(booking.problemDescription, booking.description);
    expect(booking.photoUrls, hasLength(1));
    expect(booking.toMap()['estimatedMinPrice'], isNull);
    expect(booking.toMap().containsKey('estimatedMinPrice'), isFalse);
  });

  test('legacy booking parsing leaves new prices unknown', () {
    final booking = BookingModel.fromMap('legacy', const {
      'customerId': 'customer',
      'serviceId': 'plumbing',
      'serviceName': 'Plumbing',
      'serviceTitle': 'Plumbing',
    });

    expect(booking.problemId, isNull);
    expect(booking.photoUrls, isEmpty);
    expect(booking.estimatedMinPrice, isNull);
    expect(booking.estimatedMaxPrice, isNull);
    expect(booking.confirmedLabourPrice, isNull);
    expect(booking.pricingStatus, isNull);
  });
}
