import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/emergency_technician_location.dart';
import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/services/emergency_firestore_service.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:http/http.dart' as http;

void main() {
  group('EmergencyFirestoreService ownership and assignment', () {
    test(
      'creates an unassigned pending request for the authenticated user',
      () async {
        final firestore = FakeFirebaseFirestore();
        final service = _service(firestore, userId: 'customer-1');
        final request = _request(
          customerId: 'customer-1',
          estimatedEtaMinutes: 20,
          estimatedCostNpr: 1500,
        );

        final requestId = await service.createEmergencyRequest(request);
        final saved = await firestore
            .collection('emergency_requests')
            .doc(requestId)
            .get();

        expect(saved.data()?['customerId'], 'customer-1');
        expect(saved.data()?['customerName'], 'Customer Example');
        expect(saved.data()?['customerPhone'], '5550100');
        expect(saved.data()?['category'], 'Burst Pipe / Flooding');
        expect(
          saved.data()?['description'],
          'Water is leaking from the kitchen pipe.',
        );
        expect(saved.data()?['latitude'], 40);
        expect(saved.data()?['longitude'], -74);
        expect(saved.data()?['address'], '12 Sample Street');
        expect(saved.data()?['status'], 'pending');
        expect(saved.data()?['assignedTechnicianId'], isNull);
        expect(saved.data()?.containsKey('estimatedEtaMinutes'), isFalse);
        expect(saved.data()?.containsKey('estimatedCostNpr'), isFalse);
        expect(saved.data()?.containsKey('createdAt'), isTrue);
        expect(saved.data()?.containsKey('updatedAt'), isTrue);
      },
    );

    test(
      'reuses an identical pending SOS instead of creating a duplicate',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore
            .collection('emergency_requests')
            .doc('existing-request')
            .set({
              'customerId': 'customer-1',
              'category': 'Burst Pipe / Flooding',
              'description': 'Water is leaking from the kitchen pipe.',
              'latitude': 40.0,
              'longitude': -74.0,
              'status': 'pending',
              'assignedTechnicianId': null,
            });
        final service = _service(firestore, userId: 'customer-1');

        final requestId = await service.createEmergencyRequest(
          _request(customerId: 'customer-1'),
        );

        expect(requestId, 'existing-request');
        expect(
          (await firestore.collection('emergency_requests').get()).docs,
          hasLength(1),
        );
      },
    );

    test('rejects foreign ownership and non-pending creation', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore, userId: 'customer-1');

      await expectLater(
        service.createEmergencyRequest(_request(customerId: 'customer-2')),
        throwsStateError,
      );
      await expectLater(
        service.createEmergencyRequest(
          _request(customerId: 'customer-1', status: 'assigned'),
        ),
        throwsStateError,
      );
      await expectLater(
        service.createEmergencyRequest(
          _request(
            customerId: 'customer-1',
            assignedTechnicianId: 'technician-1',
          ),
        ),
        throwsStateError,
      );
      expect(
        (await firestore.collection('emergency_requests').get()).docs,
        isEmpty,
      );
    });

    test('rejects unauthenticated creation', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore, userId: null);

      await expectLater(
        service.createEmergencyRequest(_request(customerId: 'customer-1')),
        throwsStateError,
      );
      expect(
        (await firestore.collection('emergency_requests').get()).docs,
        isEmpty,
      );
    });

    test('rejects missing required fields and invalid coordinates', () async {
      final firestore = FakeFirebaseFirestore();
      final service = _service(firestore, userId: 'customer-1');
      final invalidRequests = [
        _request(customerId: 'customer-1', customerName: ''),
        _request(customerId: 'customer-1', customerPhone: ''),
        _request(customerId: 'customer-1', category: ''),
        _request(customerId: 'customer-1', description: ''),
        _request(customerId: 'customer-1', address: ''),
        _request(customerId: 'customer-1', latitude: 91),
      ];

      for (final request in invalidRequests) {
        await expectLater(
          service.createEmergencyRequest(request),
          throwsArgumentError,
        );
      }
      expect(
        (await firestore.collection('emergency_requests').get()).docs,
        isEmpty,
      );
    });

    test('dispatch failure is reported after emergency is saved', () async {
      final firestore = FakeFirebaseFirestore();
      final apiClient = FixioApiClient(
        idTokenProvider: () async => 'test-token',
        httpClient: _FakeHttpClient(
          statusCode: 503,
          body: '{"error":{"code":"service_unavailable","message":"Dispatch unavailable"}}',
        ),
        baseUri: Uri.parse('https://example.test/'),
      );
      final service = _service(
        firestore,
        userId: 'customer-1',
        apiClient: apiClient,
      );

      await expectLater(
        service.createEmergencyRequest(_request(customerId: 'customer-1')),
        throwsA(isA<FixioApiException>()),
      );
      expect(
        (await firestore.collection('emergency_requests').get()).docs,
        hasLength(1),
      );
    });

    test(
      'customer request stream is scoped to the authenticated UID',
      () async {
        final firestore = FakeFirebaseFirestore();
        final service = _service(firestore, userId: 'customer-1');

        await expectLater(
          service.watchCustomerEmergencyRequests('customer-2'),
          emitsError(isA<StateError>()),
        );
        expect(
          await service.watchCustomerEmergencyRequests('customer-1').first,
          isEmpty,
        );
      },
    );

    test(
      'single-request stream validates owner and handles missing documents',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('emergency_requests').doc('owned').set({
          'customerId': 'customer-1',
          'status': 'pending',
        });
        final ownerService = _service(firestore, userId: 'customer-1');
        final request = await ownerService
            .watchCustomerEmergencyRequest('owned')
            .first;

        expect(request?.id, 'owned');
        expect(request?.status, 'pending');
        expect(
          await ownerService.watchCustomerEmergencyRequest('missing').first,
          isNull,
        );
        await expectLater(
          _service(
            firestore,
            userId: 'customer-2',
          ).watchCustomerEmergencyRequest('owned'),
          emitsError(isA<StateError>()),
        );
        await expectLater(
          _service(
            firestore,
            userId: null,
          ).watchCustomerEmergencyRequest('owned'),
          emitsError(isA<StateError>()),
        );
      },
    );

    test('only the owner can cancel a pending unassigned request', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('emergency_requests').doc('request-1').set({
        'customerId': 'customer-1',
        'status': 'pending',
        'assignedTechnicianId': null,
        'updatedAt': 'unchanged',
      });
      final service = _service(firestore, userId: 'customer-1');

      await service.updateEmergencyStatus('request-1', 'cancelled');

      final saved = await firestore
          .collection('emergency_requests')
          .doc('request-1')
          .get();
      expect(saved.data()?['status'], 'cancelled');
      expect(saved.data()?['assignedTechnicianId'], isNull);
      expect(saved.data()?.containsKey('cancelledAt'), isTrue);
      expect(saved.data()?['cancelledBy'], 'customer-1');
    });

    test('rejects foreign and non-cancellation updates', () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('emergency_requests').doc('request-1').set({
        'customerId': 'customer-1',
        'status': 'pending',
        'assignedTechnicianId': null,
      });
      final ownerService = _service(firestore, userId: 'customer-1');
      await expectLater(
        ownerService.updateEmergencyStatus('request-1', 'completed'),
        throwsStateError,
      );
      await expectLater(
        _service(
          firestore,
          userId: 'customer-2',
        ).updateEmergencyStatus('request-1', 'cancelled'),
        throwsStateError,
      );

      expect(
        (await firestore
                .collection('emergency_requests')
                .doc('request-1')
                .get())
            .data()?['status'],
        'pending',
      );
    });
  });

  group('EmergencyViewModel request creation', () {
    test('returns no success result and exposes Firestore failures', () async {
      final viewModel = EmergencyViewModel(
        emergencyRepository: _FailingEmergencyRepository(),
      );

      final result = await viewModel.createEmergencyRequest(
        _request(customerId: 'customer-1'),
      );

      expect(result, isNull);
      expect(viewModel.errorMessage, contains('permission-denied'));
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.isCreatingEmergencyRequest, isFalse);
    });

    test(
      'blocks duplicate submissions while the first write is pending',
      () async {
        final repository = _BlockingEmergencyRepository();
        final viewModel = EmergencyViewModel(emergencyRepository: repository);
        final request = _request(customerId: 'customer-1');

        final firstSubmission = viewModel.createEmergencyRequest(request);
        final duplicateResult = await viewModel.createEmergencyRequest(request);

        expect(duplicateResult, isNull);
        expect(repository.createCallCount, 1);
        repository.result.complete('request-1');
        expect(await firstSubmission, 'request-1');
        expect(viewModel.isCreatingEmergencyRequest, isFalse);
      },
    );
  });
}

