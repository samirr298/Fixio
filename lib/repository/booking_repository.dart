import '../model/booking_model.dart';
import '../model/scheduling_conflict_model.dart';

abstract class BookingRepository {
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId);
  Stream<List<BookingModel>> watchBookingOffers(String technicianId);
  Stream<List<BookingModel>> watchCustomerBookings(String customerId);
  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  });
  Future<BookingModel?> getBookingById(String bookingId);
  Future<bool> createBooking(BookingModel booking);
  Future<Map<String, dynamic>> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  });
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]);
  Future<void> cancelBooking(String bookingId, String reason);
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data);
  Future<void> updateAssignedBookingStatus(String bookingId, String status);
  Future<void> confirmBookingCompletion(String bookingId);
  Future<void> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  });
  Future<Map<String, dynamic>> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  });
  Future<Map<String, dynamic>> acceptBookingOffer(
    String bookingId, {
    double? expectedEstimateNpr,
  });
  Future<Map<String, dynamic>> declineBookingOffer(String bookingId);
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
    DateTime? proposedDate,
    String? proposedTime,
  });
  Future<void> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  });
}
