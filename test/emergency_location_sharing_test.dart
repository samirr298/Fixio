import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:galli_maps_package/galli_maps_package.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/emergency_technician_location.dart';
import 'package:fixio/repository/emergency_repository.dart';
import 'package:fixio/services/location_service.dart';
import 'package:fixio/view/emergency/emergency_sos.dart';
import 'package:fixio/viewmodel/emergency_viewmodel.dart';

void main() {
  testWidgets('manual map selection replaces the location only after confirm', (
    tester,
  ) async {
    _setTestViewport(tester);
    final viewModel = EmergencyViewModel(
      emergencyRepository: _UnusedEmergencyRepository(),
    );
    final locationService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.whileInUse,
      requestPermission: () async => LocationPermission.whileInUse,
      getCurrentPosition: (_) async => _position(27.7172, 85.3240),
    );
    var mapPickerCalled = false;
    double? pickerInitialLatitude;
    double? pickerInitialLongitude;

    await tester.pumpWidget(
      ChangeNotifierProvider<EmergencyViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: EmergencySosScreen(
            locationService: locationService,
            locationPicker: (_, initialCoordinates) async {
              mapPickerCalled = true;
              pickerInitialLatitude = initialCoordinates?.latitude;
              pickerInitialLongitude = initialCoordinates?.longitude;
              return const GalliPickedLocation(
                latitude: 27.72,
                longitude: 85.33,
                name: 'Selected place',
                address: '12 Sample Street',
              );
            },
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Share location'));
    await tester.tap(find.text('Share location'));
    await tester.pumpAndSettle();
    expect(find.text('27.71720, 85.32400'), findsOneWidget);

    await tester.ensureVisible(find.text('Choose on map'));
    await tester.tap(find.text('Choose on map'));
    await tester.pumpAndSettle();
    expect(mapPickerCalled, isTrue);
    expect(pickerInitialLatitude, closeTo(27.7172, 0.000001));
    expect(pickerInitialLongitude, closeTo(85.3240, 0.000001));
    expect(find.text('Confirm emergency location'), findsOneWidget);
    expect(find.text('12 Sample Street\n\n27.72000, 85.33000'), findsOneWidget);
    expect(find.text('27.71720, 85.32400'), findsOneWidget);

    await tester.tap(find.text('Use this location'));
    await tester.pumpAndSettle();

    expect(find.text('27.72000, 85.33000'), findsOneWidget);
    expect(find.text('12 Sample Street'), findsOneWidget);
  });

  testWidgets('shows actual coordinates after location sharing succeeds', (
    tester,
  ) async {
    _setTestViewport(tester);
    final viewModel = EmergencyViewModel(
      emergencyRepository: _UnusedEmergencyRepository(),
    );
    final locationService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.whileInUse,
      requestPermission: () async => LocationPermission.whileInUse,
      getCurrentPosition: (_) async => _position(27.7172, 85.3240),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<EmergencyViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: EmergencySosScreen(locationService: locationService),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Share location'));
    await tester.tap(find.text('Share location'));
    await tester.pumpAndSettle();

    expect(find.text('27.71720, 85.32400'), findsOneWidget);
    expect(
      find.text('Location is ready to include with your SOS request.'),
      findsOneWidget,
    );
    expect(find.text('Update'), findsOneWidget);
  });

  testWidgets('shows a clear error when location access is denied', (
    tester,
  ) async {
    _setTestViewport(tester);
    final viewModel = EmergencyViewModel(
      emergencyRepository: _UnusedEmergencyRepository(),
    );
    final locationService = LocationService(
      isLocationServiceEnabled: () async => true,
      checkPermission: () async => LocationPermission.denied,
      requestPermission: () async => LocationPermission.denied,
      getCurrentPosition: (_) async => _position(27.7172, 85.3240),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<EmergencyViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: EmergencySosScreen(locationService: locationService),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Share location'));
    await tester.tap(find.text('Share location'));
    await tester.pumpAndSettle();

    expect(find.text('Location permission denied.'), findsOneWidget);
    expect(find.text('Location not shared'), findsOneWidget);
  });
}

void _setTestViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

class _UnusedEmergencyRepository implements EmergencyRepository {
  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async {
    throw StateError('Not used in location sharing tests.');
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
