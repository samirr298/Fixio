import '../model/additional_charge_model.dart';

abstract class AdditionalChargeRepository {
  Future<void> createAdditionalChargeRequest(AdditionalChargeModel request);
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  });
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
    String emergencyRequestId, {
    required String participantId,
    required bool isTechnician,
  });
  Stream<List<AdditionalChargeModel>> watchChargesForCustomer(
    String customerId,
  );
  Future<void> respondToChargeRequest({
    required String requestId,
    required String status,
    required String customerId,
  });
  Future<void> cancelChargeRequest({
    required String requestId,
    required String technicianId,
  });
}
