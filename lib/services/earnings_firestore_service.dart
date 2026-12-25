import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/earnings_record_model.dart';

class EarningsFirestoreService {
  final FirebaseFirestore _firestore;

  EarningsFirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<EarningsRecordModel>> getTechnicianEarnings(
      String technicianId) async {
    try {
      debugPrint('Fetching earnings records for technician UID: $technicianId');

      final snapshot = await _firestore
          .collection('payments')
          .where('technicianId', isEqualTo: technicianId)
          .get();

      final records = snapshot.docs.map((doc) {
        return EarningsRecordModel.fromMap(doc.id, doc.data());
      }).toList();

      records.sort((a, b) => b.completedAt.compareTo(a.completedAt));

      debugPrint('Fetched ${records.length} earnings records for technician $technicianId');
      return records;
    } catch (e) {
      debugPrint('FIRESTORE FETCH EARNINGS ERROR: $e');
      rethrow;
    }
  }

  Stream<List<EarningsRecordModel>> watchTechnicianEarnings(
      String technicianId) {
    return _firestore
        .collection('payments')
        .where('technicianId', isEqualTo: technicianId)
        .snapshots()
        .map((snapshot) {
      final records = snapshot.docs.map((doc) {
        return EarningsRecordModel.fromMap(doc.id, doc.data());
      }).toList();
      records.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return records;
    });
  }

  // Technician confirms cash payment received for authorized Cash on Completion job (US-38)
  Future<void> confirmCashPayment({
    required String paymentId,
    required String technicianId,
  }) async {
    try {
      final docRef = _firestore.collection('payments').doc(paymentId);
      final doc = await docRef.get();

      if (!doc.exists) {
        throw StateError('Payment record not found.');
      }

      final data = doc.data()!;

      // AC5: Authorization check - technician can only access their own payment records
      if (data['technicianId'] != technicianId) {
        throw StateError('Unauthorized access to this payment record.');
      }

      final method = (data['paymentMethod'] as String? ?? '').toLowerCase();
      final isElectronic = method.contains('wallet') ||
          method.contains('card') ||
          method.contains('esewa') ||
          method.contains('online');

      // AC3: Electronic third-party payments cannot be manually marked as successful
      if (isElectronic) {
        throw StateError(
            'Electronic third-party payments (eSewa / Card / Wallet) must be verified through automated gateway approval.');
      }

      await docRef.update({
        'paymentStatus': 'cash_confirmed',
        'confirmedAt': FieldValue.serverTimestamp(),
      });

      debugPrint('Cash payment $paymentId confirmed by technician $technicianId.');
    } catch (e) {
      debugPrint('CONFIRM CASH PAYMENT ERROR: $e');
      rethrow;
    }
  }
}
