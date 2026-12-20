import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/favourite_technician_entry.dart';
import '../model/technician_directory_profile.dart';
import 'technician_profile_functions_service.dart';

const _maxTechnicianIdsPerLookup = 20;

class FavouriteFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;
  final TechnicianProfileFunctionsService _profileFunctionsService;

  FavouriteFirestoreService({
    FirebaseFirestore? firestore,
    String? Function()? currentUserId,
    TechnicianProfileFunctionsService? profileFunctionsService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid),
       _profileFunctionsService =
           profileFunctionsService ?? TechnicianProfileFunctionsService();

  void _requireCustomer(String customerId) {
    if (customerId.trim().isEmpty || _currentUserId() != customerId) {
      throw StateError('Favourites must belong to the authenticated user.');
    }
  }

  // Add only a technician reference; profile data is fetched through Functions.
  Future<void> addFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
  ) async {
    _requireCustomer(customerId);
    if (technician.technicianId.trim().isEmpty) {
      throw ArgumentError('A technician ID is required.');
    }

    try {
      await _firestore
          .collection('users')
          .doc(customerId)
          .collection('favourites')
          .doc(technician.technicianId)
          .set({
            'technicianId': technician.technicianId,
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
          final favourites = snapshot.docs;
          final favouriteIds = favourites
              .map((favourite) => favourite.id)
              .toList(growable: false);
          final technicians = <TechnicianDirectoryProfile>[];
          for (
            var start = 0;
            start < favouriteIds.length;
            start += _maxTechnicianIdsPerLookup
          ) {
            final nextStart = start + _maxTechnicianIdsPerLookup;
            final end = nextStart < favouriteIds.length
                ? nextStart
                : favouriteIds.length;
            final page = await _profileFunctionsService.discoverTechnicians(
              technicianIds: favouriteIds.sublist(start, end),
            );
            technicians.addAll(page.technicians);
          }
          final profilesById = {
            for (final technician in technicians)
              technician.technicianId: technician,
          };
          return favourites
              .map((favourite) {
                return FavouriteTechnicianEntry(
                  technicianId: favourite.id,
                  technician: profilesById[favourite.id],
                );
              })
              .toList(growable: false);
        });
  }
}
