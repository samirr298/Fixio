import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/scheduling_conflict_model.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';

void main() {
  group('BookingDraft', () {
    test('preserves entered form, profile, and selected schedule values', () {
      final draft = BookingDraft(
        serviceName: 'Plumbing',
        description: 'Kitchen sink pipe is leaking under the cabinet.',
        address: '12 Example Street, Unit 4',
        accessNotes: 'Use the side entrance.',
        latitude: 40.7128,
        longitude: -74.0060,
        preferredTechnicianId: 'technician-1',
        customerBudgetPaisa: 125000,
      );
      final appointmentDate = DateTime(2026, 8, 19);
      final booking = draft.toBooking(
        id: 'booking-id',
        customerId: 'customer-id',
        customerName: 'Customer Example',
        customerPhone: '+1 555 0100',
        appointmentDate: appointmentDate,
        appointmentTime: '11:30 AM',
      );
      final data = booking.toMap();

      expect(data['customerId'], 'customer-id');
      expect(data['customerName'], 'Customer Example');
      expect(data['customerPhone'], '+1 555 0100');
      expect(data['serviceId'], 'plumbing');
      expect(data['serviceName'], 'Plumbing');
      expect(
        data['description'],
        'Kitchen sink pipe is leaking under the cabinet.',
      );
      expect(data['address'], '12 Example Street, Unit 4');
      expect(data['accessNotes'], 'Use the side entrance.');
      expect(data['latitude'], 40.7128);
      expect(data['longitude'], -74.0060);
      expect((data['appointmentDate'] as Timestamp).toDate(), appointmentDate);
      expect(data['appointmentDateKey'], '2026-08-19');
      expect(data['appointmentTime'], '11:30 AM');
      expect(data['preferredTechnicianId'], 'technician-1');
      expect(data['customerBudgetPaisa'], 125000);
      expect(
        BookingModel.fromMap('booking-id', data).customerBudgetPaisa,
        125000,
      );
      expect(data.containsKey('estimatedTotalNpr'), isFalse);
      expect(data.containsKey('payoutRate'), isFalse);
    });

    test(
      'rejects invalid service, missing description, address, or location',
      () {
        expect(
          () => BookingDraft(
            serviceName: 'Unknown Service',
            description: 'A sufficiently long issue description.',
            address: '12 Example Street',
            accessNotes: '',
            latitude: 40,
            longitude: -74,
          ).validate(),
          throwsArgumentError,
        );
        expect(
          () => BookingDraft(
            serviceName: 'Plumbing',
            description: 'A sufficiently long issue description.',
            address: '12 Example Street',
            accessNotes: '',
            latitude: 40,
            longitude: -74,
            customerBudgetPaisa: -1,
          ).validate(),
          throwsArgumentError,
        );
        expect(
          () => BookingDraft(
            serviceName: 'Plumbing',
            description: 'short',
            address: '12 Example Street',
            accessNotes: '',
            latitude: 40,
            longitude: -74,
          ).validate(),
          throwsArgumentError,
        );
        expect(
          () => BookingDraft(
            serviceName: 'Plumbing',
            description: 'A sufficiently long issue description.',
            address: ' ',
            accessNotes: '',
            latitude: 40,
            longitude: -74,
          ).validate(),
          throwsArgumentError,
        );
        expect(
          () => BookingDraft(
            serviceName: 'Plumbing',
            description: 'A sufficiently long issue description.',
            address: '12 Example Street',
            accessNotes: '',
            latitude: double.nan,
            longitude: -74,
          ).validate(),
          throwsArgumentError,
        );
      },
    );
  });

  test(
    'legacy records keep absent values absent instead of fabricating them',
    () {
      final booking = BookingModel.fromMap('legacy-id', {
        'customerId': 'customer-id',
        'serviceId': 'plumbing',
        'serviceTitle': 'Plumbing',
      });

      expect(booking.customerName, isEmpty);
      expect(booking.customerPhone, isEmpty);
      expect(booking.serviceName, 'Plumbing');
      expect(booking.address, isEmpty);
      expect(booking.latitude, isNull);
      expect(booking.longitude, isNull);
      expect(booking.appointmentDate, isNull);
      expect(booking.appointmentTime, isEmpty);
      expect(booking.estimatedTotalNpr, isNull);
      expect(booking.payoutRate, isNull);

      final serialized = booking.toMap();
      expect(serialized.containsKey('latitude'), isFalse);
      expect(serialized.containsKey('longitude'), isFalse);
      expect(serialized.containsKey('appointmentDate'), isFalse);
      expect(serialized.containsKey('customerName'), isFalse);
      expect(serialized.containsKey('customerPhone'), isFalse);
      expect(serialized.containsKey('address'), isFalse);
      expect(serialized.containsKey('estimatedTotalNpr'), isFalse);
      expect(serialized.containsKey('payoutRate'), isFalse);
    },
  );

  test('booking creation rejects incomplete legacy payloads', () {
    final booking = BookingModel.fromMap('legacy-id', {
      'customerId': 'customer-id',
      'serviceId': 'plumbing',
      'serviceName': 'Plumbing',
    });

    expect(booking.validateForCreation, throwsArgumentError);
  });

  test('a failed repository write is reported as failure', () async {
    final viewModel = BookingViewModel(
      bookingRepository: _FailingBookingRepository(),
    );
    final booking =
        BookingDraft(
          serviceName: 'Plumbing',
          description: 'A sufficiently long issue description.',
          address: '12 Example Street',
          accessNotes: '',
          latitude: 40,
          longitude: -74,
        ).toBooking(
          id: 'booking-id',
          customerId: 'customer-id',
          customerName: 'Customer Example',
          customerPhone: '+1 555 0100',
          appointmentDate: DateTime(2026, 8, 19),
          appointmentTime: '11:30 AM',
        );

    expect(await viewModel.createBooking(booking), isFalse);
    expect(viewModel.errorMessage, contains('database unavailable'));
  });

  test(
    'booking permission errors explain that Firestore rules need updating',
    () async {
      final viewModel = BookingViewModel(
        bookingRepository: _FailingBookingRepository(
          error: FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
      );
      final booking =
          BookingDraft(
            serviceName: 'Plumbing',
            description: 'A sufficiently long issue description.',
            address: '12 Example Street',
            accessNotes: '',
            latitude: 40,
            longitude: -74,
          ).toBooking(
            id: 'booking-id',
            customerId: 'customer-id',
            customerName: 'Customer Example',
            customerPhone: '+1 555 0100',
            appointmentDate: DateTime(2026, 8, 19),
            appointmentTime: '11:30 AM',
          );

      expect(await viewModel.createBooking(booking), isFalse);
      expect(viewModel.errorMessage, contains('Firestore rules'));
      expect(viewModel.errorMessage, contains('not saved'));
    },
  );
}

class _FailingBookingRepository implements BookingRepository {
  _FailingBookingRepository({this.error});

  final Object? error;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<BookingModel?> getBookingById(String bookingId) async => null;

  @override
  Future<bool> createBooking(BookingModel booking) {
    throw error ?? StateError('database unavailable');
  }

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
  Future<void> cancelBooking(String bookingId, String reason) async {}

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
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) async => false;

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
