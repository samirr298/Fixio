import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/emergency_request_model.dart';

class EmergencyFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;

  EmergencyFirestoreService({
    FirebaseFirestore? firestore,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  // Create an emergency request (US-14, US-15)
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async {
    try {
      final uid = _requireCurrentUserId();
      if (request.customerId != uid) {
        throw StateError(
          'Emergency request must belong to the authenticated customer.',
        );
      }
      if (request.status != 'pending' || request.assignedTechnicianId != null) {
        throw StateError(
          'Emergency requests must be created as unassigned pending requests.',
        );
      }
      if (request.customerName.trim().isEmpty ||
          request.customerPhone.trim().isEmpty ||
          request.category.trim().isEmpty ||
          request.description.trim().isEmpty ||
          request.address.trim().isEmpty) {
        throw ArgumentError(
          'Customer details, emergency category, description, and location are required.',
        );
      }
      if (!request.hasValidCoordinates) {
        throw ArgumentError('A valid emergency location is required.');
      }

      final docRef = _firestore.collection('emergency_requests').doc();
      final data = request.toMap();
      data['customerId'] = uid;
      data['status'] = 'pending';
      data['assignedTechnicianId'] = null;
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();
      await docRef.set(data);
      return docRef.id;
    } catch (e) {
      debugPrint('CREATE EMERGENCY REQUEST ERROR: $e');
      rethrow;
    }
  }

  // Stream emergency requests for customer
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(
    String customerId,
  ) {
    final uid = _requireCurrentUserId();
    if (customerId != uid) {
      return Stream.error(
        StateError("Cannot read another customer's emergency requests."),
      );
    }

    return _firestore
        .collection('emergency_requests')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return EmergencyRequestModel.fromMap(doc.id, doc.data());
          }).toList();
        })
        .handleError((e) {
          debugPrint('WATCH CUSTOMER EMERGENCY REQUESTS ERROR: $e');
          return <EmergencyRequestModel>[];
        });
  }

  // Customers may cancel only their own pending, unassigned requests.
  Future<void> updateEmergencyStatus(String requestId, String status) async {
    try {
      final uid = _requireCurrentUserId();
      if (requestId.trim().isEmpty) {
        throw ArgumentError('An emergency request ID is required.');
      }
      if (status != 'cancelled') {
        throw StateError('Customers may only cancel emergency requests.');
      }

      final requestRef = _firestore
          .collection('emergency_requests')
          .doc(requestId);
      final snapshot = await requestRef.get();
      final request = snapshot.data();
      if (!snapshot.exists || request == null) {
        throw StateError('Emergency request was not found.');
      }
      if (request['customerId'] != uid ||
          request['status'] != 'pending' ||
          request['assignedTechnicianId'] != null) {
        throw StateError(
          'Only the owner may cancel a pending, unassigned emergency request.',
        );
      }

      await requestRef.update({'status': 'cancelled'});
    } catch (e) {
      debugPrint('UPDATE EMERGENCY STATUS ERROR: $e');
      rethrow;
    }
  }

  String _requireCurrentUserId() {
    final uid = _currentUserId();
    if (uid == null || uid.trim().isEmpty) {
      throw StateError('Authentication is required.');
    }
    return uid;
  }
}
