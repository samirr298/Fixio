import '../model/technician_directory_profile.dart';
import 'fixio_api_client.dart';

class TechnicianProfileFunctionsService {
  final FixioApiClient? _configuredApiClient;

  TechnicianProfileFunctionsService({FixioApiClient? apiClient})
    : _configuredApiClient = apiClient;

  late final FixioApiClient _apiClient =
      _configuredApiClient ?? FixioApiClient();

  Future<TechnicianDirectoryPage> discoverTechnicians({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize = 20,
    String? cursor,
  }) async {
    final request = <String, dynamic>{};
    if (serviceId != null) request['serviceId'] = serviceId;
    if (technicianIds != null) request['technicianIds'] = technicianIds;
    if (latitude != null) request['latitude'] = latitude;
    if (longitude != null) request['longitude'] = longitude;
    request['pageSize'] = pageSize;
    if (cursor != null) request['cursor'] = cursor;

    final response = await _apiClient.post(
      '/api/technicians/discover',
      request,
    );
    return TechnicianDirectoryPage.fromMap(response);
  }

  Future<AssignedTechnicianProfile> getAssignedTechnicianProfile({
    required String technicianId,
    String? bookingId,
    String? emergencyRequestId,
  }) async {
    if ((bookingId == null) == (emergencyRequestId == null)) {
      throw ArgumentError(
        'Provide exactly one booking ID or emergency request ID.',
      );
    }
    final request = <String, dynamic>{'technicianId': technicianId};
    if (bookingId != null) request['bookingId'] = bookingId;
    if (emergencyRequestId != null) {
      request['emergencyRequestId'] = emergencyRequestId;
    }
    final response = await _apiClient.post(
      '/api/technicians/assigned-profile',
      request,
    );
    if (response['technician'] is! Map) {
      throw StateError('The assigned technician response is invalid.');
    }

    final profile = AssignedTechnicianProfile.fromMap(
      Map<String, dynamic>.from(response['technician'] as Map),
    );
    if (profile.technicianId != technicianId) {
      throw StateError(
        'The assigned technician response does not match the request.',
      );
    }
    return profile;
  }
}
