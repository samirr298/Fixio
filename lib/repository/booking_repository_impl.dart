import '../model/booking_model.dart';
import '../model/booking_payment_summary.dart';
import '../model/scheduling_conflict_model.dart';
import '../model/service_problem_model.dart';
import '../services/booking_firestore_service.dart';
import 'booking_repository.dart';

class BookingRepositoryImpl implements BookingRepository {
  final BookingFirestoreService _firestoreService;

  BookingRepositoryImpl(this._firestoreService);

  @override
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) {
    return _firestoreService.watchAssignedBookings(technicianId);
  }

  @override
  Stream<List<BookingModel>> watchBookingOffers(String technicianId) {
    return _firestoreService.watchBookingOffers(technicianId);
  }

  @override
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) {
    return _firestoreService.watchCustomerBookings(customerId);
  }

  @override
  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return _firestoreService.watchSchedulingConflicts(
      bookingId,
      participantId: participantId,
      isTechnician: isTechnician,
    );
  }

  @override
  Future<BookingModel?> getBookingById(String bookingId) {
    return _firestoreService.getBookingById(bookingId);
  }

  @override
  Future<BookingPaymentSummary?> getBookingPaymentSummary(String bookingId) {
    return _firestoreService.getBookingPaymentSummary(bookingId);
  }

  @override
  Future<List<ServiceProblem>> getServiceProblems(String serviceId) {
    return _firestoreService.getServiceProblems(serviceId);
  }

  @override
  Future<LabourEstimate?> getLabourEstimate(ServiceProblem problem) {
    return _firestoreService.getLabourEstimate(problem);
  }

  @override
  Future<bool> createBooking(BookingModel booking) {
    return _firestoreService.createBooking(booking);
  }

  @override
  Future<Map<String, dynamic>> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  }) {
    return _firestoreService.checkBookingAvailability(
      serviceId: serviceId,
      latitude: latitude,
      longitude: longitude,
      appointmentDate: appointmentDate,
      appointmentTimes: appointmentTimes,
      preferredTechnicianId: preferredTechnicianId,
    );
  }

  @override
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) {
    return _firestoreService.rescheduleBooking(
      bookingId,
      newDate,
      newTime,
      reason,
    );
  }

  @override
  Future<void> cancelBooking(String bookingId, String reason) {
    return _firestoreService.cancelBooking(bookingId, reason);
  }

  @override
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data) {
    return _firestoreService.updateBooking(bookingId, data);
  }

  @override
  Future<void> updateAssignedBookingStatus(
    String bookingId,
    String status, {
    List<String>? completionPhotos,
  }) {
    return _firestoreService.updateAssignedBookingStatus(
      bookingId,
      status,
      completionPhotos: completionPhotos,
    );
  }

  @override
  Future<void> confirmBookingCompletion(String bookingId) {
    return _firestoreService.confirmBookingCompletion(bookingId);
  }

  @override
  Future<void> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  }) {
    return _firestoreService.disputeBookingCompletion(
      bookingId: bookingId,
      reason: reason,
    );
  }

  @override
  Future<Map<String, dynamic>> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  }) {
    return _firestoreService.dispatchBooking(
      bookingId,
      releasePreferredTechnicianFallback: releasePreferredTechnicianFallback,
    );
  }

  @override
  Future<Map<String, dynamic>> acceptBookingOffer(
    String bookingId, {
    double? expectedEstimateNpr,
  }) {
    return _firestoreService.acceptBookingOffer(
      bookingId,
      expectedEstimateNpr: expectedEstimateNpr,
    );
  }

  @override
  Future<Map<String, dynamic>> declineBookingOffer(String bookingId) {
    return _firestoreService.declineBookingOffer(bookingId);
  }

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
    DateTime? proposedDate,
    String? proposedTime,
  }) {
    return _firestoreService.reportSchedulingConflict(
      bookingId: bookingId,
      technicianId: technicianId,
      reason: reason,
      proposedDate: proposedDate,
      proposedTime: proposedTime,
    );
  }

  @override
  Future<void> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  }) {
    return _firestoreService.respondToSchedulingProposal(
      bookingId: bookingId,
      accept: accept,
    );
  }

  @override
  Future<void> submitLabourQuotation({
    required String bookingId,
    required double priceNpr,
  }) {
    return _firestoreService.submitLabourQuotation(
      bookingId: bookingId,
      priceNpr: priceNpr,
    );
  }

  @override
  Future<void> respondToLabourQuotation({
    required String bookingId,
    required bool approve,
  }) {
    return _firestoreService.respondToLabourQuotation(
      bookingId: bookingId,
      approve: approve,
    );
  }

  @override
  Future<void> raiseTechnicianJobDispute({
    required String bookingId,
    required String technicianId,
    required String category,
    required String description,
    List<String>? photoUrls,
  }) {
    return _firestoreService.raiseTechnicianJobDispute(
      bookingId: bookingId,
      technicianId: technicianId,
      category: category,
      description: description,
      photoUrls: photoUrls,
    );
  }
}
