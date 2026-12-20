import 'dart:collection';
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fixio/services/emergency_firestore_service.dart';
import 'package:fixio/services/fixio_api_client.dart';
import 'package:fixio/services/technician_profile_functions_service.dart';

void main() {
  group('FixioApiClient request authentication', () {
    test(
      'gets the Firebase token before sending and never adds a UID',
      () async {
        var tokenRequested = false;
        late http.Request sentRequest;
        final apiClient = FixioApiClient(
          baseUri: Uri.parse('https://api.test/'),
          idTokenProvider: () async {
            tokenRequested = true;
            return 'firebase-id-token';
          },
          httpClient: MockClient((request) async {
            sentRequest = request;
            return http.Response('{"ok":true}', 200);
          }),
        );
        addTearDown(apiClient.close);

        final response = await apiClient.post('/probe', {'requestId': 'r-1'});

        expect(tokenRequested, isTrue);
        expect(
          sentRequest.headers['authorization'],
          'Bearer firebase-id-token',
        );
        expect(sentRequest.headers['content-type'], 'application/json');
        expect(jsonDecode(sentRequest.body), {'requestId': 'r-1'});
        expect(jsonDecode(sentRequest.body).containsKey('uid'), isFalse);
        expect(response, {'ok': true});
      },
    );

    test('does not send a request without a Firebase ID token', () async {
      var requestSent = false;
      final apiClient = FixioApiClient(
        idTokenProvider: () async => null,
        httpClient: MockClient((_) async {
          requestSent = true;
          return http.Response('{}', 200);
        }),
      );
      addTearDown(apiClient.close);

      await expectLater(
        apiClient.post('/probe', const {}),
        throwsA(
          isA<FixioApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.code, 'code', 'unauthenticated'),
        ),
      );
      expect(requestSent, isFalse);
    });
  });

  test(
    'migrates emergency operations with their existing request shapes',
    () async {
      final responses = Queue<http.Response>.from([
        http.Response('{"status":"assigned"}', 200),
        http.Response('{"status":"accepted"}', 200),
        http.Response('{"updated":true}', 200),
        http.Response('{"stopped":true}', 200),
      ]);
      final requests = <http.Request>[];
      final apiClient = _apiClient(responses, requests);
      addTearDown(apiClient.close);
      final service = EmergencyFirestoreService(
        firestore: FakeFirebaseFirestore(),
        apiClient: apiClient,
        currentUserId: () => 'customer-1',
      );

      expect(await service.retryEmergencyDispatch('request-1'), 'assigned');
      await service.updateEmergencyJobStatus('request-1', 'accepted');
      await service.updateEmergencyTechnicianLocation('request-1', 27.7, 85.3);
      await service.stopEmergencyTechnicianLocationSharing('request-1');

      expect(requests.map((request) => request.url.path), [
        '/api/emergency/dispatch',
        '/api/emergency/status',
        '/api/emergency/location',
        '/api/emergency/location/stop',
      ]);
      expect(requests.map((request) => jsonDecode(request.body)), [
        {'requestId': 'request-1'},
        {'requestId': 'request-1', 'status': 'accepted'},
        {'requestId': 'request-1', 'latitude': 27.7, 'longitude': 85.3},
        {'requestId': 'request-1'},
      ]);
      expect(
        requests.every(
          (request) => request.headers['authorization'] == 'Bearer test-token',
        ),
        isTrue,
      );
      expect(
        requests.every(
          (request) => !jsonDecode(request.body).containsKey('uid'),
        ),
        isTrue,
      );
    },
  );

  test(
    'preserves technician discovery pagination and assigned profile parsing',
    () async {
      final responses = Queue<http.Response>.from([
        http.Response(
          jsonEncode({
            'technicians': [
              {
                'technicianId': 'tech-1',
                'name': 'Technician One',
                'serviceIds': ['plumbing'],
                'workType': 'Independent Contractor',
                'verificationStatus': 'approved',
                'isAvailable': true,
                'rating': 4.7,
                'reviewCount': 12,
                'experienceYears': 5,
                'completedJobs': 20,
                'distanceKm': 2.4,
              },
            ],
            'nextCursor': 'cursor-2',
            'hasMore': true,
          }),
          200,
        ),
        http.Response(
          jsonEncode({
            'technician': {
              'technicianId': 'tech-1',
              'name': 'Technician One',
              'phone': '+977 9800000000',
            },
          }),
          200,
        ),
      ]);
      final requests = <http.Request>[];
      final apiClient = _apiClient(responses, requests);
      addTearDown(apiClient.close);
      final service = TechnicianProfileFunctionsService(apiClient: apiClient);

      final page = await service.discoverTechnicians(
        serviceId: 'plumbing',
        latitude: 27.7,
        longitude: 85.3,
        pageSize: 10,
        cursor: 'cursor-1',
      );
      final profile = await service.getAssignedTechnicianProfile(
        technicianId: 'tech-1',
        emergencyRequestId: 'request-1',
      );

      expect(page.technicians.single.technicianId, 'tech-1');
      expect(page.technicians.single.distanceKm, 2.4);
      expect(page.nextCursor, 'cursor-2');
      expect(page.hasMore, isTrue);
      expect(profile.technicianId, 'tech-1');
      expect(profile.phone, '+977 9800000000');
      expect(requests.map((request) => request.url.path), [
        '/api/technicians/discover',
        '/api/technicians/assigned-profile',
      ]);
      expect(jsonDecode(requests.first.body), {
        'serviceId': 'plumbing',
        'latitude': 27.7,
        'longitude': 85.3,
        'pageSize': 10,
        'cursor': 'cursor-1',
      });
      expect(jsonDecode(requests.last.body), {
        'technicianId': 'tech-1',
        'emergencyRequestId': 'request-1',
      });
      expect(
        requests.every(
          (request) => !jsonDecode(request.body).containsKey('uid'),
        ),
        isTrue,
      );
    },
  );

  group('FixioApiClient failures', () {
    for (final (statusCode, expectedCode) in [
      (400, 'invalid-argument'),
      (401, 'unauthenticated'),
      (403, 'permission-denied'),
      (500, 'internal'),
    ]) {
      test('handles HTTP $statusCode safely', () async {
        final messageExpectation = statusCode == 400
            ? equals('backend response detail')
            : isNot(contains('backend response detail'));
        final apiClient = FixioApiClient(
          idTokenProvider: () async => 'test-token',
          httpClient: MockClient((_) async {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': expectedCode,
                  'message': 'backend response detail',
                },
              }),
              statusCode,
            );
          }),
        );
        addTearDown(apiClient.close);

        await expectLater(
          apiClient.post('/probe', const {}),
          throwsA(
            isA<FixioApiException>()
                .having((error) => error.statusCode, 'statusCode', statusCode)
                .having((error) => error.code, 'code', expectedCode)
                .having(
                  (error) => error.message,
                  'message',
                  messageExpectation,
                ),
          ),
        );
      });
    }

    test('maps request timeouts to a safe error', () async {
      final apiClient = FixioApiClient(
        idTokenProvider: () async => 'test-token',
        timeout: const Duration(milliseconds: 5),
        httpClient: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return http.Response('{}', 200);
        }),
      );
      addTearDown(apiClient.close);

      await expectLater(
        apiClient.post('/probe', const {}),
        throwsA(
          isA<FixioApiException>().having(
            (error) => error.code,
            'code',
            'timeout',
          ),
        ),
      );
    });

    test('maps network failures to a safe error', () async {
      final apiClient = FixioApiClient(
        idTokenProvider: () async => 'test-token',
        httpClient: MockClient((_) async {
          throw http.ClientException('internal socket detail');
        }),
      );
      addTearDown(apiClient.close);

      await expectLater(
        apiClient.post('/probe', const {}),
        throwsA(
          isA<FixioApiException>()
              .having((error) => error.code, 'code', 'network_error')
              .having(
                (error) => error.message,
                'message',
                isNot(contains('internal socket detail')),
              ),
        ),
      );
    });
  });
}

FixioApiClient _apiClient(
  Queue<http.Response> responses,
  List<http.Request> requests,
) {
  return FixioApiClient(
    baseUri: Uri.parse('https://api.test/'),
    idTokenProvider: () async => 'test-token',
    httpClient: MockClient((request) async {
      requests.add(request);
      return responses.removeFirst();
    }),
  );
}
