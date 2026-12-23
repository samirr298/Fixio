import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/emergency_technician_location.dart';
import 'package:fixio/view/emergency/emergency_live_map.dart';

void main() {
  group('emergency live map', () {
    testWidgets('legend distinguishes confirmed, technician, and device GPS', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: EmergencyTrackingMapLegend()),
      );

      expect(find.text('Confirmed emergency location'), findsOneWidget);
      expect(find.text("Technician's latest GPS"), findsOneWidget);
      expect(find.text('Your device GPS (when permitted)'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.byIcon(Icons.build), findsOneWidget);
      expect(find.byIcon(Icons.my_location), findsOneWidget);
    });

    testWidgets('shows route, distance, and ETA as unavailable', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EmergencyRoutingUnavailablePanel(),
            ),
          ),
        ),
      );

      expect(find.text('Road route unavailable'), findsOneWidget);
      expect(find.text('Road distance'), findsOneWidget);
      expect(find.text('Estimated arrival'), findsOneWidget);
      expect(find.text('Unavailable'), findsNWidgets(2));
    });

    test('customer pin and technician GPS use separate coordinates', () {
      final now = DateTime.utc(2027, 1, 15, 10);
      final markers = emergencyLiveMapMarkers(
        request: _request(id: 'request-1', latitude: 27.72, longitude: 85.33),
        latestLocation: _location(
          requestId: 'request-1',
          technicianId: 'tech-1',
          latitude: 27.71,
          longitude: 85.32,
          now: now,
        ),
        technicianId: 'tech-1',
        now: now,
      );

      expect(markers.customer, const LatLng(27.72, 85.33));
      expect(markers.technician, const LatLng(27.71, 85.32));
      expect(markers.customer, isNot(markers.technician));
    });

    test('uses the latest technician coordinates when GPS updates', () {
      final now = DateTime.utc(2027, 1, 15, 10);
      final markers = emergencyLiveMapMarkers(
        request: _request(id: 'request-1', latitude: 27.72, longitude: 85.33),
        latestLocation: _location(
          requestId: 'request-1',
          technicianId: 'tech-1',
          latitude: 27.70,
          longitude: 85.31,
          now: now,
        ),
        technicianId: 'tech-1',
        now: now,
      );
      final updatedMarkers = emergencyLiveMapMarkers(
        request: _request(id: 'request-1', latitude: 27.72, longitude: 85.33),
        latestLocation: _location(
          requestId: 'request-1',
          technicianId: 'tech-1',
          latitude: 27.71,
          longitude: 85.32,
          now: now.add(const Duration(seconds: 15)),
        ),
        technicianId: 'tech-1',
        now: now.add(const Duration(seconds: 15)),
      );

      expect(markers.technician, const LatLng(27.70, 85.31));
      expect(updatedMarkers.technician, const LatLng(27.71, 85.32));
      expect(updatedMarkers.customer, markers.customer);
    });

    test('hides stale or unrelated technician locations', () {
      final now = DateTime.utc(2027, 1, 15, 10);
      final stale = _location(
        requestId: 'request-1',
        technicianId: 'tech-1',
        latitude: 27.71,
        longitude: 85.32,
        now: now.subtract(const Duration(minutes: 3)),
      );
      final unrelated = _location(
        requestId: 'other-request',
        technicianId: 'other-tech',
        latitude: 27.71,
        longitude: 85.32,
        now: now,
      );

      expect(
        emergencyLiveMapMarkers(
          request: _request(id: 'request-1', latitude: 27.72, longitude: 85.33),
          latestLocation: stale,
          technicianId: 'tech-1',
          now: now,
        ).technician,
        isNull,
      );
      expect(
        emergencyLiveMapMarkers(
          request: _request(id: 'request-1', latitude: 27.72, longitude: 85.33),
          latestLocation: unrelated,
          technicianId: 'tech-1',
          now: now,
        ).technician,
        isNull,
      );
    });

    test('provides messages for every supported emergency status', () {
      for (final status in [
        'pending',
        'assigned',
        'accepted',
        'en_route',
        'arrived',
        'completed',
        'cancelled',
      ]) {
        expect(emergencyTrackingMessage(status), isNotEmpty);
      }
      expect(emergencyTrackingMessage('completed'), contains('stopped'));
      expect(emergencyTrackingMessage('cancelled'), contains('stopped'));
    });
  });
}

EmergencyRequestModel _request({
  required String id,
  required double latitude,
  required double longitude,
}) {
  return EmergencyRequestModel(
    id: id,
    customerId: 'customer-1',
    customerName: 'Customer',
    customerPhone: '5550100',
    category: 'Plumbing',
    description: 'Emergency',
    latitude: latitude,
    longitude: longitude,
    address: 'Customer address',
    status: 'accepted',
  );
}

EmergencyTechnicianLocation _location({
  required String requestId,
  required String technicianId,
  required double latitude,
  required double longitude,
  required DateTime now,
}) {
  return EmergencyTechnicianLocation(
    requestId: requestId,
    technicianId: technicianId,
    latitude: latitude,
    longitude: longitude,
    updatedAt: now,
    expiresAt: now.add(const Duration(minutes: 2)),
  );
}
