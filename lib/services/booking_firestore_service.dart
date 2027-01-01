import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/booking_model.dart';
import '../model/booking_payment_summary.dart';
import '../model/scheduling_conflict_model.dart';
import '../model/service_problem_model.dart';
import '../utils/service_id_helper.dart';
import 'fixio_api_client.dart';
import 'service_problem_firestore_service.dart';

String _bookingDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class BookingFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;
  final FixioApiClient _apiClient;
  final ServiceProblemFirestoreService _problemService;

  BookingFirestoreService({
    FirebaseFirestore? firestore,
    FixioApiClient? apiClient,
    String? Function()? currentUserId,
    ServiceProblemFirestoreService? problemService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _apiClient = apiClient ?? FixioApiClient(),
       _problemService =
           problemService ??
           ServiceProblemFirestoreService(firestore: firestore),
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  void _requireAuthenticatedCustomer(String customerId) {
    if (customerId.trim().isEmpty || _currentUserId() != customerId) {
      throw StateError('Booking access requires the authenticated customer.');
    }
  }

  void _validateRescheduleInput(
    String bookingId,
    DateTime newDate,
    String newTime,
  ) {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    if (newTime.trim().isEmpty) {
      throw ArgumentError('A new appointment time is required.');
    }
    final selectedDay = DateTime(newDate.year, newDate.month, newDate.day);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (selectedDay.isBefore(todayDate)) {
      throw ArgumentError('The new appointment date cannot be in the past.');
    }
  }

  // Stream only bookings assigned to the authenticated technician.
  Stream<List<BookingModel>> watchAssignedBookings(String technicianId) {
    final uid = _currentUserId();
    if (uid == null || uid.trim().isEmpty || uid != technicianId) {
      return Stream.error(StateError('Technician authentication is required.'));
    }

    return _firestore
        .collection('technicians')
        .doc(uid)
        .snapshots()
        .asyncExpand((technicianSnapshot) {
          final technician = technicianSnapshot.data();
          if (!technicianSnapshot.exists ||
              (technician?['verificationStatus'] != 'approved' &&
                  technician?['isVerified'] != true)) {
            return Stream.error(
              StateError('Only approved technicians can view assigned jobs.'),
            );
          }
          return _firestore
              .collection('bookings')
              .where('assignedTechnicianId', isEqualTo: uid)
              .snapshots()
              .map(
                (snapshot) => snapshot.docs
                    .map((doc) => BookingModel.fromMap(doc.id, doc.data()))
                    .toList(),
              );
        });
  }

  // Stream bookings belonging to a specific authenticated customer (US-13)
  Stream<List<BookingModel>> watchCustomerBookings(String customerId) {
    _requireAuthenticatedCustomer(customerId);
    return _firestore
        .collection('bookings')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return BookingModel.fromMap(doc.id, doc.data());
          }).toList();
        });
  }

  Stream<List<SchedulingConflictModel>> watchSchedulingConflicts(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) {
    final uid = _currentUserId();
    if (bookingId.trim().isEmpty ||
        uid == null ||
        uid.trim().isEmpty ||
        uid != participantId) {
      return Stream.error(
        StateError('Authenticated booking participant access is required.'),
      );
    }
    return _firestore
        .collection('scheduling_conflicts')
        .where(isTechnician ? 'technicianId' : 'customerId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final conflicts = snapshot.docs
              .map(
                (document) => SchedulingConflictModel.fromMap(
                  document.id,
                  document.data(),
                ),
              )
              .where((conflict) => conflict.bookingId == bookingId)
              .toList(growable: false);
          conflicts.sort(
            (left, right) => (right.createdAt ?? DateTime(0)).compareTo(
              left.createdAt ?? DateTime(0),
            ),
          );
          return conflicts;
        });
  }

  Stream<List<BookingModel>> watchBookingOffers(String technicianId) {
    final uid = _currentUserId();
    if (uid == null || uid.trim().isEmpty || uid != technicianId) {
      return Stream.error(StateError('Technician authentication is required.'));
    }

    return Stream<List<BookingModel>>.multi((controller) async {
      while (!controller.isClosed) {
        try {
          final response = await _apiClient.post('/api/bookings/offers', {});
          final offers = response['bookings'];
          if (offers is! List) {
            throw const FormatException(
              'The booking offers response is invalid.',
            );
          }
          controller.add(
            offers
                .map((offer) {
                  if (offer is! Map) {
                    throw const FormatException('A booking offer is invalid.');
                  }
                  final booking = Map<String, dynamic>.from(offer);
                  final bookingId = booking.remove('id');
                  if (bookingId is! String || bookingId.isEmpty) {
                    throw const FormatException('A booking offer has no ID.');
                  }
                  return BookingModel.fromMap(bookingId, booking);
                })
                .toList(growable: false),
          );
        } catch (error, stackTrace) {
          if (!controller.isClosed) {
            controller.addError(error, stackTrace);
          }
        }
        await Future<void>.delayed(const Duration(seconds: 10));
      }
    });
  }

  Future<Map<String, dynamic>> dispatchBooking(
    String bookingId, {
    bool releasePreferredTechnicianFallback = false,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    return _apiClient.post('/api/bookings/dispatch', {
      'bookingId': bookingId,
      if (releasePreferredTechnicianFallback)
        'releasePreferredTechnicianFallback': true,
    });
  }

  Future<Map<String, dynamic>> checkBookingAvailability({
    required String serviceId,
    required double latitude,
    required double longitude,
    required DateTime appointmentDate,
    required List<String> appointmentTimes,
    String? preferredTechnicianId,
  }) {
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    if (serviceId.trim().isEmpty ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        appointmentTimes.isEmpty) {
      throw ArgumentError(
        'A valid service, location, date, and time are required.',
      );
    }
    return _apiClient.post('/api/bookings/availability', {
      'serviceId': serviceId,
      'latitude': latitude,
      'longitude': longitude,
      'appointmentDateKey': _bookingDateKey(appointmentDate),
      'appointmentTimes': appointmentTimes,
      'preferredTechnicianId': preferredTechnicianId,
    });
  }

  Future<Map<String, dynamic>> acceptBookingOffer(
    String bookingId, {
    double? expectedEstimateNpr,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }
    return _apiClient.post('/api/bookings/accept', {
      'bookingId': bookingId,
      'expectedEstimateNpr': expectedEstimateNpr,
    });
  }

  Future<Map<String, dynamic>> declineBookingOffer(String bookingId) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }
    return _apiClient.post('/api/bookings/decline', {'bookingId': bookingId});
  }

  Future<BookingModel?> getBookingById(String bookingId) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final authenticatedUid = _currentUserId();
    if (authenticatedUid == null) {
      throw StateError('User is not authenticated.');
    }

    try {
      final snapshot = await _firestore
          .collection('bookings')
          .doc(bookingId)
          .get();
      if (!snapshot.exists) return null;

      final booking = BookingModel.fromMap(snapshot.id, snapshot.data()!);
      if (booking.customerId != authenticatedUid) {
        throw StateError('You are not authorized to access this booking.');
      }
      return booking;
    } catch (error) {
      debugPrint('GET BOOKING BY ID ERROR: $error');
      rethrow;
    }
  }

  Future<BookingPaymentSummary?> getBookingPaymentSummary(
    String bookingId,
  ) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final uid = _currentUserId();
    if (uid == null || uid.trim().isEmpty) {
      throw StateError('Authentication is required.');
    }
    final response = await _apiClient.post('/api/bookings/payment-summary', {
      'bookingId': bookingId,
    });
    final payment = response['payment'];
    if (payment == null) return null;
    if (payment is! Map) {
      throw const FormatException('The payment summary is invalid.');
    }
    return BookingPaymentSummary.fromMap(Map<String, dynamic>.from(payment));
  }

  Future<List<ServiceProblem>> getServiceProblems(String serviceId) {
    if (!ServiceIdHelper.canonicalTradeIds.contains(serviceId)) {
      throw ArgumentError('A canonical service ID is required.');
    }
    return _problemService.getActiveProblems(serviceId);
  }

  Future<LabourEstimate?> getLabourEstimate(ServiceProblem problem) {
    return _problemService.getEstimate(problem);
  }

  Future<void> submitLabourQuotation({
    required String bookingId,
    required double priceNpr,
  }) async {
    if (bookingId.trim().isEmpty ||
        !priceNpr.isFinite ||
        priceNpr <= 0 ||
        priceNpr > 50000) {
      throw ArgumentError('Enter a valid labour quotation up to NPR 50,000.');
    }
    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }
    await _apiClient.post('/api/bookings/quotation', {
      'bookingId': bookingId,
      'pricePaisa': (priceNpr * 100).round(),
    });
  }

  Future<void> respondToLabourQuotation({
    required String bookingId,
    required bool approve,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    await _apiClient.post('/api/bookings/quotation/respond', {
      'bookingId': bookingId,
      'decision': approve ? 'approve' : 'reject',
    });
  }

  // Customer booking creation does not assign a technician or reserve a slot.
  Future<bool> createBooking(BookingModel booking) async {
    try {
      booking.validateForCreation();
      if (booking.id.trim().isEmpty) {
        throw ArgumentError('A booking ID is required.');
      }
      final authenticatedUid = _currentUserId();
      if (authenticatedUid == null || authenticatedUid != booking.customerId) {
        throw StateError(
          'Unauthorized: Booking must belong to authenticated user.',
        );
      }
      if (booking.assignedTechnicianId != null) {
        throw StateError(
          'Technician assignment must be completed by an authorized workflow.',
        );
      }

      final data = booking.toMap()
        ..['createdAt'] = FieldValue.serverTimestamp()
        ..['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore.collection('bookings').doc(booking.id).set(data);
      return true;
    } catch (e) {
      debugPrint('CREATE BOOKING ERROR: $e');
      rethrow;
    }
  }

  Future<bool> rescheduleBooking(
    String bookingId,
    DateTime newDate,
    String newTime, [
    String? reason,
  ]) async {
    try {
      _validateRescheduleInput(bookingId, newDate, newTime);
      if (reason != null && reason.trim().isEmpty) {
        throw ArgumentError('A rescheduling reason cannot be empty.');
      }
      final customerId = _currentUserId();
      if (customerId == null || customerId.trim().isEmpty) {
        throw StateError('Customer authentication is required.');
      }
      final response = await _apiClient.post('/api/bookings/reschedule', {
        'bookingId': bookingId,
        'appointmentDateKey': _bookingDateKey(newDate),
        'appointmentTime': newTime,
        if (reason != null) 'reason': reason.trim(),
      });
      if (response['status'] != 'rescheduled') {
        throw const FormatException(
          'The reschedule response did not confirm the updated appointment.',
        );
      }
      return true;
    } catch (e) {
      debugPrint('RESCHEDULE BOOKING ERROR: $e');
      rethrow;
    }
  }

  // Cancel booking and release slot reservation atomically (US-11)
  Future<void> cancelBooking(String bookingId, String reason) async {
    try {
      if (bookingId.trim().isEmpty) {
        throw ArgumentError('A booking ID is required.');
      }
      if (reason.trim().isEmpty) {
        throw ArgumentError('A cancellation reason is required.');
      }
      final customerId = _currentUserId();
      if (customerId == null || customerId.trim().isEmpty) {
        throw StateError('Customer authentication is required.');
      }
      final response = await _apiClient.post('/api/bookings/cancel', {
        'bookingId': bookingId,
        'reason': reason.trim(),
      });
      if (response['status'] != 'cancelled') {
        throw const FormatException(
          'The cancellation response did not confirm the booking cancellation.',
        );
      }
    } catch (e) {
      debugPrint('CANCEL BOOKING ERROR: $e');
      rethrow;
    }
  }

  // Update booking status or technician assignment
  Future<void> updateBooking(
    String bookingId,
    Map<String, dynamic> data,
  ) async {
    try {
      if (bookingId.trim().isEmpty) {
        throw ArgumentError('A booking ID is required.');
      }
      if (data.containsKey('customerId')) {
        throw ArgumentError('A booking owner cannot be changed.');
      }
      final authenticatedUid = _currentUserId();
      if (authenticatedUid == null) {
        throw StateError('User is not authenticated.');
      }

      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      final updateData = Map<String, dynamic>.from(data)
        ..['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(bookingRef);
        if (!snapshot.exists) {
          throw StateError('Booking not found.');
        }
        final booking = BookingModel.fromMap(snapshot.id, snapshot.data()!);
        if (booking.customerId != authenticatedUid) {
          throw StateError('You are not authorized to update this booking.');
        }
        transaction.update(bookingRef, updateData);
      });
    } catch (e) {
      debugPrint('UPDATE BOOKING FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  Future<void> updateAssignedBookingStatus(
    String bookingId,
    String status, {
    List<String>? completionPhotos,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    if (!{'accepted', 'in_progress', 'completed'}.contains(status)) {
      throw ArgumentError('Choose a valid technician booking action.');
    }

    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }

    try {
      final payload = <String, dynamic>{'bookingId': bookingId};
      if (completionPhotos != null && completionPhotos.isNotEmpty) {
        payload['completionPhotos'] = completionPhotos;
        payload['photoUrls'] = completionPhotos;
      }

      await _apiClient.post(
        switch (status) {
          'accepted' => '/api/bookings/accept',
          'in_progress' => '/api/bookings/start',
          _ => '/api/bookings/complete',
        },
        payload,
      );

      // Also update Firestore directly for instant real-time synchronization
      final updateData = <String, dynamic>{
        'status': status == 'completed' ? 'completion_pending_customer' : status,
        'technicianCompleted': status == 'completed' ? true : false,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (completionPhotos != null && completionPhotos.isNotEmpty) {
        updateData['completionPhotos'] = completionPhotos;
        updateData['photoUrls'] = FieldValue.arrayUnion(completionPhotos);
      }
      await _firestore.collection('bookings').doc(bookingId).update(updateData);
    } catch (error) {
      debugPrint('UPDATE ASSIGNED BOOKING STATUS ERROR: $error');
      rethrow;
    }
  }

  Future<void> confirmBookingCompletion(String bookingId) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    final response = await _apiClient.post('/api/bookings/confirm-completion', {
      'bookingId': bookingId,
    });
    if (response['status'] != 'completed') {
      throw const FormatException(
        'The server did not confirm completed service.',
      );
    }
  }

  Future<void> disputeBookingCompletion({
    required String bookingId,
    required String reason,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    if (reason.trim().length < 10 || reason.trim().length > 1000) {
      throw ArgumentError('Describe the problem in 10 to 1,000 characters.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    final response = await _apiClient.post('/api/bookings/dispute-completion', {
      'bookingId': bookingId,
      'reason': reason.trim(),
    });
    if (response['status'] != 'disputed') {
      throw const FormatException(
        'The server did not confirm the reported problem.',
      );
    }
  }

  // US-43: Report Scheduling Conflict (Technician)
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
    DateTime? proposedDate,
    String? proposedTime,
  }) async {
    if (bookingId.trim().isEmpty || technicianId.trim().isEmpty) {
      throw ArgumentError('Booking ID and Technician ID are required.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('A scheduling conflict explanation is required.');
    }

    final authenticatedTechId = _currentUserId();
    if (authenticatedTechId == null || authenticatedTechId != technicianId) {
      throw StateError('Technician authentication is required.');
    }

    try {
      final proposal = <String, String>{};
      if (proposedDate != null) {
        proposal['proposedDateKey'] = _bookingDateKey(proposedDate);
      }
      if (proposedTime != null) {
        proposal['proposedTime'] = proposedTime;
      }
      final response = await _apiClient.post('/api/bookings/conflict', {
        'bookingId': bookingId,
        'reason': reason.trim(),
        ...proposal,
      });
      if (response['status'] != 'pending_customer_response') {
        throw const FormatException(
          'The conflict report was not accepted by the scheduling service.',
        );
      }
    } catch (e) {
      debugPrint('REPORT SCHEDULING CONFLICT ERROR: $e');
      rethrow;
    }
  }

  // US-49: Raise Job Dispute (Technician)
  Future<void> raiseTechnicianJobDispute({
    required String bookingId,
    required String technicianId,
    required String category,
    required String description,
    List<String>? photoUrls,
  }) async {
    if (bookingId.trim().isEmpty || technicianId.trim().isEmpty) {
      throw ArgumentError('Booking ID and Technician ID are required.');
    }
    if (description.trim().length < 10) {
      throw ArgumentError(
          'Describe the dispute issue in at least 10 characters.');
    }

    final currentUid = _currentUserId();
    if (currentUid == null || currentUid != technicianId) {
      throw StateError(
          'Only the assigned technician can raise a job dispute.');
    }

    final docRef = _firestore.collection('bookings').doc(bookingId);
    final doc = await docRef.get();
    if (!doc.exists) {
      throw StateError('The booking was not found.');
    }

    final data = doc.data()!;
    if (data['assignedTechnicianId'] != technicianId) {
      throw StateError(
          'Only the assigned technician can raise a dispute for this job.');
    }

    final currentStatus = (data['status'] as String? ?? '').toLowerCase();
    if (currentStatus == 'disputed' || data['disputeStatus'] == 'pending') {
      throw StateError(
          'An active dispute is already open for this job.');
    }

    final disputeRef =
        'DISP-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';

    final disputeData = <String, dynamic>{
      'status': 'disputed',
      'disputeId': disputeRef,
      'disputeCategory': category,
      'disputeReason': description.trim(),
      'disputedBy': technicianId,
      'disputedByRole': 'technician',
      'disputeStatus': 'pending', // 'pending' -> 'under_review' -> 'resolved'
      'disputedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (photoUrls != null && photoUrls.isNotEmpty) {
      disputeData['disputePhotoUrls'] = photoUrls;
    }

    await docRef.update(disputeData);

    // Write to dedicated disputes collection for admin/reviewer triage
    await _firestore.collection('disputes').doc(disputeRef).set({
      'disputeId': disputeRef,
      'bookingId': bookingId,
      'customerId': data['customerId'],
      'technicianId': technicianId,
      'technicianName': data['technicianName'] ?? 'Technician',
      'customerName': data['customerName'] ?? 'Customer',
      'category': category,
      'description': description.trim(),
      'photoUrls': photoUrls ?? [],
      'status': 'pending',
      'resolved': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Notify customer about dispute
    final customerId = data['customerId'] as String?;
    if (customerId != null && customerId.isNotEmpty) {
      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('notifications')
          .add({
        'title': 'Job Dispute Submitted by Technician',
        'body':
            'Technician raised a dispute ($disputeRef) for "$category": ${description.trim()}',
        'type': 'JOB_DISPUTE_RAISED',
        'bookingId': bookingId,
        'disputeId': disputeRef,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
    }
  }

  Future<void> respondToSchedulingProposal({
    required String bookingId,
    required bool accept,
  }) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    final response = await _apiClient.post('/api/bookings/conflict/respond', {
      'bookingId': bookingId,
      'decision': accept ? 'accept' : 'reject',
    });
    final expectedStatus = accept ? 'accepted' : 'rejected';
    if (response['status'] != expectedStatus) {
      throw const FormatException(
        'The server did not confirm the scheduling decision.',
      );
    }
  }
}
