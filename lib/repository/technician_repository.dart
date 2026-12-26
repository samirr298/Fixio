import '../model/technician_model.dart';
import '../model/technician_directory_profile.dart';

abstract class TechnicianRepository {
  Future<void> saveTechnicianProfile(Technician technician);
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  });
  Future<Technician?> getTechnicianById(String uid);
  Stream<Technician?> watchTechnicianProfile(String uid);
  Future<TechnicianDirectoryPage> discoverTechnicians({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize = 20,
    String? cursor,
  });
  Future<AssignedTechnicianProfile> getAssignedTechnicianProfile({
    required String technicianId,
    String? bookingId,
    String? emergencyRequestId,
  });
  Future<void> updateTechnicianProfile(String uid, Map<String, dynamic> data);
  Future<void> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  });
  Future<void> saveServicePricing({
    required String uid,
    required double hourlyRate,
    required double calloutFee,
    required Map<String, double> serviceRates,
  });
}
