import '../model/technician_model.dart';

abstract class TechnicianRepository {
  Future<void> saveTechnicianProfile(Technician technician);
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  });
  Future<Technician?> getTechnicianById(String uid);
  Stream<Technician?> watchTechnicianProfile(String uid);
  Future<List<Technician>> getTechnicians();
  Future<List<Technician>> getTechniciansByService(String serviceId);
  Future<void> updateTechnicianProfile(String uid, Map<String, dynamic> data);
  Future<void> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  });
}
