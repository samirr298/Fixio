import 'package:flutter/material.dart';

import '../model/emergency_request_model.dart';
import '../model/emergency_technician_location.dart';
import '../repository/emergency_repository.dart';
import '../services/fixio_api_client.dart';

class EmergencyViewModel extends ChangeNotifier {
  final EmergencyRepository emergencyRepository;

  EmergencyViewModel({required this.emergencyRepository});

  bool isLoading = false;
  bool isCreatingEmergencyRequest = false;
  bool isRetryingDispatch = false;
  bool isRespondingToPriceConfirmation = false;
  bool isUpdatingEmergencyJobStatus = false;
  bool isUpdatingEmergencyLocation = false;
  bool isStoppingEmergencyLocation = false;
  String? errorMessage;

  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) {
    return emergencyRepository.watchCustomerEmergencyRequests(customerId);
  }

  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  ) {
    return emergencyRepository.watchCustomerEmergencyRequest(requestId);
  }

  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  ) {
    return emergencyRepository.watchTechnicianEmergencyRequests(technicianId);
  }

  Stream<EmergencyTechnicianLocation?> watchEmergencyTechnicianLocation(
    String requestId,
  ) {
    return emergencyRepository.watchEmergencyTechnicianLocation(requestId);
  }

  Future<Map<String, dynamic>?> quoteEmergencyPrice({
    required String category,
    required double latitude,
    required double longitude,
  }) async {
    errorMessage = null;
    try {
      final repository = emergencyRepository;
      if (repository is! EmergencyPricingRepository) {
        throw StateError('Emergency pricing quotes are unavailable.');
      }
      final pricingRepository = repository as EmergencyPricingRepository;
      return await pricingRepository.quoteEmergencyPrice(
        category: category,
        latitude: latitude,
        longitude: longitude,
      );
    } catch (error) {
      errorMessage = 'Unable to estimate emergency pricing: $error';
      debugPrint('EMERGENCY PRICE QUOTE ERROR: $error');
      return null;
    }
  }

  Future<bool> updateEmergencyJobStatus(String requestId, String status) async {
    if (isUpdatingEmergencyJobStatus) return false;
    isUpdatingEmergencyJobStatus = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.updateEmergencyJobStatus(requestId, status);
      return true;
    } catch (e) {
      errorMessage = 'Unable to update emergency job status: $e';
      debugPrint('UPDATE EMERGENCY JOB STATUS ERROR: $e');
      return false;
    } finally {
      isUpdatingEmergencyJobStatus = false;
      notifyListeners();
    }
  }

  Future<bool> updateEmergencyTechnicianLocation(
    String requestId,
    double latitude,
    double longitude,
  ) async {
    if (isUpdatingEmergencyLocation) return false;
    isUpdatingEmergencyLocation = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.updateEmergencyTechnicianLocation(
        requestId,
        latitude,
        longitude,
      );
      return true;
    } catch (e) {
      errorMessage = 'Unable to share technician location: $e';
      debugPrint('UPDATE EMERGENCY LOCATION ERROR: $e');
      return false;
    } finally {
      isUpdatingEmergencyLocation = false;
      notifyListeners();
    }
  }

  Future<bool> declineEmergencyAssignment(String requestId) async {
    if (isUpdatingEmergencyJobStatus) return false;
    isUpdatingEmergencyJobStatus = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.declineEmergencyAssignment(requestId);
      return true;
    } catch (error) {
      errorMessage = 'Unable to decline emergency request: $error';
      debugPrint('DECLINE EMERGENCY ASSIGNMENT ERROR: $error');
      return false;
    } finally {
      isUpdatingEmergencyJobStatus = false;
      notifyListeners();
    }
  }

  Future<bool> stopEmergencyTechnicianLocationSharing(String requestId) async {
    if (isStoppingEmergencyLocation) return false;
    isStoppingEmergencyLocation = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.stopEmergencyTechnicianLocationSharing(
        requestId,
      );
      return true;
    } catch (e) {
      errorMessage = 'Unable to stop technician location sharing: $e';
      debugPrint('STOP EMERGENCY LOCATION ERROR: $e');
      return false;
    } finally {
      isStoppingEmergencyLocation = false;
      notifyListeners();
    }
  }

  Future<bool> retryEmergencyDispatch(String requestId) async {
    if (isRetryingDispatch) return false;

    isRetryingDispatch = true;
    errorMessage = null;
    notifyListeners();
    try {
      final status = await emergencyRepository.retryEmergencyDispatch(
        requestId,
      );
      if (status == 'assigned') return true;

      errorMessage = switch (status) {
        'no_eligible_technician' => 'No technician currently meets the approval, availability, service, and coverage requirements. Your request is saved; try again later.',
        'unsupported_category' =>
          'This emergency category is not supported for technician dispatch.',
        'invalid_request' =>
          'The emergency request is missing a valid location or customer ID.',
        _ => 'Dispatch did not assign a technician (status: $status).',
      };
      return false;
    } catch (e) {
      errorMessage = 'Unable to retry technician dispatch: ${e.toString()}';
      debugPrint('RETRY EMERGENCY DISPATCH ERROR: $e');
      return false;
    } finally {
      isRetryingDispatch = false;
      notifyListeners();
    }
  }

  Future<String?> respondToEmergencyPriceConfirmation({
    required String requestId,
    required String decision,
  }) async {
    if (isRespondingToPriceConfirmation) return null;
    isRespondingToPriceConfirmation = true;
    errorMessage = null;
    notifyListeners();
    try {
      final repository = emergencyRepository;
      if (repository is! EmergencyPriceConfirmationRepository) {
        throw StateError('Emergency price confirmation is unavailable.');
      }
      final confirmationRepository =
          repository as EmergencyPriceConfirmationRepository;
      return await confirmationRepository.respondToEmergencyPriceConfirmation(
        requestId: requestId,
        decision: decision,
      );
    } catch (error) {
      errorMessage = 'Unable to update emergency price decision: $error';
      debugPrint('EMERGENCY PRICE CONFIRMATION ERROR: $error');
      return null;
    } finally {
      isRespondingToPriceConfirmation = false;
      notifyListeners();
    }
  }

  Future<String?> createEmergencyRequest(EmergencyRequestModel request) async {
    if (isCreatingEmergencyRequest) {
      return null;
    }

    isCreatingEmergencyRequest = true;
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final requestId = await emergencyRepository.createEmergencyRequest(
        request,
      );
      errorMessage = requestId == request.id ? null : 'A matching pending SOS already exists. Opening it instead of creating a duplicate.';
      return requestId;
    } catch (e) {
      if (e is EmergencyDispatchException) {
        errorMessage = e.message;
        debugPrint(
          'CREATE EMERGENCY DISPATCH ERROR: ${e.status} (${e.requestId})',
        );
        return e.requestId;
      }
      errorMessage = 'Failed to submit emergency request: ${e.toString()}';
      debugPrint('CREATE EMERGENCY VM ERROR: $e');
      return null;
    } finally {
      isCreatingEmergencyRequest = false;
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateEmergencyStatus(String requestId, String status) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await emergencyRepository.updateEmergencyStatus(requestId, status);
      return true;
    } catch (e) {
      final apiCode = e is FixioApiException ? e.code : null;
      if (apiCode == 'unauthenticated') {
        errorMessage =
            'Unable to cancel: your session is unavailable. Sign in again.';
      } else if (apiCode == 'permission-denied') {
        errorMessage =
            'Unable to cancel: you are not authorized for this request.';
      } else if (apiCode == 'failed-precondition') {
        errorMessage =
            'Unable to cancel: this request is already completed or cancelled.';
      } else if (apiCode == 'network_error' ||
          apiCode == 'timeout' ||
          apiCode == 'service_unavailable') {
        errorMessage = 'Unable to reach the emergency service. Check your connection and try again.';
      } else {
        errorMessage = 'Unable to cancel emergency: ${e.toString()}';
      }
      debugPrint('UPDATE EMERGENCY VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> escalateEmergencyRequest({
    required String requestId,
    required String reason,
    required String resolution,
    String? notes,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.escalateEmergencyRequest(
        requestId: requestId,
        reason: reason,
        resolution: resolution,
        notes: notes,
      );
      return true;
    } catch (e) {
      errorMessage = 'Unable to submit escalation: $e';
      debugPrint('ESCALATE EMERGENCY VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await emergencyRepository.submitEmergencyRating(
        requestId: requestId,
        technicianId: technicianId,
        stars: stars,
        compliments: compliments,
        reviewText: reviewText,
        tipAmount: tipAmount,
      );
      return true;
    } catch (e) {
      errorMessage = 'Unable to submit rating: $e';
      debugPrint('SUBMIT EMERGENCY RATING VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> getEmergencyReview(String requestId) {
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    return emergencyRepository.getEmergencyReview(requestId);
  }
}
