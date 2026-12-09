import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/technician_model.dart';
import '../utils/service_id_helper.dart';

class TechnicianFirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;

  TechnicianFirestoreService({
    FirebaseFirestore? firestore,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  // Save or update professional technician profile in technicians/{uid}
  Future<void> saveTechnicianProfile(Technician technician) async {
    try {
      technician.validateForRegistration();
      final authenticatedUid = _currentUserId();
      if (authenticatedUid == null || authenticatedUid != technician.id) {
        throw StateError(
          'Technician profile must belong to the authenticated user.',
        );
      }

      debugPrint(
        'Saving professional technician profile for UID: ${technician.id}',
      );

      final profileRef = _firestore
          .collection('technicians')
          .doc(authenticatedUid);
      await _firestore.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(profileRef);
        if (!snapshot.exists) {
          final data = technician.toMap()
            ..['createdAt'] = FieldValue.serverTimestamp()
            ..['updatedAt'] = FieldValue.serverTimestamp();
          transaction.set(profileRef, data);
          return;
        }

        final existingData = snapshot.data()!;
        final storedServiceIds = existingData['serviceIds'];
        if (storedServiceIds != null && storedServiceIds is! List) {
          throw StateError('Stored technician service IDs are invalid.');
        }
        final serviceIds = storedServiceIds == null
            ? <String>[]
            : List<String>.from(storedServiceIds as List);
        for (final serviceId in technician.serviceIds) {
          if (!serviceIds.contains(serviceId)) serviceIds.add(serviceId);
        }

        transaction.update(profileRef, {
          'name': technician.name,
          'phone': technician.phone,
          'serviceIds': serviceIds,
          'workType': technician.workType,
          'location': technician.location,
          'experienceYears': technician.experienceYears,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      debugPrint(
        'Technician profile successfully saved to technicians/${technician.id}',
      );
    } catch (e) {
      debugPrint('SAVE TECHNICIAN FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  // Save working hours and availability (US-31)
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  }) async {
    try {
      debugPrint('Saving working hours for technician UID: $uid');

      await _firestore.collection('technicians').doc(uid).set({
        'workingHours': workingHours,
        'isAvailable': isAvailable,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('Working hours successfully updated for $uid');
    } catch (e) {
      debugPrint('SAVE WORKING HOURS ERROR: $e');
      rethrow;
    }
  }

  // Watch technician profile in real-time
  Stream<Technician?> watchTechnicianProfile(String uid) {
    return _firestore
        .collection('technicians')
        .doc(uid)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return Technician.fromMap(doc.id, doc.data()!);
    });
  }

  // Fetch technician profile by UID
  Future<Technician?> getTechnicianById(String uid) async {
    try {
      final doc = await _firestore
          .collection('technicians')
          .doc(uid)
          .get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return Technician.fromMap(doc.id, doc.data()!);
    } catch (e) {
      debugPrint('FETCH TECHNICIAN BY ID ERROR: $e');
      rethrow;
    }
  }

  // Fetch all technicians
  Future<List<Technician>> getTechnicians() async {
    final snapshot = await _firestore
        .collection('technicians')
        .get();

    return snapshot.docs.map((doc) {
      return Technician.fromMap(doc.id, doc.data());
    }).toList();
  }

  // Fetch technicians by service ID
  Future<List<Technician>> getTechniciansByService(String serviceId) async {
    final canonicalServiceId = _canonicalServiceId(serviceId);
    final snapshot = await _firestore
        .collection('technicians')
        .where('serviceIds', arrayContains: canonicalServiceId)
        .get();

    return snapshot.docs.map((doc) {
      return Technician.fromMap(doc.id, doc.data());
    }).toList();
  }

  // Fetch verified and available technicians
  Future<List<Technician>> getEligibleTechnicians(String serviceId) async {
    final canonicalServiceId = _canonicalServiceId(serviceId);
    final snapshot = await _firestore
        .collection('technicians')
        .where('serviceIds', arrayContains: canonicalServiceId)
        .where('isAvailable', isEqualTo: true)
        .where('verificationStatus', isEqualTo: 'approved')
        .get();

    return snapshot.docs.map((doc) {
      return Technician.fromMap(doc.id, doc.data());
    }).toList();
  }

  String _canonicalServiceId(String serviceId) {
    final canonicalServiceId = ServiceIdHelper.fromName(serviceId);
    if (!ServiceIdHelper.isValidServiceId(canonicalServiceId)) {
      throw ArgumentError.value(serviceId, 'serviceId', 'Invalid service ID');
    }
    return canonicalServiceId;
  }

  // Update specific fields in technician profile
  Future<void> updateTechnicianProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection('technicians').doc(uid).update(data);
  }

  // US-30: Update Service Coverage (Location, Lat/Lng, Radius)
  Future<void> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  }) async {
    try {
      debugPrint('Updating Service Coverage for UID: $uid');

      final data = <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'location': location,
        'serviceRadiusKm': serviceRadiusKm,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection('technicians')
          .doc(uid)
          .set(data, SetOptions(merge: true));

      debugPrint('Service coverage successfully saved to technicians/$uid');
    } catch (e) {
      debugPrint('UPDATE SERVICE COVERAGE FIRESTORE ERROR: $e');
      rethrow;
    }
  }
}
