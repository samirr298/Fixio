import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/services/booking_firestore_service.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:fixio/view/booking/reschedule_cancel_booking_screen.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';

void main() {
  group('BookingFirestoreService cancellation and rescheduling', () {
    test(
      'approved technician can accept then complete their assigned booking',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('technicians').doc('tech-1').set({
          'verificationStatus': 'approved',
        });
        await _seedAssignedBooking(
          firestore,
          date: _dayOffset(2),
          time: '09:00 AM',
        );
        final service = _service(firestore, userId: 'tech-1');

        await service.updateAssignedBookingStatus('booking-1', 'accepted');
        var saved = await firestore
            .collection('bookings')
            .doc('booking-1')
            .get();
        expect(saved.data()?['status'], 'accepted');
        expect(saved.data()?['updatedAt'], isA<Timestamp>());

        await service.updateAssignedBookingStatus('booking-1', 'completed');
        saved = await firestore.collection('bookings').doc('booking-1').get();
        expect(saved.data()?['status'], 'completed');
        expect(saved.data()?['updatedAt'], isA<Timestamp>());
        expect(saved.data()?['customerId'], 'customer-1');
      },
    );

    test('technician status updates reject invalid transitions', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('technicians').doc('tech-1').set({
        'verificationStatus': 'approved',
      });
      await _seedAssignedBooking(
        firestore,
        date: _dayOffset(2),
        time: '09:00 AM',
      );
      final service = _service(firestore, userId: 'tech-1');

      await expectLater(
        service.updateAssignedBookingStatus('booking-1', 'completed'),
        throwsStateError,
      );
      await firestore.collection('bookings').doc('booking-1').update({
        'status': 'accepted',
      });
      await expectLater(
        service.updateAssignedBookingStatus('booking-1', 'accepted'),
        throwsStateError,
      );
      await expectLater(
        service.updateAssignedBookingStatus('booking-1', 'cancelled'),
        throwsArgumentError,
      );

      final saved = await firestore
          .collection('bookings')
          .doc('booking-1')
          .get();
      expect(saved.data()?['status'], 'accepted');
    });

    test(
      'technician can update only an assigned booking and must be approved',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('technicians').doc('tech-1').set({
          'verificationStatus': 'approved',
        });
        await firestore.collection('technicians').doc('tech-2').set({
          'verificationStatus': 'approved',
        });
        await firestore.collection('bookings').doc('booking-1').set({
          'customerId': 'customer-1',
          'assignedTechnicianId': 'tech-2',
          'status': 'assigned',
        });
        await firestore.collection('technicians').doc('tech-pending').set({
          'verificationStatus': 'pending',
        });
        await firestore.collection('bookings').doc('booking-2').set({
          'customerId': 'customer-1',
          'assignedTechnicianId': 'tech-pending',
          'status': 'assigned',
        });

        await expectLater(
          _service(
            firestore,
            userId: 'tech-1',
          ).updateAssignedBookingStatus('booking-1', 'accepted'),
          throwsStateError,
        );
        await expectLater(
          _service(
            firestore,
            userId: 'tech-pending',
          ).updateAssignedBookingStatus('booking-2', 'accepted'),
          throwsStateError,
        );

        final foreignBooking = await firestore
            .collection('bookings')
            .doc('booking-1')
            .get();
        final pendingTechnicianBooking = await firestore
            .collection('bookings')
            .doc('booking-2')
            .get();
        expect(foreignBooking.data()?['status'], 'assigned');
        expect(pendingTechnicianBooking.data()?['status'], 'assigned');
      },
    );

    test(
      'customer booking stream rejects unauthenticated and foreign UIDs',
      () {
        final firestore = FakeFirebaseFirestore();
        final customerService = _service(firestore);
        final unauthenticatedService = BookingFirestoreService(
          firestore: firestore,
          currentUserId: () => null,
        );

        expect(
          () => customerService.watchCustomerBookings('customer-2'),
          throwsStateError,
        );
        expect(
          () => unauthenticatedService.watchCustomerBookings('customer-1'),
          throwsStateError,
        );
      },
    );

    test(
      'assigned job stream requires an approved technician and filters by UID',
      () async {
        final firestore = FakeFirebaseFirestore();
        final unauthenticatedService = BookingFirestoreService(
          firestore: firestore,
          currentUserId: () => null,
        );
        await firestore.collection('bookings').doc('assigned-booking').set({
          'customerId': 'customer-2',
          'assignedTechnicianId': 'customer-1',
          'status': 'assigned',
        });
        await firestore.collection('bookings').doc('pending-booking').set({
          'customerId': 'customer-2',
          'status': 'pending',
        });
        await firestore.collection('technicians').doc('customer-1').set({
          'verificationStatus': 'pending',
        });

        await expectLater(
          unauthenticatedService.watchAssignedBookings('customer-1'),
          emitsError(isA<StateError>()),
        );
        await expectLater(
          _service(firestore).watchAssignedBookings('customer-1'),
          emitsError(isA<StateError>()),
        );

        await firestore.collection('technicians').doc('customer-1').set({
          'verificationStatus': 'approved',
          'isAvailable': false,
        });
        final visibleBookings = await _service(firestore)
            .watchAssignedBookings('customer-1')
            .first;
        expect(visibleBookings.map((booking) => booking.id), [
          'assigned-booking',
        ]);
        await expectLater(
          _service(firestore).watchAssignedBookings('another-technician'),
          emitsError(isA<StateError>()),
        );
      },
    );

    test('booking creation rejects a booking owned by another user', () async {
      final firestore = FakeFirebaseFirestore();
      final booking = BookingModel(
        id: 'booking-2',
        customerId: 'customer-2',
        customerName: 'Customer Two',
        customerPhone: '5550100',
        serviceId: 'plumbing',
        serviceName: 'Plumbing',
        serviceTitle: 'Plumbing',
        category: 'Plumbing',
        description: 'Repair the leaking kitchen pipe.',
        address: '12 Sample Street',
        latitude: 40,
        longitude: -74,
        appointmentDate: _dayOffset(2),
        appointmentTime: '10:00 AM',
      );

      await expectLater(
        _service(firestore).createBooking(booking),
        throwsStateError,
      );
      expect(
        (await firestore.collection('bookings').doc('booking-2').get()).exists,
        isFalse,
      );
    });

    test(
      'booking creation writes a valid unassigned booking directly',
      () async {
        final firestore = FakeFirebaseFirestore();
        final booking = BookingModel(
          id: 'booking-3',
          customerId: 'customer-1',
          customerName: 'Customer One',
          customerPhone: '5550100',
          serviceId: 'plumbing',
          serviceName: 'Plumbing',
          serviceTitle: 'Plumbing repair',
          category: 'Plumbing',
          description: 'Repair the leaking kitchen pipe.',
          address: '12 Sample Street',
          latitude: 40,
          longitude: -74,
          appointmentDate: _dayOffset(2),
          appointmentTime: '10:00 AM',
        );

        expect(await _service(firestore).createBooking(booking), isTrue);
        final saved = await firestore
            .collection('bookings')
            .doc('booking-3')
            .get();
        expect(saved.data()?['customerId'], 'customer-1');
        expect(saved.data()?['serviceId'], 'plumbing');
        expect(saved.data()?['assignedTechnicianId'], isNull);
      },
    );

    test(
      'customer booking creation rejects client-side technician assignment',
      () async {
        final firestore = FakeFirebaseFirestore();
        final booking = BookingModel(
          id: 'booking-assigned',
          customerId: 'customer-1',
          customerName: 'Customer One',
          customerPhone: '5550100',
          serviceId: 'plumbing',
          serviceName: 'Plumbing',
          serviceTitle: 'Plumbing repair',
          category: 'Plumbing',
          description: 'Repair the leaking kitchen pipe.',
          address: '12 Sample Street',
          latitude: 40,
          longitude: -74,
          appointmentDate: _dayOffset(2),
          appointmentTime: '10:00 AM',
          assignedTechnicianId: 'technician-1',
        );

        await expectLater(
          _service(firestore).createBooking(booking),
          throwsStateError,
        );
        expect(
          (await firestore.collection('bookings').doc('booking-assigned').get())
              .exists,
          isFalse,
        );
      },
    );

    test(
      'generic booking updates enforce ownership and cannot transfer it',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('bookings').doc('booking-1').set({
          'customerId': 'customer-2',
          'status': 'pending',
        });
        final service = _service(firestore);

        await expectLater(
          service.updateBooking('booking-1', {'status': 'completed'}),
          throwsStateError,
        );
        await expectLater(
          service.updateBooking('booking-1', {'customerId': 'customer-1'}),
          throwsArgumentError,
        );
        await expectLater(
          service.cancelBooking('booking-1', 'No longer needed'),
          throwsStateError,
        );
        await expectLater(
          service.rescheduleBooking('booking-1', _dayOffset(2), '11:30 AM'),
          throwsStateError,
        );
        expect(
          (await firestore.collection('bookings').doc('booking-1').get())
              .data()?['customerId'],
          'customer-2',
        );
      },
    );

    test('booking lookup returns the authenticated customer booking', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore);
      await firestore.collection('bookings').doc('booking-1').set({
        'customerId': 'customer-1',
        'status': 'pending',
        'serviceName': 'Plumbing',
      });

      final booking = await service.getBookingById('booking-1');

      expect(booking?.id, 'booking-1');
      expect(booking?.serviceName, 'Plumbing');
    });

    test(
      'booking lookup returns null when the document does not exist',
      () async {
        final booking = await _service(FakeFirebaseFirestore())
            .getBookingById('missing-booking');

        expect(booking, isNull);
      },
    );

    test(
      'booking lookup rejects a document owned by another customer',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('bookings').doc('booking-1').set({
          'customerId': 'another-customer',
          'status': 'pending',
        });

        await expectLater(
          _service(firestore).getBookingById('booking-1'),
          throwsStateError,
        );
      },
    );

    test(
      'cancellation persists status and releases the reserved slot',
      () async {
        final firestore = FakeFirebaseFirestore();
        final service = _service(firestore);
        final date = _dayOffset(2);
        await _seedAssignedBooking(firestore, date: date, time: '09:00 AM');
        await firestore
            .collection('slot_reservations')
            .doc(_slotId(date, '09:00 AM'))
            .set({'bookingId': 'booking-1', 'technicianId': 'tech-1'});

        await service.cancelBooking('booking-1', 'Schedule conflict');

        final booking = await firestore
            .collection('bookings')
            .doc('booking-1')
            .get();
        final slot = await firestore
            .collection('slot_reservations')
            .doc(_slotId(date, '09:00 AM'))
            .get();
        expect(booking.data()?['status'], 'cancelled');
        expect(booking.data()?['cancellationReason'], 'Schedule conflict');
        expect(slot.exists, isFalse);
      },
    );

    test(
      'unassigned rescheduling persists the selected date and exact time',
      () async {
        final firestore = FakeFirebaseFirestore();
        final service = _service(firestore);
        final selectedDate = _dayOffset(5);
        await firestore.collection('bookings').doc('booking-1').set({
          'customerId': 'customer-1',
          'status': 'pending',
        });

        final result = await service.rescheduleBooking(
          'booking-1',
          selectedDate,
          '11:30 AM',
          'Schedule conflict',
        );

        final booking = await firestore
            .collection('bookings')
            .doc('booking-1')
            .get();
        expect(result, isTrue);
        expect(
          (booking.data()?['appointmentDate'] as Timestamp).toDate(),
          selectedDate,
        );
        expect(booking.data()?['appointmentTime'], '11:30 AM');
        expect(booking.data()?['status'], 'rescheduled');
        expect(booking.data()?['rescheduleReason'], 'Schedule conflict');
        expect(
          (await firestore.collection('slot_reservations').get()).docs,
          isEmpty,
        );
      },
    );

    test('past dates are rejected without changing the booking', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore);
      final oldDate = _dayOffset(2);
      await firestore.collection('bookings').doc('booking-1').set({
        'customerId': 'customer-1',
        'status': 'pending',
        'appointmentDate': Timestamp.fromDate(oldDate),
        'appointmentTime': '09:00 AM',
      });

      await expectLater(
        service.rescheduleBooking('booking-1', _dayOffset(-1), '11:30 AM'),
        throwsArgumentError,
      );
      final booking = await firestore
          .collection('bookings')
          .doc('booking-1')
          .get();
      expect(
        (booking.data()?['appointmentDate'] as Timestamp).toDate(),
        oldDate,
      );
      expect(booking.data()?['appointmentTime'], '09:00 AM');
    });

    test('completed bookings cannot be cancelled or rescheduled', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore);
      final date = _dayOffset(2);
      await firestore.collection('bookings').doc('booking-1').set({
        'customerId': 'customer-1',
        'status': 'completed',
        'appointmentDate': Timestamp.fromDate(date),
        'appointmentTime': '09:00 AM',
      });

      await expectLater(
        service.cancelBooking('booking-1', 'No longer needed'),
        throwsStateError,
      );
      await expectLater(
        service.rescheduleBooking('booking-1', _dayOffset(4), '11:30 AM'),
        throwsStateError,
      );
      final booking = await firestore
          .collection('bookings')
          .doc('booking-1')
          .get();
      expect(booking.data()?['status'], 'completed');
    });

    test(
      'assigned rescheduling is rejected before slot reads or writes',
      () async {
        final firestore = FakeFirebaseFirestore();
        final service = _service(firestore);
        final oldDate = _dayOffset(2);
        final occupiedDate = _dayOffset(5);
        await _seedAssignedBooking(firestore, date: oldDate, time: '09:00 AM');
        await firestore
            .collection('slot_reservations')
            .doc(_slotId(oldDate, '09:00 AM'))
            .set({'bookingId': 'booking-1', 'technicianId': 'tech-1'});
        await firestore
            .collection('slot_reservations')
            .doc(_slotId(occupiedDate, '11:30 AM'))
            .set({'bookingId': 'another-booking', 'technicianId': 'tech-1'});

        await expectLater(
          service.rescheduleBooking('booking-1', occupiedDate, '11:30 AM'),
          throwsStateError,
        );

        final booking = await firestore
            .collection('bookings')
            .doc('booking-1')
            .get();
        final oldSlot = await firestore
            .collection('slot_reservations')
            .doc(_slotId(oldDate, '09:00 AM'))
            .get();
        expect(
          (booking.data()?['appointmentDate'] as Timestamp).toDate(),
          oldDate,
        );
        expect(booking.data()?['appointmentTime'], '09:00 AM');
        expect(oldSlot.data()?['bookingId'], 'booking-1');
        final occupiedSlot = await firestore
            .collection('slot_reservations')
            .doc(_slotId(occupiedDate, '11:30 AM'))
            .get();
        expect(occupiedSlot.data()?['bookingId'], 'another-booking');
      },
    );
  });

  test('failed cancellation is returned as a viewmodel error', () async {
    final viewModel = BookingViewModel(
      bookingRepository: _FailingCancellationRepository(),
    );

    expect(
      await viewModel.cancelBooking('booking-1', 'No longer needed'),
      isFalse,
    );
    expect(viewModel.errorMessage, contains('write failed'));
  });

  testWidgets('management screen shows an empty state for a missing booking', (
    tester,
  ) async {
    final viewModel = BookingViewModel(
      bookingRepository: _FailingCancellationRepository(),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<BookingViewModel>.value(
        value: viewModel,
        child: const MaterialApp(
          home: RescheduleCancelBookingScreen(bookingId: 'missing-booking'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('This booking could not be found.'), findsOneWidget);
  });

  testWidgets('management screen rejects a missing booking ID', (tester) async {
    final viewModel = BookingViewModel(
      bookingRepository: _FailingCancellationRepository(),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<BookingViewModel>.value(
        value: viewModel,
        child: const MaterialApp(
          home: RescheduleCancelBookingScreen(bookingId: ''),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A valid booking ID is required.'), findsOneWidget);
  });
}

BookingFirestoreService _service(
  FakeFirebaseFirestore firestore, {
  String? userId = 'customer-1',
}) {
  return BookingFirestoreService(
    firestore: firestore,
    apiClient: FixioApiClient(
      idTokenProvider: () async => 'test-token',
      baseUri: Uri.parse('https://api.test/'),
      httpClient: MockClient((request) async {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path == '/api/bookings/complete') {
          await firestore
              .collection('bookings')
              .doc(payload['bookingId'] as String)
              .update({'status': 'completed', 'updatedAt': Timestamp.now()});
          return http.Response(
            jsonEncode({'status': 'completed'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path == '/api/bookings/dispatch') {
          return http.Response(
            jsonEncode({'status': 'offered'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'error': {'code': 'not-found', 'message': 'Not found.'},
          }),
          404,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
    currentUserId: () => userId,
  );
}

DateTime _dayOffset(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days);
}

String _slotId(DateTime date, String time) {
  final datePart =
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  final timePart = time.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_').toLowerCase();
  return 'tech-1_${datePart}_$timePart';
}

Future<void> _seedAssignedBooking(
  FakeFirebaseFirestore firestore, {
  required DateTime date,
  required String time,
}) {
  return firestore.collection('bookings').doc('booking-1').set({
    'customerId': 'customer-1',
    'status': 'assigned',
    'assignedTechnicianId': 'tech-1',
    'appointmentDate': Timestamp.fromDate(date),
    'appointmentTime': time,
  });
}

class _FailingCancellationRepository implements BookingRepository {
  @override
  Future<BookingModel?> getBookingById(String bookingId) async => null;

  @override
  Future<void> cancelBooking(String bookingId, String reason) {
    throw StateError('write failed');
  }

  @override
  Future<bool> createBooking(BookingModel booking) async => true;

  @override
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) =>
      const Stream.empty();

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) =>
      const Stream.empty();

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) =>
      const Stream.empty();

  @override
  Future<Map<String, dynamic>> dispatchBooking(String bookingId) async => {
    'status': 'offered',
  };

  @override
  Future<Map<String, dynamic>> acceptBookingOffer(String bookingId) async => {
    'status': 'accepted',
  };

  @override
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) async => false;

  @override
  Future<void> updateBooking(
    String bookingId,
    Map<String, dynamic> data,
  ) async {}

  @override
  Future<void> updateAssignedBookingStatus(
    String bookingId,
    String status,
  ) async {}

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
  }) async {}
}
