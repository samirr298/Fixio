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

    test('does not start a GPS stream when permission is denied', () async {
      var streamRequested = false;
      final service = LocationService(
        isLocationServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
        getPositionStream: (_) {
          streamRequested = true;
          return const Stream<Position>.empty();
        },
      );

      await expectLater(service.getLocationStream(), throwsException);
      expect(streamRequested, isFalse);
    });

    test(
      'rejects an indeterminate permission before starting a GPS stream',
      () async {
        var streamRequested = false;
        final service = LocationService(
          isLocationServiceEnabled: () async => true,
          checkPermission: () async => LocationPermission.unableToDetermine,
          getPositionStream: (_) {
            streamRequested = true;
            return const Stream<Position>.empty();
          },
        );

        await expectLater(service.getLocationStream(), throwsException);
        expect(streamRequested, isFalse);
      },
    );

    test(
      'rejects an indeterminate result after requesting permission',
      () async {
        var streamRequested = false;
        final service = LocationService(
          isLocationServiceEnabled: () async => true,
          checkPermission: () async => LocationPermission.denied,
          requestPermission: () async => LocationPermission.unableToDetermine,
          getPositionStream: (_) {
            streamRequested = true;
            return const Stream<Position>.empty();
          },
        );

        await expectLater(service.getLocationStream(), throwsException);
        expect(streamRequested, isFalse);
      },
    );

    test(
      'starts a high-accuracy GPS stream after permission is granted',
      () async {
        LocationSettings? requestedSettings;
        final service = LocationService(
          isLocationServiceEnabled: () async => true,
          checkPermission: () async => LocationPermission.whileInUse,
          getPositionStream: (settings) {
            requestedSettings = settings;
            return Stream<Position>.value(_position(27.7, 85.3));
          },
        );

        final stream = await service.getLocationStream();
        expect(await stream.first, isA<Position>());
        expect(requestedSettings?.accuracy, LocationAccuracy.high);
        expect(requestedSettings?.distanceFilter, 0);
      },
    );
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
