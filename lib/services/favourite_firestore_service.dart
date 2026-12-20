import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../model/technician_model.dart';

class FavouriteFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Add technician to customer favourites
  Future<void> addFavourite(String customerId, Technician technician) async {
    try {
      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('favourites')
          .doc(technician.id)
          .set({
        'technicianId': technician.id,
        'name': technician.name,
        'phone': technician.phone,
        'serviceIds': technician.serviceIds,
        'rating': technician.rating,
        'experienceYears': technician.experienceYears,
        'addedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('ADD FAVOURITE ERROR: $e');
      rethrow;
    }
  }

  // Remove technician from customer favourites
  Future<void> removeFavourite(String customerId, String technicianId) async {
    try {
      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('favourites')
          .doc(technicianId)
          .delete();
    } catch (e) {
      debugPrint('REMOVE FAVOURITE ERROR: $e');
      rethrow;
    }
  }

  // Get list of favourite technician IDs or models
  Stream<List<String>> watchFavouriteIds(String customerId) {
    return _firestore
        .collection('users')
        .doc(customerId)
        .collection('favourites')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => doc.id).toList();
    }).handleError((e) {
      debugPrint('WATCH FAVOURITE IDS ERROR: $e');
      return <String>[];
    });
  }
}
