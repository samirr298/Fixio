import '../model/emergency_request_model.dart';

abstract class EmergencyRepository {
  Future<String> createEmergencyRequest(EmergencyRequestModel request);
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  );
  Future<void> updateEmergencyStatus(String requestId, String status);
}
