import '../model/emergency_request_model.dart';
import '../model/emergency_technician_location.dart';

abstract class EmergencyRepository {
  Future<String> createEmergencyRequest(EmergencyRequestModel request);
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  );
  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  );
  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  );
  Stream<EmergencyTechnicianLocation?> watchEmergencyTechnicianLocation(
    String requestId,
  );
  Future<String> retryEmergencyDispatch(String requestId);
  Future<void> updateEmergencyStatus(String requestId, String status);
  Future<void> updateEmergencyJobStatus(String requestId, String status);
  Future<void> declineEmergencyAssignment(String requestId);
  Future<void> updateEmergencyTechnicianLocation(
    String requestId,
    double latitude,
    double longitude,
  );
  Future<void> stopEmergencyTechnicianLocationSharing(String requestId);
  Future<void> escalateEmergencyRequest({
    required String requestId,
    required String reason,
    required String resolution,
    String? notes,
  });
  Future<void> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  });
  Future<Map<String, dynamic>?> getEmergencyReview(String requestId);
}

abstract interface class EmergencyPricingRepository {
  Future<Map<String, dynamic>> quoteEmergencyPrice({
    required String category,
    required double latitude,
    required double longitude,
  });
}

abstract interface class EmergencyPriceConfirmationRepository {
  Future<String> respondToEmergencyPriceConfirmation({
    required String requestId,
    required String decision,
  });
}
