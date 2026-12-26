import '../model/additional_charge_model.dart';
import '../services/additional_charge_firestore_service.dart';
import 'additional_charge_repository.dart';

class AdditionalChargeRepositoryImpl implements AdditionalChargeRepository {
  final AdditionalChargeFirestoreService _service;

  AdditionalChargeRepositoryImpl(this._service);

  @override
  Future<void> createAdditionalChargeRequest(AdditionalChargeModel request) {
    return _service.createAdditionalChargeRequest(request);
  }

  @override
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return _service.watchChargesForBooking(
      bookingId,
      participantId: participantId,
      isTechnician: isTechnician,
    );
  }

  @override
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
    String emergencyRequestId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return _service.watchChargesForEmergency(
      emergencyRequestId,
      participantId: participantId,
      isTechnician: isTechnician,
    );
  }

  @override
  Stream<List<AdditionalChargeModel>> watchChargesForCustomer(
    String customerId,
  ) {
    return _service.watchChargesForCustomer(customerId);
  }

  @override
  Future<void> respondToChargeRequest({
    required String requestId,
    required String status,
    required String customerId,
  }) {
    return _service.respondToChargeRequest(
      requestId: requestId,
      status: status,
      customerId: customerId,
    );
  }

  @override
  Future<void> cancelChargeRequest({
    required String requestId,
    required String technicianId,
  }) {
    return _service.cancelChargeRequest(
      requestId: requestId,
      technicianId: technicianId,
    );
  }
}
