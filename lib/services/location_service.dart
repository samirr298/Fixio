import 'package:geolocator/geolocator.dart';

class LocationService {

  // Get the customer's current location
  Future<Position> getCurrentLocation() async {

    // Step 1: Check whether location services are enabled
    bool serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    // Step 2: Check location permission
    LocationPermission permission =
    await Geolocator.checkPermission();

    // Step 3: Request permission if not granted
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.denied) {
        throw Exception('Location permission denied.');
      }
    }

    // Step 4: Handle permanently denied permission
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission permanently denied. '
            'Please enable it in app settings.',
      );
    }

    // Step 5: Get the current device location
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }
}
