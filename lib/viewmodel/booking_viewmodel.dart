import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../model/booking_model.dart';
import '../repository/booking_repository.dart';
import '../services/fixio_api_client.dart';

class BookingViewModel extends ChangeNotifier {
  final BookingRepository bookingRepository;

  BookingViewModel({required this.bookingRepository});

  bool isLoading = false;
  String? errorMessage;

  Stream<List<BookingModel>> watchCustomerBookings(String customerId) {
    return bookingRepository.watchCustomerBookings(customerId);
  }

  Future<BookingModel?> getBookingById(String bookingId) {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    return bookingRepository.getBookingById(bookingId);
  }

  Stream<List<BookingModel>> watchBookingOffers(String technicianId) {
    return bookingRepository.watchBookingOffers(technicianId);
  }

  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) {
    return bookingRepository.watchAssignedBookings(technicianId);
  }

  Future<String?> dispatchBooking(String bookingId) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      final result = await bookingRepository.dispatchBooking(bookingId);
      return result['status'] is String ? result['status'] as String : null;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      debugPrint('DISPATCH BOOKING VM ERROR: $error');
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> acceptBookingOffer(String bookingId) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      final result = await bookingRepository.acceptBookingOffer(bookingId);
      return result['status'] == 'accepted';
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      debugPrint('ACCEPT BOOKING OFFER VM ERROR: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createBooking(BookingModel booking) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final success = await bookingRepository.createBooking(booking);
      if (!success) {
        errorMessage = 'Booking was not saved.';
      }
      return success;
    } catch (e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        errorMessage =
            'Firebase denied this booking. The latest Fixio Firestore rules '
            'must be deployed by the project administrator. Your booking was '
            'not saved.';
      } else {
        final errorStr = e.toString().replaceAll('Exception: ', '');
        errorMessage = 'Failed to create booking: $errorStr';
      }
      debugPrint('CREATE BOOKING VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    if (newTime.trim().isEmpty) {
      errorMessage = 'Choose a new appointment time.';
      notifyListeners();
      return false;
    }
    if (reason != null && reason.trim().isEmpty) {
      errorMessage = 'Enter a rescheduling reason.';
      notifyListeners();
      return false;
    }
    final selectedDay = DateTime(newDate.year, newDate.month, newDate.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (selectedDay.isBefore(today)) {
      errorMessage = 'Choose a date that is today or later.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    notifyListeners();

    try {
      final success = await bookingRepository.rescheduleBooking(
        bookingId,
        newDate,
        newTime,
        reason,
      );
      if (!success) {
        errorMessage = 'Booking could not be rescheduled.';
      }
      return success;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to reschedule booking: $errorStr';
      debugPrint('RESCHEDULE BOOKING VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> cancelBooking(String bookingId, String reason) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    if (reason.trim().isEmpty) {
      errorMessage = 'Select or enter a cancellation reason.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    notifyListeners();

    try {
      await bookingRepository.cancelBooking(bookingId, reason);
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to cancel booking: $errorStr';
      debugPrint('CANCEL BOOKING VM ERROR: $e');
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

  Future<bool> updateAssignedBookingStatus(
    String bookingId,
    String status,
  ) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    if (status != 'accepted' && status != 'completed') {
      errorMessage = 'Choose a valid assigned-job action.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    notifyListeners();

    try {
      await bookingRepository.updateAssignedBookingStatus(bookingId, status);
      return true;
    } catch (e) {
      errorMessage = 'Failed to update assigned booking: $e';
      debugPrint('UPDATE ASSIGNED BOOKING STATUS VM ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.reportSchedulingConflict(
        bookingId: bookingId,
        technicianId: technicianId,
        reason: reason,
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString().replaceAll('Exception: ', '');
      debugPrint('REPORT SCHEDULING CONFLICT VM ERROR: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
