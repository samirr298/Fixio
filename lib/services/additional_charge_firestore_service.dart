import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/additional_charge_model.dart';

class AdditionalChargeFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Submit additional charge request from assigned technician
  Future<void> createAdditionalChargeRequest(
      AdditionalChargeModel request) async {
    final validationError = request.validate();
    if (validationError != null) {
      throw ArgumentError(validationError);
    }

    try {
      // Check for existing active pending request for this booking/emergency
      final collection = _firestore.collection('additional_charge_requests');
      Query query = collection.where('status', isEqualTo: 'pending');

      if (request.bookingId != null && request.bookingId!.isNotEmpty) {
        query = query.where('bookingId', isEqualTo: request.bookingId);
      } else if (request.emergencyRequestId != null &&
          request.emergencyRequestId!.isNotEmpty) {
        query =
            query.where('emergencyRequestId', isEqualTo: request.emergencyRequestId);
      }

      final existingPending = await query.get();
      if (existingPending.docs.isNotEmpty) {
        throw StateError(
            'An active additional charge request is already pending approval for this job.');
      }

      final data = request.toMap();
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      await collection.doc(request.id).set(data);

      // Create notification for customer
      await _firestore
          .collection('users')
          .doc(request.customerId)
          .collection('notifications')
          .add({
        'title': 'Additional Charges Requested',
        'body':
            'Technician ${request.technicianName} submitted an additional charge request of Rs. ${request.totalAmount.toStringAsFixed(0)} for "${request.description}".',
        'type': 'ADDITIONAL_CHARGE_REQUEST',
        'requestId': request.id,
        'bookingId': request.bookingId,
        'emergencyRequestId': request.emergencyRequestId,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });

      debugPrint('Additional charge request ${request.id} created successfully.');
    } catch (e) {
      debugPrint('CREATE ADDITIONAL CHARGE FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  // Watch additional charge requests for a specific booking
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(String bookingId) {
    return _firestore
        .collection('additional_charge_requests')
        .where('bookingId', isEqualTo: bookingId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return AdditionalChargeModel.fromMap(doc.id, doc.data());
      }).toList();
    }).handleError((e) {
      debugPrint('WATCH CHARGES FOR BOOKING ERROR: $e');
      return <AdditionalChargeModel>[];
    });
  }

  // Watch additional charge requests for an emergency request
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
      String emergencyRequestId) {
    return _firestore
        .collection('additional_charge_requests')
        .where('emergencyRequestId', isEqualTo: emergencyRequestId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return AdditionalChargeModel.fromMap(doc.id, doc.data());
      }).toList();
    }).handleError((e) {
      debugPrint('WATCH CHARGES FOR EMERGENCY ERROR: $e');
      return <AdditionalChargeModel>[];
    });
  }

  // Watch additional charge requests for customer
  Stream<List<AdditionalChargeModel>> watchChargesForCustomer(
      String customerId) {
    return _firestore
        .collection('additional_charge_requests')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return AdditionalChargeModel.fromMap(doc.id, doc.data());
      }).toList();
    });
  }

  // Customer responds: Approve or Reject
  Future<void> respondToChargeRequest({
    required String requestId,
    required String status, // 'approved' or 'rejected'
    required String customerId,
  }) async {
    try {
      final docRef =
          _firestore.collection('additional_charge_requests').doc(requestId);
      final doc = await docRef.get();

      if (!doc.exists) {
        throw StateError('Additional charge request not found.');
      }

      final data = doc.data()!;
      if (data['customerId'] != customerId) {
        throw StateError('Unauthorized customer account for this charge request.');
      }

      final currentStatus = data['status'] as String? ?? 'pending';
      if (currentStatus != 'pending') {
        throw StateError(
            'This additional charge request has already been $currentStatus.');
      }

      await docRef.update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
        'respondedAt': FieldValue.serverTimestamp(),
        'respondedBy': customerId,
      });

      final technicianId = data['technicianId'] as String;
      final totalAmount = data['totalAmount'] as num;

      // Create notification for technician
      await _firestore
          .collection('users')
          .doc(technicianId)
          .collection('notifications')
          .add({
        'title': status == 'approved'
            ? 'Additional Charge Approved!'
            : 'Additional Charge Rejected',
        'body': status == 'approved'
            ? 'Customer approved your additional charge of Rs. ${totalAmount.toStringAsFixed(0)}.'
            : 'Customer declined your additional charge request.',
        'type': 'ADDITIONAL_CHARGE_RESPONSE',
        'requestId': requestId,
        'status': status,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
    } catch (e) {
      debugPrint('RESPOND TO CHARGE FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  // Technician cancels a pending request
  Future<void> cancelChargeRequest({
    required String requestId,
    required String technicianId,
  }) async {
    try {
      final docRef =
          _firestore.collection('additional_charge_requests').doc(requestId);
      final doc = await docRef.get();

      if (!doc.exists) {
        throw StateError('Additional charge request not found.');
      }

      final data = doc.data()!;
      if (data['technicianId'] != technicianId) {
        throw StateError(
            'Only the assigned technician can cancel this charge request.');
      }

      final currentStatus = data['status'] as String? ?? 'pending';
      if (currentStatus != 'pending') {
        throw StateError(
            'Only pending charge requests can be cancelled.');
      }

      await docRef.update({
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('CANCEL CHARGE FIRESTORE ERROR: $e');
      rethrow;
    }
  }
}
