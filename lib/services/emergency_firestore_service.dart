import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/emergency_request_model.dart';

class EmergencyFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create an emergency request (US-14, US-15)
  Future<String> createEmergencyRequest(EmergencyRequestModel request) async {
    try {
      final docRef = _firestore.collection('emergency_requests').doc();
      final data = request.toMap();
      data['createdAt'] = FieldValue.serverTimestamp();
      await docRef.set(data);
      return docRef.id;
    } catch (e) {
      debugPrint('CREATE EMERGENCY REQUEST ERROR: $e');
      rethrow;
    }
  }

  // Stream emergency requests for customer
  Stream<List<EmergencyRequestModel>> watchCustomerEmergencyRequests(String customerId) {
    return _firestore
        .collection('emergency_requests')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return EmergencyRequestModel.fromMap(doc.id, doc.data());
      }).toList();
    }).handleError((e) {
      debugPrint('WATCH CUSTOMER EMERGENCY REQUESTS ERROR: $e');
      return <EmergencyRequestModel>[];
    });
  }

  // Update emergency request
  Future<void> updateEmergencyRequest(String requestId, Map<String, dynamic> data) async {
    try {
      await _firestore.collection('emergency_requests').doc(requestId).update(data);
    } catch (e) {
      debugPrint('UPDATE EMERGENCY REQUEST ERROR: $e');
      rethrow;
    }
  }
}
