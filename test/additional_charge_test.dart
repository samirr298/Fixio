import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:fixio/model/additional_charge_model.dart';
import 'package:fixio/services/additional_charge_firestore_service.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:http/http.dart' as http;

void main() {
  group('US-37: AdditionalChargeModel & Validation Tests', () {
    test('1. Total calculation formula computes labour + material + other correctly', () {
      final total = AdditionalChargeModel.calculateTotal(500.0, 750.0, 250.0);
      expect(total, equals(1500.0));
    });

    test('2. Valid model passes validation check', () {
      final model = AdditionalChargeModel(
        id: 'CHG-101',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Replaced corroded junction pipe elbow.',
        category: 'Parts & Materials',
        reason: 'Corrosion discovered behind wall during pipe repair.',
        labourCost: 400.0,
        materialCost: 600.0,
        otherCost: 0.0,
        totalAmount: 1000.0,
        originalBookingAmount: 1200.0,
        createdAt: DateTime.now(),
      );

      expect(model.validate(), isNull);
    });

    test('3. Empty description or reason fails validation', () {
      final emptyDesc = AdditionalChargeModel(
        id: 'CHG-102',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: '   ',
        reason: 'Unforeseen issue',
        labourCost: 500.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 500.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(emptyDesc.validate(), contains('description is required'));

      final emptyReason = AdditionalChargeModel(
        id: 'CHG-103',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Replaced pipe',
        reason: '',
        labourCost: 500.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 500.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(
        emptyReason.validate(),
        contains('Reason for additional charges is required'),
      );
    });

    test('4. Negative costs or zero total fails validation', () {
      final negativeCost = AdditionalChargeModel(
        id: 'CHG-104',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Pipe fix',
        reason: 'Corrosion',
        labourCost: -200.0,
        materialCost: 500.0,
        otherCost: 0.0,
        totalAmount: 300.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(negativeCost.validate(), contains('cannot be negative'));

      final zeroTotal = AdditionalChargeModel(
        id: 'CHG-105',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Pipe fix',
        reason: 'Corrosion',
        labourCost: 0.0,
        materialCost: 0.0,
        otherCost: 0.0,
        totalAmount: 0.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(zeroTotal.validate(), contains('must be greater than zero'));
    });

    test('5. Amount exceeding maximum limit (NPR 50,000) is rejected', () {
      final excessiveAmount = AdditionalChargeModel(
        id: 'CHG-106',
        bookingId: 'BK-1001',
        customerId: 'CUST-001',
        technicianId: 'TECH-001',
        technicianName: 'Navam Shrestha',
        description: 'Major overhaul',
        reason: 'Complete replacement',
        labourCost: 30000.0,
        materialCost: 30000.0,
        otherCost: 0.0,
        totalAmount: 60000.0,
        originalBookingAmount: 1000.0,
        createdAt: DateTime.now(),
      );

      expect(
        excessiveAmount.validate(),
        contains('exceeds maximum allowed limit'),
      );
    });

    test('6. Model requires at least one bookingId or emergencyRequestId reference', () {
      expect(
        () => AdditionalChargeModel(
          id: 'CHG-107',
          bookingId: null,
          emergencyRequestId: null,
          customerId: 'CUST-001',
          technicianId: 'TECH-001',
          technicianName: 'Navam Shrestha',
          description: 'Pipe fix',
          reason: 'Corrosion',
          labourCost: 500.0,
          materialCost: 0.0,
          otherCost: 0.0,
          totalAmount: 500.0,
          originalBookingAmount: 1000.0,
          createdAt: DateTime.now(),
        ),
        throwsArgumentError,
      );
    });

    test('7. Model serialization toMap and fromMap works correctly', () {
      final now = DateTime.now();
      final original = AdditionalChargeModel(
        id: 'CHG-108',
        emergencyRequestId: 'EMG-901',
        customerId: 'CUST-002',
        technicianId: 'TECH-002',
        technicianName: 'Ramesh Thapa',
        description: 'Emergency valve replace',
        category: 'Emergency Parts',
        reason: 'Water main seized',
        labourCost: 800.0,
        materialCost: 1200.0,
        otherCost: 200.0,
        totalAmount: 2200.0,
        originalBookingAmount: 1500.0,
        status: AdditionalChargeStatus.pending,
        createdAt: now,
      );

      final map = original.toMap();
      expect(map['id'], equals('CHG-108'));
      expect(map['emergencyRequestId'], equals('EMG-901'));
      expect(map['labourCostPaisa'], equals(80000));
      expect(map['materialCostPaisa'], equals(120000));
      expect(map['totalAmountPaisa'], equals(220000));
      expect(map.containsKey('totalAmount'), isFalse);
      expect(map['status'], equals('pending'));

      final restored = AdditionalChargeModel.fromMap('CHG-108', map);
      expect(restored.description, equals('Emergency valve replace'));
      expect(restored.totalAmount, equals(2200.0));
      expect(restored.status, equals(AdditionalChargeStatus.pending));
    });

    test('reads legacy NPR charges without losing the original amount', () {
      final restored = AdditionalChargeModel.fromMap('legacy-charge', {
        'bookingId': 'booking-1',
        'customerId': 'customer-1',
        'technicianId': 'tech-1',
        'labourCost': 12.34,
        'materialCost': 5.66,
        'otherCost': 0,
        'totalAmount': 18,
        'originalBookingAmount': 100,
      });

      expect(restored.totalAmountPaisa, 1800);
      expect(restored.originalBookingAmountPaisa, 10000);
    });

    test('8. Approval status and payment state remain separate', () {
      final approvedRequest = AdditionalChargeModel(
        id: 'CHG-109',
        bookingId: 'BK-1002',
        customerId: 'CUST-003',
        technicianId: 'TECH-003',
        technicianName: 'Navam Shrestha',
        description: 'Geyser element replacement',
        reason: 'Burnt heating element',
        labourCost: 500.0,
        materialCost: 1500.0,
        otherCost: 0.0,
        totalAmount: 2000.0,
        originalBookingAmount: 1000.0,
        status: AdditionalChargeStatus.approved,
        createdAt: DateTime.now(),
      );

      // Verify that status is approved, but payable total is calculated separately from payment completion
      expect(approvedRequest.status, equals(AdditionalChargeStatus.approved));
      final totalPayable =
          approvedRequest.originalBookingAmount + approvedRequest.totalAmount;
      expect(totalPayable, equals(3000.0));
    });
  });

  group('US-37: AdditionalChargeFirestoreService', () {
    test(
      'submits paisa amounts and decisions through the trusted API',
      () async {
        final createHttp = _FakeHttpClient(
          body: '{"status":"pending","chargeId":"charge-1"}',
        );
        final technicianService = AdditionalChargeFirestoreService(
          firestore: FakeFirebaseFirestore(),
          currentUserId: () => 'tech-1',
          apiClient: FixioApiClient(
            idTokenProvider: () async => 'technician-token',
            httpClient: createHttp,
            baseUri: Uri.parse('https://example.test/'),
          ),
        );
        final request = AdditionalChargeModel(
          id: 'charge-1',
          bookingId: 'booking-1',
          customerId: 'customer-1',
          technicianId: 'tech-1',
          technicianName: 'Navam Shrestha',
          description: 'Replace damaged connector.',
          reason: 'The existing connector is cracked.',
          labourCost: 200.25,
          materialCost: 300.50,
          otherCost: 0,
          totalAmount: 500.75,
          originalBookingAmount: 1200,
          createdAt: DateTime.now(),
        );

        await technicianService.createAdditionalChargeRequest(request);
        final requestBody =
            jsonDecode(createHttp.requestBody!) as Map<String, dynamic>;
        expect(
          createHttp.requestedUri?.path,
          '/api/additional-charges/request',
        );
        expect(requestBody['totalAmountPaisa'], 50075);
        expect(requestBody['labourCostPaisa'], 20025);
        expect(requestBody.containsKey('customerId'), isFalse);
        expect(requestBody.containsKey('originalBookingAmountPaisa'), isFalse);

        final decisionHttp = _FakeHttpClient(
          body: '{"status":"approved","chargeId":"charge-1"}',
        );
        final customerService = AdditionalChargeFirestoreService(
          firestore: FakeFirebaseFirestore(),
          currentUserId: () => 'customer-1',
          apiClient: FixioApiClient(
            idTokenProvider: () async => 'customer-token',
            httpClient: decisionHttp,
            baseUri: Uri.parse('https://example.test/'),
          ),
        );
        await customerService.respondToChargeRequest(
          requestId: 'charge-1',
          status: 'approved',
          customerId: 'customer-1',
        );
        expect(
          decisionHttp.requestedUri?.path,
          '/api/additional-charges/respond',
        );
        expect(jsonDecode(decisionHttp.requestBody!)['status'], 'approved');
      },
    );

    test(
      'rejects invalid submissions locally and reports backend failures',
      () async {
        final request = AdditionalChargeModel(
          id: 'charge-invalid',
          bookingId: 'booking-1',
          customerId: 'customer-1',
          technicianId: 'tech-1',
          technicianName: 'Technician',
          description: 'Work',
          reason: 'Reason',
          labourCost: 100.001,
          materialCost: 0,
          otherCost: 0,
          totalAmount: 100.001,
          originalBookingAmount: 100,
          createdAt: DateTime.now(),
        );
        final service = AdditionalChargeFirestoreService(
          firestore: FakeFirebaseFirestore(),
          currentUserId: () => 'tech-1',
          apiClient: FixioApiClient(
            idTokenProvider: () async => 'technician-token',
            httpClient: _FakeHttpClient(
              body: '{"status":"pending","chargeId":"charge-invalid"}',
            ),
          ),
        );
        await expectLater(
          service.createAdditionalChargeRequest(request),
          throwsArgumentError,
        );
      },
    );
  });
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient({required this.body});

  final String body;
  Uri? requestedUri;
  String? requestBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedUri = request.url;
    if (request is http.Request) requestBody = request.body;
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
    );
  }
}
