import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/booking_model.dart';
import 'fixio_api_client.dart';

String _bookingDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class BookingFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;
  final FixioApiClient _apiClient;

  static const _mutableBookingStatuses = {
    'pending',
    'assigned',
    'accepted',
    'confirmed',
    'rescheduled',
  };

  BookingFirestoreService({
    FirebaseFirestore? firestore,
    FixioApiClient? apiClient,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _apiClient = apiClient ?? FixioApiClient(),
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

  void _validateBookingStatus(String status, String operation) {
    if (!_mutableBookingStatuses.contains(status.toLowerCase())) {
      throw StateError('Cannot $operation a booking with status "$status".');
    }
  }

  // Helper to generate deterministic slot reservation document ID
  String _getSlotDocId(
    String techId,
    DateTime date,
    String time, {
    String? dateKey,
  }) {
    final dateStr =
        dateKey ??
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    final cleanTime = time
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')
        .toLowerCase();
    return "${techId}_${dateStr}_$cleanTime";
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

  Future<Map<String, dynamic>> dispatchBooking(String bookingId) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final customerId = _currentUserId();
    if (customerId == null || customerId.trim().isEmpty) {
      throw StateError('Customer authentication is required.');
    }
    return _apiClient.post('/api/bookings/dispatch', {'bookingId': bookingId});
  }

  Future<Map<String, dynamic>> acceptBookingOffer(String bookingId) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }
    return _apiClient.post('/api/bookings/accept', {'bookingId': bookingId});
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

  // Reschedule only unassigned bookings from the client. Assigned bookings
  // require a trusted workflow to check and reserve the technician's new slot.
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
      final authenticatedUid = _currentUserId();
      if (authenticatedUid == null) {
        throw Exception('Unauthorized: User not authenticated.');
      }

      final updateData = <String, dynamic>{
        'appointmentDate': Timestamp.fromDate(newDate),
        'appointmentDateKey': _bookingDateKey(newDate),
        'appointmentTime': newTime,
        'status': 'rescheduled',
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (reason != null) updateData['rescheduleReason'] = reason.trim();

      final success = await _firestore.runTransaction<bool>((
        transaction,
      ) async {
        final bookingRef = _firestore.collection('bookings').doc(bookingId);

        // 1. All reads first
        final snapshot = await transaction.get(bookingRef);
        if (!snapshot.exists) {
          throw Exception('Booking not found.');
        }

        final currentBooking = BookingModel.fromMap(
          snapshot.id,
          snapshot.data()!,
        );

        // Ownership validation
        if (currentBooking.customerId != authenticatedUid) {
          throw StateError('Unauthorized: You do not own this booking.');
        }

        _validateBookingStatus(currentBooking.status, 'reschedule');
        if (currentBooking.assignedTechnicianId?.trim().isNotEmpty == true) {
          throw StateError(
            'Rescheduling an assigned booking requires a trusted workflow to '
            'check and reserve the replacement slot.',
          );
        }

        final rescheduleUpdate = Map<String, dynamic>.from(updateData);
        if (currentBooking.offeredTechnicianIds.isNotEmpty) {
          rescheduleUpdate['offeredTechnicianIds'] = <String>[];
        }
        transaction.update(bookingRef, rescheduleUpdate);

        return true;
      });
      if (success) {
        try {
          await dispatchBooking(bookingId);
        } catch (error) {
          debugPrint('RESCHEDULED BOOKING DISPATCH ERROR: $error');
        }
      }
      return success;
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
      final authenticatedUid = _currentUserId();
      if (authenticatedUid == null) {
        throw Exception('Unauthorized: User not authenticated.');
      }

      await _firestore.runTransaction((transaction) async {
        final bookingRef = _firestore.collection('bookings').doc(bookingId);

        // 1. All reads first
        final bookingSnap = await transaction.get(bookingRef);

        if (!bookingSnap.exists) {
          throw Exception('Booking not found.');
        }

        final booking = BookingModel.fromMap(
          bookingSnap.id,
          bookingSnap.data()!,
        );

        // Ownership validation
        if (booking.customerId != authenticatedUid) {
          throw StateError('Unauthorized: You do not own this booking.');
        }

        _validateBookingStatus(booking.status, 'cancel');

        DocumentReference? slotRef;
        DocumentSnapshot? slotSnap;
        if (booking.assignedTechnicianId != null &&
            booking.assignedTechnicianId!.isNotEmpty) {
          if (booking.appointmentDate == null ||
              booking.appointmentTime.trim().isEmpty) {
            throw StateError(
              'Cannot cancel an assigned booking without its reserved slot.',
            );
          }
          final slotDocId = _getSlotDocId(
            booking.assignedTechnicianId!,
            booking.appointmentDate!,
            booking.appointmentTime,
            dateKey: booking.stableAppointmentDateKey,
          );
          slotRef = _firestore.collection('slot_reservations').doc(slotDocId);
          slotSnap = await transaction.get(slotRef);

          if (!slotSnap.exists) {
            debugPrint(
              'WARNING: Slot reservation $slotDocId was missing during cancellation.',
            );
          } else if (slotSnap.data() != null) {
            final slotData = slotSnap.data() as Map<String, dynamic>;
            if (slotData['bookingId'] != bookingId) {
              throw Exception(
                'Inconsistent reservation: Slot belongs to another booking.',
              );
            }
          }
        }

        // 2. All writes after reads
        if (slotRef != null && slotSnap != null) {
          if (slotSnap.exists) {
            transaction.delete(slotRef);
          }
        }

        final cancellationUpdate = <String, dynamic>{
          'status': 'cancelled',
          'cancellationReason': reason,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (booking.offeredTechnicianIds.isNotEmpty) {
          cancellationUpdate['offeredTechnicianIds'] = <String>[];
        }
        transaction.update(bookingRef, cancellationUpdate);
      });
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
    String status,
  ) async {
    if (bookingId.trim().isEmpty) {
      throw ArgumentError('A booking ID is required.');
    }
    if (status != 'accepted' && status != 'completed') {
      throw ArgumentError(
        'Technicians may only accept or complete assigned bookings.',
      );
    }

    final technicianId = _currentUserId();
    if (technicianId == null || technicianId.trim().isEmpty) {
      throw StateError('Technician authentication is required.');
    }

    try {
      final technicianRef = _firestore
          .collection('technicians')
          .doc(technicianId);
      final bookingRef = _firestore.collection('bookings').doc(bookingId);

      if (status == 'completed') {
        final bookingSnapshot = await bookingRef.get();
        if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
          throw StateError('Booking was not found.');
        }
        final booking = BookingModel.fromMap(
          bookingSnapshot.id,
          bookingSnapshot.data()!,
        );
        if (booking.assignedTechnicianId != technicianId) {
          throw StateError('This booking is not assigned to you.');
        }
        if (booking.status != 'accepted') {
          throw StateError(
            'Invalid booking status transition: '
            '${booking.status} to completed.',
          );
        }
        final technicianSnapshot = await technicianRef.get();
        if (!technicianSnapshot.exists ||
            (technicianSnapshot.data()?['verificationStatus'] != 'approved' &&
                technicianSnapshot.data()?['isVerified'] != true)) {
          throw StateError(
            'Only approved technicians can update assigned jobs.',
          );
        }
        await _apiClient.post('/api/bookings/complete', {
          'bookingId': bookingId,
        });
        return;
      }

      await _firestore.runTransaction<void>((transaction) async {
        final technicianSnapshot = await transaction.get(technicianRef);
        final bookingSnapshot = await transaction.get(bookingRef);

        if (!technicianSnapshot.exists ||
            (technicianSnapshot.data()?['verificationStatus'] != 'approved' &&
                technicianSnapshot.data()?['isVerified'] != true)) {
          throw StateError(
            'Only approved technicians can update assigned jobs.',
          );
        }
        if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
          throw StateError('Booking was not found.');
        }

        final booking = BookingModel.fromMap(
          bookingSnapshot.id,
          bookingSnapshot.data()!,
        );
        if (booking.assignedTechnicianId != technicianId) {
          throw StateError('This booking is not assigned to you.');
        }

        final expectedStatus = switch (booking.status) {
          'assigned' => 'accepted',
          'accepted' => 'completed',
          _ => null,
        };
        if (status != expectedStatus) {
          throw StateError(
            'Invalid booking status transition: '
            '${booking.status} to $status.',
          );
        }

        transaction.update(bookingRef, {
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      debugPrint('UPDATE ASSIGNED BOOKING STATUS ERROR: $e');
      rethrow;
    }
  }

  // US-43: Report Scheduling Conflict (Technician)
  Future<void> reportSchedulingConflict({
    required String bookingId,
    required String technicianId,
    required String reason,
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
      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      final bookingSnap = await bookingRef.get();
      if (!bookingSnap.exists || bookingSnap.data() == null) {
        throw StateError('Booking was not found.');
      }
      final booking = BookingModel.fromMap(bookingSnap.id, bookingSnap.data()!);
      if (booking.assignedTechnicianId != technicianId) {
        throw StateError('This booking is not assigned to you.');
      }

      // Update booking with conflict metadata (original appointment remains authoritative)
      await bookingRef.update({
        'schedulingConflictReason': reason.trim(),
        'schedulingConflictStatus': 'pending_review',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Record scheduling conflict in collection 'scheduling_conflicts' for support/customer workflow
      await _firestore.collection('scheduling_conflicts').add({
        'bookingId': bookingId,
        'technicianId': technicianId,
        'customerId': booking.customerId,
        'serviceTitle': booking.serviceTitle.isNotEmpty ? booking.serviceTitle : booking.serviceName,
        'reason': reason.trim(),
        'status': 'pending_review',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('REPORT SCHEDULING CONFLICT ERROR: $e');
      rethrow;
    }
  }
}
