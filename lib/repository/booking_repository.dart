import '../model/booking_model.dart';

abstract class BookingRepository {
  Stream<List<BookingModel>> watchPendingBookings();
  Future<void> createBooking(BookingModel booking);
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data);
}
