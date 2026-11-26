import 'package:flutter/material.dart';

import '../model/emergency_request_model.dart';
import '../repository/emergency_repository.dart';

class EmergencyViewModel extends ChangeNotifier {
  final EmergencyRepository emergencyRepository;

  EmergencyViewModel({required this.emergencyRepository});

  bool isLoading = false;
  bool isCreatingEmergencyRequest = false;
  String? errorMessage;

  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) {
    return emergencyRepository.watchCustomerEmergencyRequests(customerId);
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
      errorMessage = null;
      return requestId;
    } catch (e) {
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
      errorMessage = 'Failed to update emergency request: ${e.toString()}';
      debugPrint('UPDATE EMERGENCY VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
