import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fixio/services/location_service.dart';

void main() {
  group('LocationService', () {
    test('returns a position after location permission is granted', () async {
      final expected = _position(27.7, 85.3);
      LocationSettings? requestedSettings;
      var permissionRequested = false;
      final service = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async {
          permissionRequested = true;
          return LocationPermission.whileInUse;
        },
        getCurrentPosition: (settings) async {
          requestedSettings = settings;
          return expected;
        },
      );

      final position = await service.getCurrentLocation();

      expect(position, same(expected));
      expect(permissionRequested, isTrue);
      expect(requestedSettings?.accuracy, LocationAccuracy.high);
    });

    test(
      'does not request a location when location services are disabled',
      () async {
        var requestedPosition = false;
        final service = LocationService(
          isLocationServiceEnabled: () async => false,
          checkPermission: () async => LocationPermission.whileInUse,
          requestPermission: () async => LocationPermission.whileInUse,
          getCurrentPosition: (_) async {
            requestedPosition = true;
            return _position(27.7, 85.3);
          },
        );

        await expectLater(service.getCurrentLocation(), throwsException);
        expect(requestedPosition, isFalse);
      },
    );

    test('reports denied and permanently denied permissions', () async {
      final deniedService = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
        getCurrentPosition: (_) async => _position(27.7, 85.3),
      );
      final permanentlyDeniedService = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.deniedForever,
        requestPermission: () async => LocationPermission.whileInUse,
        getCurrentPosition: (_) async => _position(27.7, 85.3),
      );

      await expectLater(deniedService.getCurrentLocation(), throwsException);
      await expectLater(
        permanentlyDeniedService.getCurrentLocation(),
        throwsException,
      );
    });
  });

  group('Emergency location coordinate validation', () {
    test('accepts valid boundary coordinates and rejects invalid values', () {
      expect(LocationService.hasValidCoordinates(-90, -180), isTrue);
      expect(LocationService.hasValidCoordinates(90, 180), isTrue);
      expect(LocationService.hasValidCoordinates(90.01, 0), isFalse);
      expect(LocationService.hasValidCoordinates(0, -180.01), isFalse);
      expect(LocationService.hasValidCoordinates(double.nan, 0), isFalse);
      expect(LocationService.hasValidCoordinates(0, double.infinity), isFalse);
    });
  });
}

Position _position(double latitude, double longitude) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: DateTime.utc(2026, 12, 20),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}
