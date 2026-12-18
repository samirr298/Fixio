import '../model/technician_model.dart';

abstract class TechnicianRepository {
  Future<void> saveTechnicianProfile(Technician technician);
  Future<Technician?> getTechnicianById(String uid);
  Stream<Technician?> watchTechnicianProfile(String uid);
  Future<List<Technician>> getTechnicians();
  Future<List<Technician>> getTechniciansByService(String serviceId);
  Future<void> updateTechnicianProfile(String uid, Map<String, dynamic> data);
}
