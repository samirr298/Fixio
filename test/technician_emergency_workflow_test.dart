import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/additional_charge_model.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/emergency_technician_location.dart';
import 'package:fixio/repository/additional_charge_repository.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/view/technician/technician_dashboard_screen.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'shows actual assigned emergency jobs and updates through backend',
    (tester) async {
      final repository = _TechnicianWorkflowRepository([
        _request('emergency-real-1', 'tech-1'),
        _request('emergency-completed', 'tech-1', status: 'completed'),
        _request('emergency-other', 'tech-2'),
      ]);
      final viewModel = EmergencyViewModel(emergencyRepository: repository);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<EmergencyViewModel>.value(value: viewModel),
            ChangeNotifierProvider<BookingViewModel>(
              create: (_) => BookingViewModel(
                bookingRepository: _EmptyBookingRepository(),
              ),
            ),
            Provider<AdditionalChargeRepository>(
              create: (_) => _EmptyAdditionalChargeRepository(),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: TechnicianRequestsTab(technicianId: 'tech-1')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Emergency jobs'));
      await tester.pumpAndSettle();

      expect(find.text('Request ID: emergency-real-1'), findsOneWidget);
      expect(find.text('A real emergency description'), findsOneWidget);
      expect(find.text('Request ID: emergency-completed'), findsNothing);
      expect(find.text('Request ID: emergency-other'), findsNothing);
      expect(find.text('Slide to accept emergency'), findsOneWidget);

      await tester.tap(find.text('Accept without sliding'));
      await tester.pumpAndSettle();

      expect(repository.updatedStatuses, ['accepted']);
    },
  );
}

class _EmptyBookingRepository implements BookingRepository {
  @override
  Future<Map<String, dynamic>> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  }) async => {'availableTimes': const <String>[]};

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) =>
      const Stream.empty();

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) =>
      const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyAdditionalChargeRepository implements AdditionalChargeRepository {
  @override
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
    String emergencyRequestId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EmergencyRequestModel _request(
  String id,
  String technicianId, {
  String status = 'assigned',
}) {
  return EmergencyRequestModel(
    id: id,
    customerId: 'customer-1',
    customerName: 'Customer One',
    customerPhone: '9800000000',
    category: 'Burst Pipe / Flooding',
    description: 'A real emergency description',
    latitude: 27.7,
    longitude: 85.3,
    address: 'Customer address',
    status: status,
    assignedTechnicianId: technicianId,
    assignedAt: DateTime.utc(2026, 12, 20),
  );
}

class _TechnicianWorkflowRepository implements EmergencyRepository {
  final List<EmergencyRequestModel> requests;
  final List<String> updatedStatuses = [];

  _TechnicianWorkflowRepository(this.requests);

  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async =>
      throw UnimplementedError();

  @override
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) => const Stream.empty();

  @override
  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  ) => const Stream.empty();

  @override
  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  ) => Stream.value(requests);

  @override
  Stream<EmergencyTechnicianLocation?> watchEmergencyTechnicianLocation(
    String requestId,
  ) => const Stream.empty();

  @override
  Future<String> retryEmergencyDispatch(String requestId) async =>
      'no_eligible_technician';

  @override
  Future<void> updateEmergencyStatus(String requestId, String status) async {}

  @override
  Future<void> updateEmergencyJobStatus(String requestId, String status) async {
    updatedStatuses.add(status);
  }

  @override
  Future<void> declineEmergencyAssignment(String requestId) async {}

  @override
  Future<void> updateEmergencyTechnicianLocation(
    String requestId,
    double latitude,
    double longitude,
  ) async {}

  @override
  Future<void> stopEmergencyTechnicianLocationSharing(String requestId) async {}

  @override
  Future<void> escalateEmergencyRequest({
    required String requestId,
    required String reason,
    required String resolution,
    String? notes,
  }) async {}

  @override
  Future<void> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  }) async {}

  @override
  Future<Map<String, dynamic>?> getEmergencyReview(String requestId) async =>
      null;
}
