import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/emergency_technician_location.dart';
import 'package:fixio/model/technician_directory_profile.dart';
import 'package:fixio/model/additional_charge_model.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/repository/additional_charge_repository.dart';
import 'package:fixio/repository/booking_repository.dart';
import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/repository/emergency_repository_impl.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/services/emergency_firestore_service.dart';
import 'package:fixio/viewmodel/booking_viewmodel.dart';
import 'package:fixio/view/emergency/contact_emergency_technician_screen.dart';
import 'package:fixio/view/emergency/emergency_eta_estimate.dart';
import 'package:fixio/view/emergency/receive_emergency_updates_screen.dart';
import 'package:fixio/view/emergency/track_technician_arrival.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';
import 'package:provider/provider.dart';

void main() {
  test(
    'retry dispatch reports no eligible technician as unsuccessful',
    () async {
      final viewModel = EmergencyViewModel(
        emergencyRepository: _DispatchResponseEmergencyRepository(
          'no_eligible_technician',
        ),
      );

      expect(await viewModel.retryEmergencyDispatch('request-1'), isFalse);
      expect(
        viewModel.errorMessage,
        contains('approval, availability, service, and coverage requirements'),
      );
    },
  );

  test(
    'retry dispatch succeeds only after an assignment is confirmed',
    () async {
      final viewModel = EmergencyViewModel(
        emergencyRepository: _DispatchResponseEmergencyRepository('assigned'),
      );

      expect(await viewModel.retryEmergencyDispatch('request-1'), isTrue);
      expect(viewModel.errorMessage, isNull);
    },
  );

  group('EmergencyRequestModel trusted estimates', () {
    test(
      'reads stored values and leaves absent or invalid values unavailable',
      () {
        final available = EmergencyRequestModel.fromMap('request-1', {
          ..._requestData(),
          'estimatedEtaMinutes': 23,
          'estimatedCostNpr': 1500,
          'pendingPriceTechnicianId': 'technician-1',
          'pendingPricingSnapshot': {'totalPaisa': 150000},
          'pendingPricingQuoteRangePaisa': {
            'minimumPaisa': 100000,
            'maximumPaisa': 120000,
          },
          'dispatchStatus': 'assigned',
          'assignedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20, 10)),
          'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20, 10)),
        });
        final unavailable = EmergencyRequestModel.fromMap('request-2', {
          ..._requestData(),
          'estimatedEtaMinutes': double.nan,
          'estimatedCostNpr': -20,
          'createdAt': null,
        });

        expect(available.estimatedEtaMinutes, 23);
        expect(available.estimatedCostNpr, 1500);
        expect(available.pendingPriceTechnicianId, 'technician-1');
        expect(available.pendingPricingSnapshot?['totalPaisa'], 150000);
        expect(
          available.pendingPricingQuoteRangePaisa?['maximumPaisa'],
          120000,
        );
        expect(available.dispatchStatus, 'assigned');
        expect(available.assignedAt?.toUtc(), DateTime.utc(2026, 12, 20, 10));
        expect(available.createdAt?.toUtc(), DateTime.utc(2026, 12, 20, 10));
        expect(unavailable.estimatedEtaMinutes, isNull);
        expect(unavailable.estimatedCostNpr, isNull);
        expect(unavailable.createdAt, isNull);
      },
    );

    test('client serialization never writes trusted estimate fields', () {
      final request = EmergencyRequestModel(
        id: 'request-1',
        customerId: 'customer-1',
        customerName: 'Customer',
        customerPhone: '9800000000',
        category: 'Electrical Spark / Blackout',
        description: 'Power is out.',
        latitude: 27.7,
        longitude: 85.3,
        address: 'Example address',
        dispatchStatus: 'assigned',
        estimatedEtaMinutes: 20,
        estimatedCostNpr: 1200,
        assignedAt: DateTime.utc(2026, 12, 20, 10),
      );

      expect(request.toMap().containsKey('estimatedEtaMinutes'), isFalse);
      expect(request.toMap().containsKey('estimatedCostNpr'), isFalse);
      expect(request.toMap().containsKey('assignedTechnicianId'), isFalse);
      expect(request.toMap().containsKey('dispatchStatus'), isFalse);
      expect(request.toMap().containsKey('assignedAt'), isFalse);
    });
  });

  testWidgets('US-18 shows only backend-provided estimate values', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'estimatedEtaMinutes': 20,
      'estimatedCostNpr': 1500,
    });
    final vm = _viewModel(firestore);

    await tester.pumpWidget(
      _app(vm, EmergencyEtaEstimateScreen(requestId: 'request-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('~20 minutes'), findsOneWidget);
    expect(find.textContaining('NPR 1500'), findsOneWidget);
    expect(find.text('Approximate service estimate'), findsOneWidget);
    expect(
      find.textContaining('additional work requires your approval'),
      findsOneWidget,
    );
  });

  testWidgets('US-18 shows unavailable estimates instead of defaults', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore
        .collection('emergency_requests')
        .doc('request-1')
        .set(_requestData());

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        EmergencyEtaEstimateScreen(requestId: 'request-1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not provided'), findsNWidgets(2));
    expect(find.textContaining('25 - 35 mins'), findsNothing);
    expect(find.textContaining('125.00'), findsNothing);
  });

  testWidgets('US-18 displays Firestore stream errors', (tester) async {
    await tester.pumpWidget(
      _app(
        EmergencyViewModel(emergencyRepository: _ErrorEmergencyRepository()),
        EmergencyEtaEstimateScreen(requestId: 'request-1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Unable to load this emergency request. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('US-19 shows waiting and unavailable live-location states', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'dispatchStatus': 'no_eligible_technician',
    });

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        TrackTechnicianArrivalScreen(requestId: 'request-1'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Waiting for technician assignment'), findsOneWidget);
    expect(
      find.textContaining('approval, availability, service, and coverage'),
      findsOneWidget,
    );
    expect(find.text('Retry technician search'), findsOneWidget);
    expect(find.text('Technician location unavailable'), findsOneWidget);
  });

  testWidgets('US-19 shows assigned technician details, not coverage GPS', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'assignedTechnicianId': 'technician-1',
      'status': 'accepted',
    });
    final technicians = _assignedTechnicians(phone: '9801234567');

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        TrackTechnicianArrivalScreen(requestId: 'request-1'),
        technicians: technicians,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Assigned Technician'), findsOneWidget);
    expect(find.textContaining('9801234567'), findsOneWidget);
    expect(find.text('Waiting for a GPS update'), findsOneWidget);
    expect(find.textContaining('27.7172'), findsNothing);
    expect(find.textContaining('2.4 km'), findsNothing);
  });

  testWidgets('US-19 displays a fresh assigned technician GPS location', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'assignedTechnicianId': 'technician-1',
      'status': 'en_route',
    });
    await firestore
        .collection('emergency_requests')
        .doc('request-1')
        .collection('tracking')
        .doc('latest')
        .set({
          'requestId': 'request-1',
          'technicianId': 'technician-1',
          'latitude': 27.7172,
          'longitude': 85.3240,
          'updatedAt': Timestamp.fromDate(DateTime.now()),
          'expiresAt': Timestamp.fromDate(
            DateTime.now().add(const Duration(seconds: 45)),
          ),
        });
    final technicians = _assignedTechnicians(phone: '9801234567');

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        TrackTechnicianArrivalScreen(requestId: 'request-1'),
        technicians: technicians,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Current technician location'), findsOneWidget);
    expect(find.textContaining('27.71720, 85.32400'), findsOneWidget);
    expect(find.textContaining('Updated'), findsOneWidget);
  });

  testWidgets('US-20 enables calling only with assigned technician contact', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'assignedTechnicianId': 'technician-1',
    });
    final technicians = _assignedTechnicians(phone: '+977 9801234567');
    Uri? calledUri;

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        ContactEmergencyTechnicianScreen(
          requestId: 'request-1',
          phoneLauncher: (uri) async {
            calledUri = uri;
            return true;
          },
        ),
        technicians: technicians,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Assigned Technician'), findsOneWidget);
    expect(find.text('+977 9801234567'), findsOneWidget);
    await tester.tap(find.text('Call technician'));
    await tester.pumpAndSettle();

    expect(calledUri, Uri(scheme: 'tel', path: '+9779801234567'));
  });

  testWidgets('US-20 handles missing contact details', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('emergency_requests').doc('request-1').set({
      ..._requestData(),
      'assignedTechnicianId': 'technician-1',
    });
    final technicians = _assignedTechnicians(phone: null);

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        ContactEmergencyTechnicianScreen(requestId: 'request-1'),
        technicians: technicians,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Phone number unavailable'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('US-21 reflects Firestore status updates for the request', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final requestRef = firestore
        .collection('emergency_requests')
        .doc('request-1');
    await requestRef.set(_requestData());

    await tester.pumpWidget(
      _app(
        _viewModel(firestore),
        ReceiveEmergencyUpdatesScreen(requestId: 'request-1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Awaiting technician'), findsOneWidget);

    await requestRef.update({
      'status': 'en_route',
      'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20, 10, 5)),
    });
    await tester.pumpAndSettle();

    expect(find.text('Technician en route'), findsOneWidget);
    expect(find.textContaining('Push notifications'), findsOneWidget);
  });

  testWidgets('US-21 shows an empty state for a missing request', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _viewModel(FakeFirebaseFirestore()),
        ReceiveEmergencyUpdatesScreen(requestId: 'missing'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('This emergency request is unavailable or could not be found.'),
      findsOneWidget,
    );
  });
}

