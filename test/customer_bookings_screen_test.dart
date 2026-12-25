import 'dart:async';

import 'package:fixio/model/booking_model.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/view/booking/customer_bookings_screen.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  group('active customer bookings', () {
    test('maps active lifecycle statuses and excludes completed bookings', () {
      expect(activeBookingStatusLabel('pending'), 'Pending');
      expect(activeBookingStatusLabel('rescheduled'), 'Pending');
      expect(activeBookingStatusLabel('assigned'), 'Confirmed');
      expect(activeBookingStatusLabel('confirmed'), 'Confirmed');
      expect(activeBookingStatusLabel('accepted'), 'Accepted');
      expect(activeBookingStatusLabel('in_progress'), 'In Progress');
      expect(activeBookingStatusLabel('in-progress'), 'In Progress');
      expect(activeBookingStatusLabel('completed'), isNull);
      expect(activeBookingStatusLabel('cancelled'), isNull);

      final active = filterActiveBookings([
        _booking('pending', 'pending'),
        _booking('assigned', 'assigned'),
        _booking('completed', 'completed'),
        _booking('cancelled', 'cancelled'),
      ]);

      expect(active.map((booking) => booking.id).toList(), [
        'pending',
        'assigned',
      ]);
    });

    testWidgets('shows active bookings without overflowing a narrow screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final booking = _booking(
        'active-1',
        'pending',
        serviceName: 'Electrical repair service',
        appointmentDate: DateTime(2026, 8, 19),
        appointmentTime: '11:30 AM',
      );
      final viewModel = _viewModel(Stream.value([booking]));
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();

      expect(find.text('My Bookings'), findsOneWidget);
      expect(find.text('Create Booking'), findsOneWidget);
      expect(find.text('Active Bookings'), findsOneWidget);
      expect(find.text('Electrical repair service'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('11:30 AM'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('View Details'));
      await tester.tap(find.text('View Details'));
      await tester.pumpAndSettle();

      expect(find.text('Manage Booking'), findsOneWidget);
      expect(find.text('Booking ID: active-1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Create Booking opens the existing creation flow', (
      tester,
    ) async {
      final viewModel = _viewModel(Stream.value(const []));
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Booking'));
      await tester.pumpAndSettle();

      expect(find.text('Booking Details'), findsOneWidget);
    });

    testWidgets('shows an empty state and no booking history link', (
      tester,
    ) async {
      final viewModel = _viewModel(Stream.value(const []));
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();

      expect(find.text('No active bookings yet'), findsOneWidget);
      expect(find.text('Booking History'), findsNothing);
      expect(find.text('Create Booking'), findsOneWidget);
    });

    testWidgets('shows loading and error states', (tester) async {
      final controller = StreamController<List<BookingModel>>();
      addTearDown(controller.close);
      final viewModel = _viewModel(controller.stream);
      addTearDown(viewModel.dispose);
      await tester.pumpWidget(_app(viewModel));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      controller.addError(StateError('stream unavailable'));
      await tester.pump();

      expect(find.text('Unable to load bookings'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });
}

Widget _app(BookingViewModel viewModel) {
  return ChangeNotifierProvider<BookingViewModel>.value(
    value: viewModel,
    child: const MaterialApp(
      home: CustomerBookingsScreen(customerId: 'customer-1'),
    ),
  );
}

BookingViewModel _viewModel(Stream<List<BookingModel>> customerBookings) =>
    BookingViewModel(bookingRepository: _BookingRepository(customerBookings));

BookingModel _booking(
  String id,
  String status, {
  String serviceName = 'Plumbing',
  DateTime? appointmentDate,
  String appointmentTime = '',
}) => BookingModel(
  id: id,
  customerId: 'customer-1',
  customerName: 'Customer One',
  customerPhone: '',
  serviceId: 'plumbing',
  serviceName: serviceName,
  serviceTitle: serviceName,
  category: 'Plumbing',
  description: 'Repair the leaking kitchen pipe.',
  address: 'Test address',
  appointmentDate: appointmentDate,
  appointmentTime: appointmentTime,
  status: status,
);

class _BookingRepository implements BookingRepository {
  final Stream<List<BookingModel>> customerBookings;

  _BookingRepository(this.customerBookings);

  @override
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) =>
      customerBookings;

  @override
  Future<BookingModel?> getBookingById(String bookingId) async =>
      _booking(bookingId, 'pending');

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) =>
      Stream.value(const []);

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) =>
      Stream.value(const []);

  @override
  Future<Map<String, dynamic>> dispatchBooking(String bookingId) async => {
    'status': 'offered',
  };

  @override
  Future<Map<String, dynamic>> acceptBookingOffer(String bookingId) async => {
    'status': 'accepted',
  };

  @override
  Future<bool> createBooking(BookingModel booking) =>
      Future<bool>.error(UnimplementedError());

  @override
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) => Future<bool>.error(UnimplementedError());

  @override
  Future<void> cancelBooking(String bookingId, String reason) =>
      Future<void>.error(UnimplementedError());

  @override
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data) =>
      Future<void>.error(UnimplementedError());

  @override
  Future<void> updateAssignedBookingStatus(String bookingId, String status) =>
      Future<void>.error(UnimplementedError());

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
  }) => Future<void>.error(UnimplementedError());
}
