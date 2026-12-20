import '../model/technician_model.dart';
import '../services/technician_firestore_service.dart';
import 'technician_repository.dart';

class TechnicianRepositoryImpl implements TechnicianRepository {
  final TechnicianFirestoreService _firestoreService;

  TechnicianRepositoryImpl(this._firestoreService);

  @override
  Future<void> saveTechnicianProfile(Technician technician) {
    return _firestoreService.saveTechnicianProfile(technician);
  }

  @override
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  }) {
    return _firestoreService.saveWorkingHours(
      uid: uid,
      workingHours: workingHours,
      isAvailable: isAvailable,
    );
  }

  @override
  Future<Technician?> getTechnicianById(String uid) {
    return _firestoreService.getTechnicianById(uid);
  }

  @override
  Stream<Technician?> watchTechnicianProfile(String uid) {
    return _firestoreService.watchTechnicianProfile(uid);
  }

  @override
  Future<List<Technician>> getTechnicians() {
    return _firestoreService.getTechnicians();
  }

  @override
  Future<List<Technician>> getTechniciansByService(String serviceId) {
    return _firestoreService.getTechniciansByService(serviceId);
  }

  @override
  Future<void> updateTechnicianProfile(String uid, Map<String, dynamic> data) {
    return _firestoreService.updateTechnicianProfile(uid, data);
  }

  @override
  Future<void> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  }) {
    return _firestoreService.updateServiceCoverage(
      uid: uid,
      latitude: latitude,
      longitude: longitude,
      location: location,
      serviceRadiusKm: serviceRadiusKm,
    );
  }
}
