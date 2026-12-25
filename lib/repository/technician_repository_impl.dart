import '../model/technician_model.dart';
import '../model/technician_directory_profile.dart';
import '../services/technician_profile_functions_service.dart';
import '../services/technician_firestore_service.dart';
import 'technician_repository.dart';

class TechnicianRepositoryImpl implements TechnicianRepository {
  final TechnicianFirestoreService _firestoreService;
  final TechnicianProfileFunctionsService _profileFunctionsService;

  TechnicianRepositoryImpl(
    this._firestoreService, {
    TechnicianProfileFunctionsService? profileFunctionsService,
  }) : _profileFunctionsService =
           profileFunctionsService ?? TechnicianProfileFunctionsService();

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
  Future<TechnicianDirectoryPage> discoverTechnicians({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize = 20,
    String? cursor,
  }) {
    return _profileFunctionsService.discoverTechnicians(
      serviceId: serviceId,
      technicianIds: technicianIds,
      latitude: latitude,
      longitude: longitude,
      pageSize: pageSize,
      cursor: cursor,
    );
  }

  @override
  Future<AssignedTechnicianProfile> getAssignedTechnicianProfile({
    required String technicianId,
    String? bookingId,
    String? emergencyRequestId,
  }) {
    return _profileFunctionsService.getAssignedTechnicianProfile(
      technicianId: technicianId,
      bookingId: bookingId,
      emergencyRequestId: emergencyRequestId,
    );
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

  @override
  Future<void> saveServicePricing({
    required String uid,
    required double hourlyRate,
    required double calloutFee,
    required Map<String, double> serviceRates,
  }) {
    return _firestoreService.saveServicePricing(
      uid: uid,
      hourlyRate: hourlyRate,
      calloutFee: calloutFee,
      serviceRates: serviceRates,
    );
  }
}
