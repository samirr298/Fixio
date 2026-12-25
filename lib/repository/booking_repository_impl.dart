import '../model/booking_model.dart';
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
  Future<BookingModel?> getBookingById(String bookingId) {
    return _firestoreService.getBookingById(bookingId);
  }

  @override
  Future<bool> createBooking(BookingModel booking) {
    return _firestoreService.createBooking(booking);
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
  Future<void> updateAssignedBookingStatus(String bookingId, String status) {
    return _firestoreService.updateAssignedBookingStatus(bookingId, status);
  }

  @override
  Future<Map<String, dynamic>> dispatchBooking(String bookingId) {
    return _firestoreService.dispatchBooking(bookingId);
  }

  @override
  Future<Map<String, dynamic>> acceptBookingOffer(String bookingId) {
    return _firestoreService.acceptBookingOffer(bookingId);
  }

  @override
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
  }) {
    return _firestoreService.reportSchedulingConflict(
      bookingId: bookingId,
      technicianId: technicianId,
      reason: reason,
    );
  }
}
