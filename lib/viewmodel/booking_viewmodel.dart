import 'package:flutter/material.dart';
import '../model/booking_model.dart';
import '../repository/booking_repository.dart';

class BookingViewModel extends ChangeNotifier {
  final BookingRepository bookingRepository;

  BookingViewModel({required this.bookingRepository});

  bool isLoading = false;
  String? errorMessage;

  Future<bool> createBooking(BookingModel booking) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await bookingRepository.createBooking(booking);
      return true;
    } catch (e) {
      errorMessage = 'Failed to create booking: ${e.toString()}';
      debugPrint('CREATE BOOKING VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateBookingStatus(String bookingId, String status) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await bookingRepository.updateBooking(bookingId, {'status': status});
      return true;
    } catch (e) {
      errorMessage = 'Failed to update booking: ${e.toString()}';
      debugPrint('UPDATE BOOKING VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