EmergencyFirestoreService _service(
  FakeFirebaseFirestore firestore, {
  required String? userId,
  FixioApiClient? apiClient,
}) {
  return EmergencyFirestoreService(
    firestore: firestore,
    currentUserId: () => userId,
    apiClient: apiClient,
  );
}

EmergencyRequestModel _request({
  required String customerId,
  String status = 'pending',
  String? assignedTechnicianId,
  double? estimatedEtaMinutes,
  double? estimatedCostNpr,
  String customerName = 'Customer Example',
  String customerPhone = '5550100',
  String category = 'Burst Pipe / Flooding',
  String description = 'Water is leaking from the kitchen pipe.',
  double latitude = 40,
  double longitude = -74,
  String address = '12 Sample Street',
}) {
  return EmergencyRequestModel(
    id: 'request-id',
    customerId: customerId,
    customerName: customerName,
    customerPhone: customerPhone,
    category: category,
    description: description,
    latitude: latitude,
    longitude: longitude,
    address: address,
    status: status,
    assignedTechnicianId: assignedTechnicianId,
    estimatedEtaMinutes: estimatedEtaMinutes,
    estimatedCostNpr: estimatedCostNpr,
  );
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient({required this.statusCode, required this.body});

  final int statusCode;
  final String body;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.value(body.codeUnits),
      statusCode,
    );
  }
}

class _FailingEmergencyRepository implements EmergencyRepository {
  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      message: 'permission-denied',
    );
  }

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
}

class _BlockingEmergencyRepository implements EmergencyRepository {
  final Completer<String> result = Completer<String>();
  int createCallCount = 0;

  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) {
    createCallCount++;
    return result.future;
  }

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
}
