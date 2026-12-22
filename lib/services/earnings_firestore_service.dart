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
}
