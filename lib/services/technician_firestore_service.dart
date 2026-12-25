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
        final storedIds = storedServiceIds == null
            ? <String>[]
            : (storedServiceIds as List).map((serviceId) {
                if (serviceId is! String) {
                  throw StateError(
                    'Stored technician service IDs are invalid.',
                  );
                }
                return serviceId;
              }).toList();
        final serviceIds = ServiceIdHelper.canonicalizeTradeIds(storedIds);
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
      _requireAuthenticatedTechnician(uid);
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
    return _firestore.collection('technicians').doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return Technician.fromMap(doc.id, doc.data()!);
    });
  }

  // Fetch technician profile by UID
  Future<Technician?> getTechnicianById(String uid) async {
    try {
      final doc = await _firestore.collection('technicians').doc(uid).get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return Technician.fromMap(doc.id, doc.data()!);
    } catch (e) {
      debugPrint('FETCH TECHNICIAN BY ID ERROR: $e');
      rethrow;
    }
  }

  // Update specific fields in technician profile
  Future<void> updateTechnicianProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {
    _requireAuthenticatedTechnician(uid);
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection('technicians').doc(uid).update(data);
  }

  void _requireAuthenticatedTechnician(String uid) {
    final authenticatedUid = _currentUserId();
    if (authenticatedUid == null ||
        authenticatedUid.isEmpty ||
        authenticatedUid != uid) {
      throw StateError(
        'Technician profile updates require the authenticated technician.',
      );
    }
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
      _requireAuthenticatedTechnician(uid);
      debugPrint('Updating Service Coverage for UID: $uid');

      final docRef = _firestore.collection('technicians').doc(uid);
      final docSnap = await docRef.get();

      if (docSnap.exists) {
        await docRef.update({
          'latitude': latitude,
          'longitude': longitude,
          'location': location,
          'serviceRadiusKm': serviceRadiusKm,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await docRef.set({
          'uid': uid,
          'name': 'Technician',
          'phone': 'N/A',
          'serviceIds': ['plumbing'],
          'workingHours': <String, dynamic>{},
          'experienceYears': 1,
          'verificationStatus': 'pending',
          'latitude': latitude,
          'longitude': longitude,
          'location': location,
          'serviceRadiusKm': serviceRadiusKm,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      debugPrint('Service coverage successfully saved to technicians/$uid');
    } catch (e) {
      debugPrint('UPDATE SERVICE COVERAGE FIRESTORE ERROR: $e');
      rethrow;
    }
  }

  // US-41: Save or update service pricing records
  Future<void> saveServicePricing({
    required String uid,
    required double hourlyRate,
    required double calloutFee,
    required Map<String, double> serviceRates,
  }) async {
    try {
      if (hourlyRate < 0 || !hourlyRate.isFinite) {
        throw ArgumentError('Hourly rate cannot be negative or infinite.');
      }
      if (calloutFee < 0 || !calloutFee.isFinite) {
        throw ArgumentError('Callout fee cannot be negative or infinite.');
      }
      for (final entry in serviceRates.entries) {
        if (entry.value < 0 || !entry.value.isFinite) {
          throw ArgumentError(
            'Service rate for "${entry.key}" cannot be negative.',
          );
        }
      }

      debugPrint('Saving service pricing for UID: $uid');

      final data = <String, dynamic>{
        'hourlyRate': hourlyRate,
        'calloutFee': calloutFee,
        'serviceRates': serviceRates,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection('technicians')
          .doc(uid)
          .set(data, SetOptions(merge: true));

      debugPrint('Service pricing successfully saved to technicians/$uid');
    } catch (e) {
      debugPrint('SAVE SERVICE PRICING FIRESTORE ERROR: $e');
      rethrow;
    }
  }
}
