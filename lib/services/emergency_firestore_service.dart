import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/emergency_request_model.dart';
import '../model/emergency_technician_location.dart';
import '../utils/emergency_category_mapper.dart';
import 'fixio_api_client.dart';

String _normalizedEmergencyDescription(String description) =>
    description.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

double _emergencyDistanceKm(
  double latitudeA,
  double longitudeA,
  double latitudeB,
  double longitudeB,
) {
  const earthRadiusKm = 6371.0;
  final latitudeDifference = (latitudeB - latitudeA) * math.pi / 180;
  final longitudeDifference = (longitudeB - longitudeA) * math.pi / 180;
  final haversine =
      math.pow(math.sin(latitudeDifference / 2), 2) +
      math.cos(latitudeA * math.pi / 180) *
          math.cos(latitudeB * math.pi / 180) *
          math.pow(math.sin(longitudeDifference / 2), 2);
  final boundedHaversine = haversine.clamp(0.0, 1.0);
  return earthRadiusKm *
      2 *
      math.atan2(math.sqrt(boundedHaversine), math.sqrt(1 - boundedHaversine));
}

class EmergencyFirestoreService {
  final FirebaseFirestore _firestore;
  final FixioApiClient? _configuredApiClient;
  final String? Function() _currentUserId;

  EmergencyFirestoreService({
    FirebaseFirestore? firestore,
    FixioApiClient? apiClient,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _configuredApiClient = apiClient,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  late final FixioApiClient _apiClient =
      _configuredApiClient ?? FixioApiClient();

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
      if (EmergencyCategoryMapper.mapCategoryToServiceId(request.category) ==
          null) {
        throw ArgumentError(
          'This emergency category is not supported for technician dispatch.',
        );
      }

      if (request.id.trim().isEmpty || request.id.contains('/')) {
        throw ArgumentError('A valid emergency request ID is required.');
      }

      final collection = _firestore.collection('emergency_requests');
      final duplicateId = await _findMatchingPendingEmergency(uid, request);
      final docRef = duplicateId == null
          ? collection.doc(request.id)
          : collection.doc(duplicateId);
      final data = request.toMap();
      data['customerId'] = uid;
      data['status'] = 'pending';
      data['assignedTechnicianId'] = null;
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();
      if (duplicateId == null) {
        await docRef.set(data);
      }
      if (_configuredApiClient != null) {
        try {
          final dispatch = await _apiClient.post('/api/emergency/dispatch', {
            'requestId': docRef.id,
          });
          final status = dispatch['status'];
          if (status == 'assigned') return docRef.id;
          final message = status == 'no_eligible_technician'
              ? 'Emergency saved, but no nearby technician currently meets the approval, availability, service, and coverage requirements.'
              : status == 'unsupported_category'
              ? 'Emergency saved, but this category cannot be dispatched.'
              : status == 'invalid_request'
              ? 'Emergency saved, but the request location or details could not be used for dispatch.'
              : 'Emergency saved, but dispatch did not confirm assignment (status: ${status ?? 'unknown'}).';
          throw EmergencyDispatchException(
            requestId: docRef.id,
            status: status is String ? status : 'unknown',
            message: message,
          );
        } catch (error) {
          debugPrint('AUTOMATIC EMERGENCY DISPATCH ERROR: $error');
          if (error is EmergencyDispatchException) rethrow;
          rethrow;
        }
      }
      return docRef.id;
    } catch (e) {
      debugPrint('CREATE EMERGENCY REQUEST ERROR: $e');
      rethrow;
    }
  }

