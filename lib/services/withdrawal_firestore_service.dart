import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/withdrawal_request_model.dart';

class WithdrawalFirestoreService {
  final FirebaseFirestore _firestore;

  WithdrawalFirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  // Fetch all withdrawal requests for a technician ordered by requestedAt desc
  Future<List<WithdrawalRequestModel>> getWithdrawalRequests(
      String technicianId) async {
    try {
      debugPrint('Fetching withdrawal requests for technician UID: $technicianId');

      final snapshot = await _firestore
          .collection('withdrawalRequests')
          .where('technicianId', isEqualTo: technicianId)
          .get();

      final records = snapshot.docs.map((doc) {
        return WithdrawalRequestModel.fromMap(doc.id, doc.data());
      }).toList();

      records.sort((a, b) => b.requestedAt.compareTo(a.requestedAt));

      debugPrint('Fetched ${records.length} withdrawal requests for $technicianId');
      return records;
    } catch (e) {
      debugPrint('FIRESTORE FETCH WITHDRAWALS ERROR: $e');
      rethrow;
    }
  }

  // Stream listener for technician's withdrawal requests
  Stream<List<WithdrawalRequestModel>> watchWithdrawalRequests(
      String technicianId) {
    return _firestore
        .collection('withdrawalRequests')
        .where('technicianId', isEqualTo: technicianId)
        .snapshots()
        .map((snapshot) {
      final records = snapshot.docs.map((doc) {
        return WithdrawalRequestModel.fromMap(doc.id, doc.data());
      }).toList();
      records.sort((a, b) => b.requestedAt.compareTo(a.requestedAt));
      return records;
    });
  }

  // Submit new withdrawal request document
  Future<void> submitWithdrawalRequest(WithdrawalRequestModel request) async {
    try {
      debugPrint('Submitting withdrawal request ${request.id} for technician ${request.technicianId}');

      final data = request.toMap();
      data['requestedAt'] = FieldValue.serverTimestamp();

      await _firestore
          .collection('withdrawalRequests')
          .doc(request.id)
          .set(data, SetOptions(merge: true));

      debugPrint('Withdrawal request ${request.id} successfully saved to Firestore');
    } catch (e) {
      debugPrint('FIRESTORE SUBMIT WITHDRAWAL ERROR: $e');
      rethrow;
    }
  }
}
