import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/booking_model.dart';

class BookingFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Stream pending customer bookings for real-time technician matching
  Stream<List<BookingModel>> watchPendingBookings() {
    return _firestore
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return BookingModel.fromMap(doc.id, doc.data());
      }).toList();
    }).handleError((e) {
      debugPrint('WATCH PENDING BOOKINGS FIRESTORE ERROR: $e');
      return <BookingModel>[];
    });
  }

  // Create a customer booking record
  Future<void> createBooking(BookingModel booking) async {
    try {
      final data = booking.toMap();
      data['createdAt'] = FieldValue.serverTimestamp();
      await _firestore.collection('bookings').doc(booking.id).set(data);
    } catch (e) {
      debugPrint('CREATE BOOKING FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  // Update booking status or technician assignment
  Future<void> updateBooking(String bookingId, Map<String, dynamic> data) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).update(data);
    } catch (e) {
      debugPrint('UPDATE BOOKING FIRESTORE ERROR: $e');
      rethrow;
    }
  }
}
