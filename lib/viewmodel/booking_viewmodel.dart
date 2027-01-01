import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../model/booking_model.dart';
import '../model/booking_payment_summary.dart';
import '../model/scheduling_conflict_model.dart';
import '../model/service_problem_model.dart';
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

  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return bookingRepository.watchSchedulingConflicts(
      bookingId,
      participantId: participantId,
      isTechnician: isTechnician,
    );
  }

  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) {
    return bookingRepository.watchAssignedBookings(technicianId);
  }

  Future<BookingModel?> getBookingById(String bookingId) {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    return bookingRepository.getBookingById(bookingId);
  }

  Future<BookingPaymentSummary?> getBookingPaymentSummary(String bookingId) {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    return bookingRepository.getBookingPaymentSummary(bookingId);
  }

  Future<List<ServiceProblem>> getServiceProblems(String serviceId) =>
      bookingRepository.getServiceProblems(serviceId);

  Future<LabourEstimate?> getLabourEstimate(ServiceProblem problem) =>
      bookingRepository.getLabourEstimate(problem);

  Future<bool> submitLabourQuotation({
    required String bookingId,
    required double priceNpr,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.submitLabourQuotation(
        bookingId: bookingId,
        priceNpr: priceNpr,
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> respondToLabourQuotation({
    required String bookingId,
    required bool approve,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.respondToLabourQuotation(
        bookingId: bookingId,
        approve: approve,
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Stream<List<BookingModel>> watchBookingOffers(String technicianId) {
    return bookingRepository.watchBookingOffers(technicianId);
  }

  Future<String?> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      final result = await bookingRepository.dispatchBooking(
        bookingId,
        releasePreferredTechnicianFallback: releasePreferredTechnicianFallback,
      );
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

  Future<bool> acceptBookingOffer(
    String bookingId, {
    double? expectedEstimateNpr,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      final result = await bookingRepository.acceptBookingOffer(
        bookingId,
        expectedEstimateNpr: expectedEstimateNpr,
      );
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

  Future<bool> declineBookingOffer(String bookingId) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      final result = await bookingRepository.declineBookingOffer(bookingId);
      return result['status'] == 'declined';
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      debugPrint('DECLINE BOOKING OFFER VM ERROR: $error');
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

  Future<Map<String, dynamic>?> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  }) async {
    errorMessage = null;
    try {
      return await bookingRepository.checkBookingAvailability(
        serviceId: serviceId,
        latitude: latitude,
        longitude: longitude,
        appointmentDate: appointmentDate,
        appointmentTimes: appointmentTimes,
        preferredTechnicianId: preferredTechnicianId,
      );
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString();
      debugPrint('CHECK BOOKING AVAILABILITY VM ERROR: $error');
      return null;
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
    String status, {
    List<String>? completionPhotos,
  }) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    if (!{'accepted', 'in_progress', 'completed'}.contains(status)) {
      errorMessage = 'Choose a valid assigned-job action.';
      notifyListeners();
      return false;
    }

    isLoading = true;
    notifyListeners();

    try {
      await bookingRepository.updateAssignedBookingStatus(
        bookingId,
        status,
        completionPhotos: completionPhotos,
      );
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

  Future<bool> confirmBookingCompletion(String bookingId) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.confirmBookingCompletion(bookingId);
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString().replaceAll('Exception: ', '');
      debugPrint('CONFIRM BOOKING COMPLETION VM ERROR: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  }) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    if (reason.trim().length < 10 || reason.trim().length > 1000) {
      errorMessage = 'Describe the problem in 10 to 1,000 characters.';
      notifyListeners();
      return false;
    }
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.disputeBookingCompletion(
        bookingId: bookingId,
        reason: reason.trim(),
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString().replaceAll('Exception: ', '');
      debugPrint('DISPUTE BOOKING COMPLETION VM ERROR: $error');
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
    DateTime? proposedDate,
    String? proposedTime,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.reportSchedulingConflict(
        bookingId: bookingId,
        technicianId: technicianId,
        reason: reason,
        proposedDate: proposedDate,
        proposedTime: proposedTime,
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

  Future<bool> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  }) async {
    errorMessage = null;
    if (bookingId.trim().isEmpty) {
      errorMessage = 'A booking ID is required.';
      notifyListeners();
      return false;
    }
    isLoading = true;
    notifyListeners();
    try {
      await bookingRepository.respondToSchedulingProposal(
        bookingId: bookingId,
        accept: accept,
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString().replaceAll('Exception: ', '');
      debugPrint('RESPOND TO SCHEDULING PROPOSAL VM ERROR: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> raiseTechnicianJobDispute({
    required String bookingId,
    required String technicianId,
    required String category,
    required String description,
    List<String>? photoUrls,
  }) async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();

    try {
      await bookingRepository.raiseTechnicianJobDispute(
        bookingId: bookingId,
        technicianId: technicianId,
        category: category,
        description: description,
        photoUrls: photoUrls,
      );
      return true;
    } catch (error) {
      errorMessage = error is FixioApiException
          ? error.message
          : error.toString().replaceAll('Exception: ', '');
      debugPrint('RAISE TECHNICIAN DISPUTE VM ERROR: $error');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
