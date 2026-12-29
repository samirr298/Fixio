import '../model/emergency_request_model.dart';
import '../model/emergency_technician_location.dart';
import '../services/emergency_firestore_service.dart';
import 'emergency_repository.dart';

class EmergencyRepositoryImpl
    implements
        EmergencyRepository,
        EmergencyPricingRepository,
        EmergencyPriceConfirmationRepository {
  final EmergencyFirestoreService _firestoreService;

  EmergencyRepositoryImpl(this._firestoreService);

  @override
  Future<Map<String, dynamic>> quoteEmergencyPrice({
    required String category,
    required double latitude,
    required double longitude,
  }) {
    return _firestoreService.quoteEmergencyPrice(
      category: category,
      latitude: latitude,
      longitude: longitude,
    );
  }

  @override
  Future<String> createEmergencyRequest(EmergencyRequestModel request) {
    return _firestoreService.createEmergencyRequest(request);
  }

  @override
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) {
    return _firestoreService.watchCustomerEmergencyRequests(customerId);
  }

  @override
  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  ) {
    return _firestoreService.watchCustomerEmergencyRequest(requestId);
  }

  @override
  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  ) {
    return _firestoreService.watchTechnicianEmergencyRequests(technicianId);
  }

  @override
  Stream<EmergencyTechnicianLocation?> watchEmergencyTechnicianLocation(
    String requestId,
  ) {
    return _firestoreService.watchEmergencyTechnicianLocation(requestId);
  }

  @override
  Future<String> retryEmergencyDispatch(String requestId) {
    return _firestoreService.retryEmergencyDispatch(requestId);
  }

  @override
  Future<String> respondToEmergencyPriceConfirmation({
    required String requestId,
    required String decision,
  }) {
    return _firestoreService.respondToEmergencyPriceConfirmation(
      requestId: requestId,
      decision: decision,
    );
  }

  @override
  Future<void> updateEmergencyStatus(String requestId, String status) {
    return _firestoreService.updateEmergencyStatus(requestId, status);
  }

  @override
  Future<void> updateEmergencyJobStatus(String requestId, String status) {
    return _firestoreService.updateEmergencyJobStatus(requestId, status);
  }

  @override
  Future<void> declineEmergencyAssignment(String requestId) {
    return _firestoreService.declineEmergencyAssignment(requestId);
  }

  @override
  Future<void> updateEmergencyTechnicianLocation(
    String requestId,
    double latitude,
    double longitude,
  ) {
    return _firestoreService.updateEmergencyTechnicianLocation(
      requestId,
      latitude,
      longitude,
    );
  }

  @override
  Future<void> stopEmergencyTechnicianLocationSharing(String requestId) {
    return _firestoreService.stopEmergencyTechnicianLocationSharing(requestId);
  }

  @override
  Future<void> escalateEmergencyRequest({
    required String requestId,
    required String reason,
    required String resolution,
    String? notes,
  }) {
    return _firestoreService.escalateEmergencyRequest(
      requestId: requestId,
      reason: reason,
      resolution: resolution,
      notes: notes,
    );
  }

  @override
  Future<void> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  }) {
    return _firestoreService.submitEmergencyRating(
      requestId: requestId,
      technicianId: technicianId,
      stars: stars,
      compliments: compliments,
      reviewText: reviewText,
      tipAmount: tipAmount,
    );
  }

  @override
  Future<Map<String, dynamic>?> getEmergencyReview(String requestId) {
    return _firestoreService.getEmergencyReview(requestId);
  }
}
