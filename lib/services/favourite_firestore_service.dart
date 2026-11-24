import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/favourite_technician_entry.dart';
import '../model/technician_model.dart';

class FavouriteFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;

  FavouriteFirestoreService({
    FirebaseFirestore? firestore,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  void _requireCustomer(String customerId) {
    if (customerId.trim().isEmpty || _currentUserId() != customerId) {
      throw StateError('Favourites must belong to the authenticated user.');
    }
  }

  // Add only a technician reference; display fields are read from the profile.
  Future<void> addFavourite(String customerId, Technician technician) async {
    _requireCustomer(customerId);
    if (technician.id.trim().isEmpty) {
      throw ArgumentError('A technician ID is required.');
    }

    try {
      final technicianDocument = await _firestore
          .collection('technicians')
          .doc(technician.id)
          .get();
      if (!technicianDocument.exists) {
        throw StateError('Technician profile no longer exists.');
      }

      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('favourites')
          .doc(technician.id)
          .set({
            'technicianId': technician.id,
            'addedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (error) {
      debugPrint('ADD FAVOURITE ERROR: $error');
      rethrow;
    }
  }

  Future<void> removeFavourite(String customerId, String technicianId) async {
    _requireCustomer(customerId);
    if (technicianId.trim().isEmpty) {
      throw ArgumentError('A technician ID is required.');
    }

    try {
      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('favourites')
          .doc(technicianId)
          .delete();
    } catch (error) {
      debugPrint('REMOVE FAVOURITE ERROR: $error');
      rethrow;
    }
  }

  Stream<List<String>> watchFavouriteIds(String customerId) {
    _requireCustomer(customerId);
    return _firestore
        .collection('users')
        .doc(customerId)
        .collection('favourites')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toList());
  }

  Stream<List<FavouriteTechnicianEntry>> watchFavouriteTechnicians(
    String customerId,
  ) {
    _requireCustomer(customerId);
    return _firestore
        .collection('users')
        .doc(customerId)
        .collection('favourites')
        .snapshots()
        .asyncMap((snapshot) async {
          final documents = await Future.wait(
            snapshot.docs.map(
              (favourite) =>
                  _firestore.collection('technicians').doc(favourite.id).get(),
            ),
          );
          return List.generate(snapshot.docs.length, (index) {
            final favourite = snapshot.docs[index];
            final document = documents[index];
            return FavouriteTechnicianEntry(
              technicianId: favourite.id,
              technician: document.exists && document.data() != null
                  ? Technician.fromMap(document.id, document.data()!)
                  : null,
            );
          });
        });
  }
}
