import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/emergency_request_model.dart';
import '../model/emergency_technician_location.dart';

class EmergencyFirestoreService {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions? _configuredFunctions;
  final String? Function() _currentUserId;

  EmergencyFirestoreService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _configuredFunctions = functions,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  FirebaseFunctions get _functions =>
      _configuredFunctions ?? FirebaseFunctions.instance;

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

      final docRef = _firestore.collection('emergency_requests').doc();
      final data = request.toMap();
      data['customerId'] = uid;
      data['status'] = 'pending';
      data['assignedTechnicianId'] = null;
      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();
      await docRef.set(data);
      return docRef.id;
    } catch (e) {
      debugPrint('CREATE EMERGENCY REQUEST ERROR: $e');
      rethrow;
    }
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

    final result = await _functions
        .httpsCallable('requestEmergencyDispatch')
        .call({'requestId': requestId});
    final data = result.data;
    if (data is! Map || data['status'] is! String) {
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
    final result = await _functions
        .httpsCallable('updateEmergencyJobStatus')
        .call({'requestId': requestId, 'status': status});
    final data = result.data;
    if (data is! Map || data['status'] != status) {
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
    final result = await _functions
        .httpsCallable('updateEmergencyTechnicianLocation')
        .call({
          'requestId': requestId,
          'latitude': latitude,
          'longitude': longitude,
        });
    final data = result.data;
    if (data is! Map || data['updated'] != true) {
      throw StateError('The location update was not confirmed by the backend.');
    }
  }

  Future<void> stopEmergencyTechnicianLocationSharing(String requestId) async {
    _requireCurrentUserId();
    if (requestId.trim().isEmpty) {
      throw ArgumentError('An emergency request ID is required.');
    }
    final result = await _functions
        .httpsCallable('stopEmergencyTechnicianLocationSharing')
        .call({'requestId': requestId});
    final data = result.data;
    if (data is! Map || data['stopped'] != true) {
      throw StateError('The location stop was not confirmed by the backend.');
    }
  }

  // Customers may cancel only their own pending, unassigned requests.
  Future<void> updateEmergencyStatus(String requestId, String status) async {
    try {
      final uid = _requireCurrentUserId();
      if (requestId.trim().isEmpty) {
        throw ArgumentError('An emergency request ID is required.');
      }
      if (status != 'cancelled') {
        throw StateError('Customers may only cancel emergency requests.');
      }

      final requestRef = _firestore
          .collection('emergency_requests')
          .doc(requestId);
      final snapshot = await requestRef.get();
      final request = snapshot.data();
      if (!snapshot.exists || request == null) {
        throw StateError('Emergency request was not found.');
      }
      if (request['customerId'] != uid ||
          request['status'] != 'pending' ||
          request['assignedTechnicianId'] != null) {
        throw StateError(
          'Only the owner may cancel a pending, unassigned emergency request.',
        );
      }

      await requestRef.update({'status': 'cancelled'});
    } catch (e) {
      debugPrint('UPDATE EMERGENCY STATUS ERROR: $e');
      rethrow;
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
