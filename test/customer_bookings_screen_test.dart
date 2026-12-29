import 'dart:async';

import 'package:fixio/model/additional_charge_model.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/scheduling_conflict_model.dart';
import 'package:fixio/repository/additional_charge_repository.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/view/booking/customer_bookings_screen.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  group('active customer bookings', () {
    test('maps active lifecycle statuses and excludes completed bookings', () {
      expect(activeBookingStatusLabel('pending'), 'Awaiting technician');
      expect(activeBookingStatusLabel('rescheduled'), 'Rescheduled');
      expect(activeBookingStatusLabel('assigned'), 'Technician assigned');
      expect(activeBookingStatusLabel('confirmed'), 'Confirmed');
      expect(activeBookingStatusLabel('accepted'), 'Confirmed');
      expect(activeBookingStatusLabel('in_progress'), 'In progress');
      expect(activeBookingStatusLabel('in-progress'), 'In progress');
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
        estimatedTotalNpr: 1500,
      );
      final viewModel = _viewModel(Stream.value([booking]));
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();

      expect(find.text('My Bookings'), findsOneWidget);
      expect(find.text('Create Booking'), findsOneWidget);
      expect(find.text('Active Bookings'), findsOneWidget);
      expect(find.text('Electrical repair service'), findsOneWidget);
      expect(find.text('Awaiting technician'), findsOneWidget);
      expect(find.text('11:30 AM'), findsOneWidget);
      expect(find.text('Trusted service estimate'), findsOneWidget);
      expect(find.text('NPR 1500'), findsOneWidget);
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

    testWidgets('opens customer response actions inside the conflict card', (
      tester,
    ) async {
      final booking = _booking(
        'conflict-1',
        'accepted',
        assignedTechnicianId: 'tech-1',
        schedulingConflictReason: 'A previous appointment is delayed.',
        schedulingConflictStatus: 'pending_customer_response',
        schedulingConflictProposedDateKey: '2026-12-30',
        schedulingConflictProposedTime: '02:30 PM',
      );
      final viewModel = _viewModel(
        Stream.value([booking]),
        bookingToReturn: booking,
      );
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();

      expect(find.textContaining('Waiting for your response'), findsOneWidget);
      expect(find.text('A previous appointment is delayed.'), findsOneWidget);
      expect(find.text('Review scheduling issue'), findsOneWidget);
      await tester.tap(find.text('Review scheduling issue'));
      await tester.pumpAndSettle();

      expect(find.text('Manage Booking'), findsOneWidget);
      expect(find.text('Accept proposed time'), findsOneWidget);
      expect(find.text('Reject proposal'), findsOneWidget);
      expect(find.text('Choose a different time'), findsOneWidget);
      expect(find.text('Cancel booking'), findsOneWidget);
      expect(find.text('Reschedule appointment'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'lets the customer offer a waiting preferred booking to others',
      (tester) async {
        final booking = _booking(
          'preferred-1',
          'pending',
          preferredTechnicianId: 'tech-1',
          preferredTechnicianStatus: 'waiting',
          dispatchStatus: 'offered',
        );
        final repository = _BookingRepository(Stream.value([booking]), booking);
        final viewModel = BookingViewModel(bookingRepository: repository);
        addTearDown(viewModel.dispose);

        await tester.pumpWidget(_app(viewModel));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Your saved technician has the first offer'),
          findsOneWidget,
        );
        await tester.tap(find.text('Offer to Other Technicians'));
        await tester.pumpAndSettle();

        expect(repository.releasePreferredFallbackRequested, isTrue);
        expect(
          find.text(
            'Your request is now available to other eligible technicians.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('does not claim fallback when no eligible technician matches', (
      tester,
    ) async {
      final booking = _booking(
        'preferred-2',
        'pending',
        preferredTechnicianId: 'tech-1',
        preferredTechnicianStatus: 'unavailable',
        dispatchStatus: 'no_eligible_technician',
      );
      final viewModel = _viewModel(
        Stream.value([booking]),
        bookingToReturn: booking,
      );
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(_app(viewModel));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('no other eligible technicians match'),
        findsOneWidget,
      );
      expect(find.text('Offer to Other Technicians'), findsNothing);
      expect(tester.takeException(), isNull);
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
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<BookingViewModel>.value(value: viewModel),
      Provider<AdditionalChargeRepository>(
        create: (_) => _EmptyAdditionalChargeRepository(),
      ),
    ],
    child: const MaterialApp(
      home: CustomerBookingsScreen(customerId: 'customer-1'),
    ),
  );
}

BookingViewModel _viewModel(
  Stream<List<BookingModel>> customerBookings, {
  BookingModel? bookingToReturn,
}) => BookingViewModel(
  bookingRepository: _BookingRepository(customerBookings, bookingToReturn),
);

BookingModel _booking(
  String id,
  String status, {
  String serviceName = 'Plumbing',
  DateTime? appointmentDate,
  String appointmentTime = '',
  String? assignedTechnicianId,
  String? preferredTechnicianId,
  String? preferredTechnicianStatus,
  String? dispatchStatus,
  String? schedulingConflictReason,
  String? schedulingConflictStatus,
  String? schedulingConflictProposedDateKey,
  String? schedulingConflictProposedTime,
  double? estimatedTotalNpr,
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
  assignedTechnicianId: assignedTechnicianId,
  preferredTechnicianId: preferredTechnicianId,
  preferredTechnicianStatus: preferredTechnicianStatus,
  dispatchStatus: dispatchStatus,
  schedulingConflictReason: schedulingConflictReason,
  schedulingConflictStatus: schedulingConflictStatus,
  schedulingConflictProposedDateKey: schedulingConflictProposedDateKey,
  schedulingConflictProposedTime: schedulingConflictProposedTime,
  estimatedTotalNpr: estimatedTotalNpr,
);

class _BookingRepository implements BookingRepository {
  final Stream<List<BookingModel>> customerBookings;
  late final Stream<List<BookingModel>> _broadcastCustomerBookings =
      customerBookings.asBroadcastStream();
  final BookingModel? bookingToReturn;
  bool releasePreferredFallbackRequested = false;

  _BookingRepository(this.customerBookings, this.bookingToReturn);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) =>
      _broadcastCustomerBookings;

  @override
  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(const []);

  @override
  Future<BookingModel?> getBookingById(String bookingId) async =>
      bookingToReturn?.id == bookingId
      ? bookingToReturn
      : _booking(bookingId, 'pending');

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) =>
      Stream.value(const []);

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) =>
      Stream.value(const []);

  @override
  Future<Map<String, dynamic>> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  }) async {
    releasePreferredFallbackRequested = releasePreferredTechnicianFallback;
    return {'status': 'offered'};
  }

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
  Future<bool> createBooking(BookingModel booking) =>
      Future<bool>.error(UnimplementedError());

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
  Future<void> confirmBookingCompletion(String bookingId) =>
      Future<void>.error(UnimplementedError());

  @override
  Future<void> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  }) => Future<void>.error(UnimplementedError());

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
    DateTime? proposedDate,
    String? proposedTime,
  }) => Future<void>.error(UnimplementedError());

  @override
  Future<void> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  }) => Future<void>.error(UnimplementedError());
}

class _EmptyAdditionalChargeRepository implements AdditionalChargeRepository {
  @override
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