  Future<String?> _findMatchingPendingEmergency(
    String uid,
    EmergencyRequestModel request,
  ) async {
    final serviceId = EmergencyCategoryMapper.mapCategoryToServiceId(
      request.category,
    );
    if (serviceId == null) return null;

    final description = _normalizedEmergencyDescription(request.description);
    final snapshot = await _firestore
        .collection('emergency_requests')
        .where('customerId', isEqualTo: uid)
        .get();
    String? matchingId;
    for (final document in snapshot.docs) {
      final data = document.data();
      if (data['status'] != 'pending' ||
          data['assignedTechnicianId'] != null ||
          EmergencyCategoryMapper.mapCategoryToServiceId(
                data['category'] is String ? data['category'] as String : '',
              ) !=
              serviceId ||
          _normalizedEmergencyDescription(
                data['description'] is String
                    ? data['description'] as String
                    : '',
              ) !=
              description) {
        continue;
      }

      final latitude = data['latitude'];
      final longitude = data['longitude'];
      if (latitude is! num || longitude is! num) continue;
      if (_emergencyDistanceKm(
            request.latitude,
            request.longitude,
            latitude.toDouble(),
            longitude.toDouble(),
          ) <=
          0.15) {
        matchingId = document.id;
        break;
      }
    }
    return matchingId;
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
        });
  }

  Stream<EmergencyRequestModel?> watchCustomerEmergencyRequest(
    String requestId,
  ) {
    final uid = _currentUserId();
    if (uid == null || uid.trim().isEmpty) {
      return Stream.error(StateError('Authentication is required.'));
    }
    if (requestId.trim().isEmpty) {
      return Stream.error(
        ArgumentError('An emergency request ID is required.'),
      );
    }

    return _firestore
        .collection('emergency_requests')
        .doc(requestId)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (!snapshot.exists || data == null) return null;

          final request = EmergencyRequestModel.fromMap(snapshot.id, data);
          if (request.customerId != uid) {
            throw StateError(
              'Cannot access another customer\'s emergency request.',
            );
          }
          return request;
        });
  }

  Stream<List<EmergencyRequestModel>> watchTechnicianEmergencyRequests(
    String technicianId,
  ) {
    final uid = _requireCurrentUserId();
    if (technicianId != uid) {
      return Stream.error(
        StateError('Cannot read another technician\'s emergency assignments.'),
      );
    }

    return _firestore
        .collection('emergency_requests')
        .where('assignedTechnicianId', isEqualTo: technicianId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => EmergencyRequestModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<EmergencyTechnicianLocation?> watchEmergencyTechnicianLocation(
    String requestId,
  ) {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      return Stream.error(
        ArgumentError('An emergency request ID is required.'),
      );
    }

    return _firestore
        .collection('emergency_requests')
        .doc(requestId)
        .collection('tracking')
        .doc('latest')
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (!snapshot.exists || data == null) return null;
          final location = EmergencyTechnicianLocation.fromMap(data);
          if (location.requestId != requestId) {
            throw StateError(
              'The tracking location does not match the request.',
            );
          }
          return location;
        });
  }

  Future<String> retryEmergencyDispatch(String requestId) async {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }

    final data = await _apiClient.post('/api/emergency/dispatch', {
      'requestId': requestId,
    });
    if (data['status'] is! String) {
      throw StateError('The dispatch service returned an invalid response.');
    }
    return data['status'] as String;
  }

  Future<void> updateEmergencyJobStatus(String requestId, String status) async {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    if (!const {
      'accepted',
      'en_route',
      'arrived',
      'completed',
    }.contains(status)) {
      throw ArgumentError('The emergency job status is invalid.');
    }
    final data = await _apiClient.post('/api/emergency/status', {
      'requestId': requestId,
      'status': status,
    });
    if (data['status'] != status) {
      throw StateError('The emergency status update was not confirmed.');
    }
  }

  Future<void> updateEmergencyTechnicianLocation(
    String requestId,
    double latitude,
    double longitude,
  ) async {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('A valid GPS coordinate is required.');
    }
    final data = await _apiClient.post('/api/emergency/location', {
      'requestId': requestId,
      'latitude': latitude,
      'longitude': longitude,
    });
    if (data['updated'] != true) {
      throw StateError('The location update was not confirmed by the backend.');
    }
  }

  Future<void> stopEmergencyTechnicianLocationSharing(String requestId) async {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    final data = await _apiClient.post('/api/emergency/location/stop', {
      'requestId': requestId,
    });
    if (data['stopped'] != true) {
      throw StateError('The location stop was not confirmed by the backend.');
    }
  }

  // Customers may cancel only their own pending, unassigned requests.
  Future<void> updateEmergencyStatus(String requestId, String status) async {
    if (status != 'cancelled') {
      throw StateError('Customers may only cancel emergency requests.');
    }
    final uid = _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    final ref = _firestore.collection('emergency_requests').doc(requestId);
    final snapshot = await ref.get();
    final request = snapshot.data();
    if (!snapshot.exists || request == null) {
      throw StateError('Emergency request was not found.');
    }
    if (request['customerId'] != uid) {
      throw StateError('Only the request owner can cancel it.');
    }
    if (request['status'] == 'completed' || request['status'] == 'cancelled') {
      throw StateError('This emergency request cannot be cancelled.');
    }
    if (request['assignedTechnicianId'] == null &&
        request['status'] == 'pending') {
      try {
        await ref.update({
          'status': 'cancelled',
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return;
      } on FirebaseException catch (error) {
        debugPrint('PENDING EMERGENCY CANCELLATION ERROR: ${error.code}');
        rethrow;
      }
    }
    final data = await _apiClient.post('/api/emergency/cancel', {
      'requestId': requestId,
    });
    if (data['status'] != 'cancelled') {
      throw StateError('The cancellation was not confirmed.');
    }
  }

  // US-26: Escalate Delayed Request to Emergency Supervisor
  Future<void> escalateEmergencyRequest({
    required String requestId,
    required String reason,
    required String resolution,
    String? notes,
  }) async {
    try {
      if (requestId.trim().isEmpty) {
        throw ArgumentError('An emergency request ID is required.');
      }
      final docRef = _firestore.collection('emergency_requests').doc(requestId);
      final docSnap = await docRef.get();

      final data = <String, dynamic>{
        'status': 'escalated',
        'escalationReason': reason,
        'escalationResolution': resolution,
        'escalationNotes': notes ?? '',
        'escalatedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (docSnap.exists) {
        await docRef.update(data);
      } else {
        await docRef.set(data, SetOptions(merge: true));
      }

      await _firestore.collection('escalations').add({
        'requestId': requestId,
        'customerId': _currentUserId() ?? 'anonymous',
        'reason': reason,
        'resolution': resolution,
        'notes': notes ?? '',
        'status': 'Priority Supervisor Audit Active',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('ESCALATE EMERGENCY REQUEST FIRESTORE ERROR: $e');
    }
  }

  // US-25: Submit Emergency Service Rating & Feedback
  Future<void> submitEmergencyRating({
    required String requestId,
    required String technicianId,
    required int stars,
    required List<String> compliments,
    String? reviewText,
    int tipAmount = 0,
  }) async {
    try {
      if (requestId.trim().isEmpty) {
        throw ArgumentError('An emergency request ID is required.');
      }
      final uid = _currentUserId();

      await _firestore.collection('ratings').add({
        'requestId': requestId,
        'customerId': uid,
        'technicianId': technicianId,
        'stars': stars,
        'compliments': compliments,
        'reviewText': reviewText ?? '',
        'tipAmount': tipAmount,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final docRef = _firestore.collection('emergency_requests').doc(requestId);
      final docSnap = await docRef.get();
      if (docSnap.exists) {
        await docRef.update({
          'isRated': true,
          'rating': stars,
          'status': 'completed',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('SUBMIT EMERGENCY RATING FIRESTORE ERROR: $e');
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
