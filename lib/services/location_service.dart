import 'package:geolocator/geolocator.dart';

class LocationService {
  final Future<bool> Function() _isLocationServiceEnabled;
  final Future<LocationPermission> Function() _checkPermission;
  final Future<LocationPermission> Function() _requestPermission;
  final Future<Position> Function(LocationSettings settings)
  _getCurrentPosition;
  final Stream<Position> Function(LocationSettings settings) _getPositionStream;

  LocationService({
    Future<bool> Function()? isLocationServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
    Future<Position> Function(LocationSettings settings)? getCurrentPosition,
    Stream<Position> Function(LocationSettings settings)? getPositionStream,
  }) : _isLocationServiceEnabled =
           isLocationServiceEnabled ?? Geolocator.isLocationServiceEnabled,
       _checkPermission = checkPermission ?? Geolocator.checkPermission,
       _requestPermission = requestPermission ?? Geolocator.requestPermission,
       _getCurrentPosition =
           getCurrentPosition ??
           ((settings) =>
               Geolocator.getCurrentPosition(locationSettings: settings)),
       _getPositionStream =
           getPositionStream ??
           ((settings) =>
               Geolocator.getPositionStream(locationSettings: settings));

  static bool hasValidCoordinates(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  Future<Position> getCurrentLocation() async {
    await _ensureLocationAccess();
    return _getCurrentPosition(
      const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<Stream<Position>> getLocationStream() async {
    await _ensureLocationAccess();
    return _getPositionStream(
      const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      ),
    );
  }

  Future<void> _ensureLocationAccess() async {
    final serviceEnabled = await _isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    var permission = await _checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission denied.');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission permanently denied. '
        'Please enable it in app settings.',
      );
    }

    if (permission == LocationPermission.unableToDetermine) {
      throw Exception('Unable to determine location permission.');
    }
  }
}
