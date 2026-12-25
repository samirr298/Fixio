import '../model/booking_model.dart';

abstract class BookingRepository {
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId);
  Stream<List<BookingModel>> watchBookingOffers(String technicianId);
  Stream<List<BookingModel>> watchCustomerBookings(String customerId);
  Future<BookingModel?> getBookingById(String bookingId);
  Future<bool> createBooking(BookingModel booking);
  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]);
  Future<void> cancelBooking(String bookingId, String reason);
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data);
  Future<void> updateAssignedBookingStatus(String bookingId, String status);
  Future<Map<String, dynamic>> dispatchBooking(String bookingId);
  Future<Map<String, dynamic>> acceptBookingOffer(String bookingId);
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
  });
}
