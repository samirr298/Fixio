import '../model/emergency_request_model.dart';
import '../services/emergency_firestore_service.dart';
import 'emergency_repository.dart';

class EmergencyRepositoryImpl implements EmergencyRepository {
  final EmergencyFirestoreService _firestoreService;

  EmergencyRepositoryImpl(this._firestoreService);

  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) {
    return _firestoreService.createEmergencyRequest(request);
  }

  @override
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(String customerId) {
    return _firestoreService.watchCustomerEmergencyRequests(customerId);
  }

  @override
  Future<void> updateEmergencyRequest(String requestId, Map<String, dynamic> data) {
    return _firestoreService.updateEmergencyRequest(requestId, data);
  }
}
