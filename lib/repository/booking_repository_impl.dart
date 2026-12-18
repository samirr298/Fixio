import '../model/booking_model.dart';
import '../services/booking_firestore_service.dart';
import 'booking_repository.dart';

class BookingRepositoryImpl implements BookingRepository {
  final BookingFirestoreService _firestoreService;

  BookingRepositoryImpl(this._firestoreService);

  @override
  Stream<List<BookingModel>> watchPendingBookings() {
    return _firestoreService.watchPendingBookings();
  }

  @override
  Future<void> createBooking(BookingModel booking) {
    return _firestoreService.createBooking(booking);
  }

  @override
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data) {
    return _firestoreService.updateBooking(bookingId, data);
  }
}