Map<String, dynamic> _requestData() => {
  'customerId': 'customer-1',
  'customerName': 'Customer One',
  'customerPhone': '9800000000',
  'category': 'Burst Pipe / Flooding',
  'description': 'A pipe is leaking in the kitchen.',
  'latitude': 27.7,
  'longitude': 85.3,
  'address': 'Example address',
  'status': 'pending',
  'assignedTechnicianId': null,
  'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20, 10)),
  'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 20, 10)),
};

EmergencyViewModel _viewModel(FakeFirebaseFirestore firestore) {
  return EmergencyViewModel(
    emergencyRepository: EmergencyRepositoryImpl(
      EmergencyFirestoreService(
        firestore: firestore,
        currentUserId: () => 'customer-1',
      ),
    ),
  );
}

Widget _app(
  EmergencyViewModel emergencyViewModel,
  Widget screen, {
  TechnicianRepository? technicians,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<EmergencyViewModel>.value(
        value: emergencyViewModel,
      ),
      ChangeNotifierProvider<BookingViewModel>(
        create: (_) =>
            BookingViewModel(bookingRepository: _EmptyBookingRepository()),
      ),
      Provider<AdditionalChargeRepository>(
        create: (_) => _EmptyAdditionalChargeRepository(),
      ),
      if (technicians != null)
        Provider<TechnicianRepository>.value(value: technicians),
    ],
    child: MaterialApp(home: screen),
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
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TechnicianRepository _assignedTechnicians({required String? phone}) =>
    _AssignedTechnicianRepository(
      AssignedTechnicianProfile(
        technicianId: 'technician-1',
        name: 'Assigned Technician',
        workType: null,
        verificationStatus: 'approved',
        rating: null,
        phone: phone,
      ),
    );

class _AssignedTechnicianRepository implements TechnicianRepository {
  const _AssignedTechnicianRepository(this.profile);

  final AssignedTechnicianProfile profile;

  @override
  Future<AssignedTechnicianProfile> getAssignedTechnicianProfile({
    required String technicianId,
    String? bookingId,
    String? emergencyRequestId,
  }) async => profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ErrorEmergencyRepository implements EmergencyRepository {
  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async {
    throw StateError('Not used.');
  }

  @override
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) => const Stream.empty();

  @override
  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  ) => Stream.error(StateError('Firestore unavailable.'));

  @override
  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  ) => const Stream.empty();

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
  Future<void> updateEmergencyJobStatus(
    String requestId,
    String status,
  ) async {}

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

class _DispatchResponseEmergencyRepository extends _ErrorEmergencyRepository {
  _DispatchResponseEmergencyRepository(this.dispatchStatus);

  final String dispatchStatus;

  @override
  Future<String> retryEmergencyDispatch(String requestId) async =>
      dispatchStatus;
}
