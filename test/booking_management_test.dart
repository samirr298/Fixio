import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/scheduling_conflict_model.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/services/booking_firestore_service.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:fixio/view/booking/reschedule_cancel_booking_screen.dart';
import 'package:fixio/view/booking/reschedule_appointment_screen.dart';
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

        await service.updateAssignedBookingStatus('booking-1', 'in_progress');
        saved = await firestore.collection('bookings').doc('booking-1').get();
        expect(saved.data()?['status'], 'in_progress');

        await service.updateAssignedBookingStatus('booking-1', 'completed');
        saved = await firestore.collection('bookings').doc('booking-1').get();
        expect(saved.data()?['status'], 'completion_pending_customer');
        expect(saved.data()?['technicianCompleted'], true);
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
        throwsA(
          isA<FixioApiException>().having(
            (error) => error.code,
            'code',
            'failed-precondition',
          ),
        ),
      );
      await firestore.collection('bookings').doc('booking-1').update({
        'status': 'accepted',
      });
      await expectLater(
        service.updateAssignedBookingStatus('booking-1', 'accepted'),
        throwsA(
          isA<FixioApiException>().having(
            (error) => error.code,
            'code',
            'failed-precondition',
          ),
        ),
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
          throwsA(
            isA<FixioApiException>().having(
              (error) => error.code,
              'code',
              'permission-denied',
            ),
          ),
        );
        await expectLater(
          _service(
            firestore,
            userId: 'tech-pending',
          ).updateAssignedBookingStatus('booking-2', 'accepted'),
          throwsA(
            isA<FixioApiException>().having(
              (error) => error.code,
              'code',
              'permission-denied',
            ),
          ),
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
      'scheduling history is scoped to the authenticated participant',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('scheduling_conflicts').doc('history-1').set(
          {
            'bookingId': 'booking-1',
            'customerId': 'customer-1',
            'technicianId': 'tech-1',
            'status': 'rejected',
            'reason': 'The proposed time does not work.',
          },
        );
        await firestore.collection('scheduling_conflicts').doc('history-2').set(
          {
            'bookingId': 'booking-2',
            'customerId': 'customer-1',
            'technicianId': 'tech-1',
            'status': 'accepted',
            'reason': 'A different booking conflict.',
          },
        );
        await firestore.collection('scheduling_conflicts').doc('history-3').set(
          {
            'bookingId': 'booking-1',
            'customerId': 'customer-2',
            'technicianId': 'tech-2',
            'status': 'accepted',
            'reason': 'A private conflict.',
          },
        );

        final conflicts = await _service(firestore, userId: 'customer-1')
            .watchSchedulingConflicts(
              'booking-1',
              participantId: 'customer-1',
              isTechnician: false,
            )
            .first;
        expect(conflicts.map((conflict) => conflict.id), ['history-1']);

        await expectLater(
          _service(firestore, userId: 'customer-2').watchSchedulingConflicts(
            'booking-1',
            participantId: 'customer-1',
            isTechnician: false,
          ),
          emitsError(isA<StateError>()),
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

    test('generic updates check ownership while trusted actions reject foreign access', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('bookings').doc('booking-1').set({
        'customerId': 'customer-2',
        'status': 'pending',
      });
      final service = _service(
        firestore,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'permission-denied',
                'message': 'You are not authorized to manage this booking.',
              },
            }),
            403,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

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
        throwsA(isA<FixioApiException>()),
      );
      await expectLater(
        service.rescheduleBooking('booking-1', _dayOffset(2), '11:30 AM'),
        throwsA(isA<FixioApiException>()),
      );
      expect(
        (await firestore.collection('bookings').doc('booking-1').get())
            .data()?['customerId'],
        'customer-2',
      );
    });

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
      'cancellation is sent to the trusted API without client-side writes',
      () async {
        final firestore = FakeFirebaseFirestore();
        final requests = <http.Request>[];
        final service = _service(
          firestore,
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({'status': 'cancelled'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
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
        expect(requests, hasLength(1));
        expect(requests.single.url.path, '/api/bookings/cancel');
        expect(jsonDecode(requests.single.body), {
          'bookingId': 'booking-1',
          'reason': 'Schedule conflict',
        });
        expect(booking.data()?['status'], 'assigned');
        expect(slot.exists, isTrue);
      },
    );

    test('unassigned rescheduling is sent to the trusted API', () async {
      final firestore = FakeFirebaseFirestore();
      final requests = <http.Request>[];
      final service = _service(
        firestore,
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'status': 'rescheduled'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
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
      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/bookings/reschedule');
      expect(jsonDecode(requests.single.body), {
        'bookingId': 'booking-1',
        'appointmentDateKey':
            '${selectedDate.year.toString().padLeft(4, '0')}-'
            '${selectedDate.month.toString().padLeft(2, '0')}-'
            '${selectedDate.day.toString().padLeft(2, '0')}',
        'appointmentTime': '11:30 AM',
        'reason': 'Schedule conflict',
      });
      expect(booking.data()?['status'], 'pending');
      expect(booking.data()?['appointmentTime'], isNull);
      expect(
        (await firestore.collection('slot_reservations').get()).docs,
        isEmpty,
      );
    });

    test(
      'customer can release a saved-technician offer to other technicians',
      () async {
        final requests = <http.Request>[];
        final service = _service(
          FakeFirebaseFirestore(),
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({'status': 'offered'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await service.dispatchBooking(
          'booking-1',
          releasePreferredTechnicianFallback: true,
        );

        expect(requests, hasLength(1));
        expect(requests.single.url.path, '/api/bookings/dispatch');
        expect(jsonDecode(requests.single.body), {
          'bookingId': 'booking-1',
          'releasePreferredTechnicianFallback': true,
        });
      },
    );

    test(
      'technician acceptance sends the reviewed estimate to the API',
      () async {
        final requests = <http.Request>[];
        final service = _service(
          FakeFirebaseFirestore(),
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({'status': 'accepted'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );

        await service.acceptBookingOffer(
          'booking-1',
          expectedEstimateNpr: 1450,
        );

        expect(requests, hasLength(1));
        expect(requests.single.url.path, '/api/bookings/accept');
        expect(jsonDecode(requests.single.body), {
          'bookingId': 'booking-1',
          'expectedEstimateNpr': 1450,
        });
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
      final service = _service(
        firestore,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'failed-precondition',
                'message': 'This booking can no longer be changed.',
              },
            }),
            409,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final date = _dayOffset(2);
      await firestore.collection('bookings').doc('booking-1').set({
        'customerId': 'customer-1',
        'status': 'completed',
        'appointmentDate': Timestamp.fromDate(date),
        'appointmentTime': '09:00 AM',
      });

      await expectLater(
        service.cancelBooking('booking-1', 'No longer needed'),
        throwsA(isA<FixioApiException>()),
      );
      await expectLater(
        service.rescheduleBooking('booking-1', _dayOffset(4), '11:30 AM'),
        throwsA(isA<FixioApiException>()),
      );
      final booking = await firestore
          .collection('bookings')
          .doc('booking-1')
          .get();
      expect(booking.data()?['status'], 'completed');
    });

    test(
      'assigned rescheduling uses the trusted API without client-side writes',
      () async {
        final firestore = FakeFirebaseFirestore();
        final requests = <http.Request>[];
        final service = _service(
          firestore,
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({'status': 'rescheduled'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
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

        expect(
          await service.rescheduleBooking(
            'booking-1',
            occupiedDate,
            '11:30 AM',
          ),
          isTrue,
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
        expect(requests.single.url.path, '/api/bookings/reschedule');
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

  testWidgets('reschedule confirmation fits a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final viewModel = BookingViewModel(
      bookingRepository: _FailingCancellationRepository(),
    );
    addTearDown(viewModel.dispose);
    final booking = BookingModel(
      id: 'booking-1',
      customerId: 'customer-1',
      customerName: 'Customer One',
      customerPhone: '',
      serviceId: 'plumbing',
      serviceName: 'Plumbing',
      serviceTitle: 'Plumbing',
      category: 'Plumbing',
      description: 'Repair the leaking kitchen pipe.',
      address: 'Test address',
      appointmentDate: _dayOffset(2),
      appointmentTime: '09:00 AM',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<BookingViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: RescheduleAppointmentScreen(
            booking: booking,
            onBookingUpdated: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Confirm New Schedule'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'conflict reports send the optional proposal to the trusted API',
    () async {
      final requests = <http.Request>[];
      final service = _service(
        FakeFirebaseFirestore(),
        userId: 'tech-1',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'status': 'pending_customer_response'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final proposedDate = _dayOffset(7);

      await service.reportSchedulingConflict(
        bookingId: 'booking-1',
        technicianId: 'tech-1',
        reason: 'A previous appointment is delayed.',
        proposedDate: proposedDate,
        proposedTime: '02:30 PM',
      );

      expect(requests, hasLength(1));
      expect(requests.single.url.path, '/api/bookings/conflict');
      final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(body['bookingId'], 'booking-1');
      expect(body['reason'], 'A previous appointment is delayed.');
      expect(body['proposedTime'], '02:30 PM');
      expect(body['proposedDateKey'], _dateKey(proposedDate));
    },
  );
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

BookingFirestoreService _service(
  FakeFirebaseFirestore firestore, {
  String? userId = 'customer-1',
  http.Client? httpClient,
}) {
  return BookingFirestoreService(
    firestore: firestore,
    apiClient: FixioApiClient(
      idTokenProvider: () async => 'test-token',
      baseUri: Uri.parse('https://api.test/'),
      httpClient:
          httpClient ??
          MockClient((request) async {
            final payload = jsonDecode(request.body) as Map<String, dynamic>;
            if (request.url.path == '/api/bookings/accept' ||
                request.url.path == '/api/bookings/start' ||
                request.url.path == '/api/bookings/complete') {
              final bookingRef = firestore
                  .collection('bookings')
                  .doc(payload['bookingId'] as String);
              final bookingSnapshot = await bookingRef.get();
              final booking = bookingSnapshot.data();
              final technicianSnapshot = await firestore
                  .collection('technicians')
                  .doc(userId)
                  .get();
              final technician = technicianSnapshot.data();
              if (booking == null ||
                  booking['assignedTechnicianId'] != userId ||
                  (technician?['verificationStatus'] != 'approved' &&
                      technician?['isVerified'] != true)) {
                return http.Response(
                  jsonEncode({
                    'error': {
                      'code': 'permission-denied',
                      'message': 'Assigned approved technician required.',
                    },
                  }),
                  403,
                  headers: {'content-type': 'application/json'},
                );
              }
              final expectedStatus = switch (request.url.path) {
                '/api/bookings/accept' => 'assigned',
                '/api/bookings/start' => 'accepted',
                _ => 'in_progress',
              };
              if (booking['status'] != expectedStatus) {
                return http.Response(
                  jsonEncode({
                    'error': {
                      'code': 'failed-precondition',
                      'message': 'Invalid booking status transition.',
                    },
                  }),
                  409,
                  headers: {'content-type': 'application/json'},
                );
              }
              final updatedStatus = switch (request.url.path) {
                '/api/bookings/accept' => 'accepted',
                '/api/bookings/start' => 'in_progress',
                _ => 'completion_pending_customer',
              };
              final update = <String, dynamic>{
                'status': updatedStatus,
                'updatedAt': Timestamp.now(),
              };
              if (request.url.path == '/api/bookings/complete') {
                update['technicianCompleted'] = true;
                update['technicianCompletedAt'] = Timestamp.now();
              }
              await bookingRef.update({...update});
              return http.Response(
                jsonEncode({'status': updatedStatus}),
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
            if (request.url.path == '/api/bookings/reschedule') {
              return http.Response(
                jsonEncode({'status': 'rescheduled'}),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/bookings/cancel') {
              return http.Response(
                jsonEncode({'status': 'cancelled'}),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/api/bookings/conflict') {
              return http.Response(
                jsonEncode({'status': 'pending_customer_response'}),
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<BookingModel?> getBookingById(String bookingId) async => null;

  @override
  Future<void> cancelBooking(String bookingId, String reason) {
    throw StateError('write failed');
  }

  @override
  Future<bool> createBooking(BookingModel booking) async => true;

  @override
  Future<Map<String, dynamic>> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  }) async => {'availableTimes': appointmentTimes};

  @override
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) =>
      const Stream.empty();

  @override
  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) => const Stream.empty();

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) =>
      const Stream.empty();

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) =>
      const Stream.empty();

  @override
  Future<Map<String, dynamic>> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  }) async => {'status': 'offered'};

  @override
  Future<Map<String, dynamic>> acceptBookingOffer(
    String bookingId, {
    double? expectedEstimateNpr,
  }) async => {'status': 'accepted'};

  @override
  Future<Map<String, dynamic>> declineBookingOffer(String bookingId) async => {
    'status': 'declined',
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
  Future<void> confirmBookingCompletion(String bookingId) async {}

  @override
  Future<void> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  }) async {}

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
    DateTime? proposedDate,
    String? proposedTime,
  }) async {}

  @override
  Future<void> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  }) async {}
}
