import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/additional_charge_model.dart';
import 'fixio_api_client.dart';

class AdditionalChargeFirestoreService {
  final FirebaseFirestore _firestore;
  final FixioApiClient? _configuredApiClient;
  final String? Function() _currentUserId;

  AdditionalChargeFirestoreService({
    FirebaseFirestore? firestore,
    FixioApiClient? apiClient,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _configuredApiClient = apiClient,
       _currentUserId =
           currentUserId ?? (() => FirebaseAuth.instance.currentUser?.uid);

  late final FixioApiClient _apiClient =
      _configuredApiClient ?? FixioApiClient();

  // Submit additional charge request from assigned technician
  Future<void> createAdditionalChargeRequest(
    AdditionalChargeModel request,
  ) async {
    final validationError = request.validate();
    if (validationError != null) {
      throw ArgumentError(validationError);
    }

    try {
      final uid = _requireCurrentUserId();
      if (request.technicianId != uid) {
        throw StateError(
          'Only the assigned technician can request additional charges.',
        );
      }
      final response = await _apiClient.post(
        '/api/additional-charges/request',
        {
          'chargeId': request.id,
          'bookingId': request.bookingId,
          'emergencyRequestId': request.emergencyRequestId,
          'description': request.description,
          'category': request.category,
          'reason': request.reason,
          'labourCostPaisa': request.labourCostPaisa,
          'materialCostPaisa': request.materialCostPaisa,
          'otherCostPaisa': request.otherCostPaisa,
          'totalAmountPaisa': request.totalAmountPaisa,
        },
      );
      if (response['status'] != 'pending' ||
          response['chargeId'] != request.id) {
        throw StateError(
          'The server did not confirm the additional charge request.',
        );
      }

      debugPrint(
        'Additional charge request ${request.id} created successfully.',
      );
    } catch (e) {
      debugPrint('CREATE ADDITIONAL CHARGE API ERROR: $e');
      rethrow;
    }
  }

  // Watch additional charge requests for a specific booking
  Stream<List<AdditionalChargeModel>> watchChargesForBooking(
    String bookingId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return _firestore
        .collection('additional_charge_requests')
        .where(
          isTechnician ? 'technicianId' : 'customerId',
          isEqualTo: participantId,
        )
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => AdditionalChargeModel.fromMap(doc.id, doc.data()))
              .where((request) => request.bookingId == bookingId)
              .toList(growable: false);
        });
  }

  // Watch additional charge requests for an emergency request
  Stream<List<AdditionalChargeModel>> watchChargesForEmergency(
    String emergencyRequestId, {
    required String participantId,
    required bool isTechnician,
  }) {
    return _firestore
        .collection('additional_charge_requests')
        .where(
          isTechnician ? 'technicianId' : 'customerId',
          isEqualTo: participantId,
        )
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => AdditionalChargeModel.fromMap(doc.id, doc.data()))
              .where(
                (request) => request.emergencyRequestId == emergencyRequestId,
              )
              .toList(growable: false);
        });
  }

  // Watch additional charge requests for customer
  Stream<List<AdditionalChargeModel>> watchChargesForCustomer(
    String customerId,
  ) {
    return _firestore
        .collection('additional_charge_requests')
        .where('customerId', isEqualTo: customerId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return AdditionalChargeModel.fromMap(doc.id, doc.data());
          }).toList();
        });
  }

  // Customer responds: Approve or Reject
  Future<void> respondToChargeRequest({
    required String requestId,
    required String status, // 'approved' or 'rejected'
    required String customerId,
  }) async {
    try {
      final uid = _requireCurrentUserId();
      if (customerId != uid) {
        throw StateError(
          'Only the signed-in customer can respond to this charge request.',
        );
      }
      if (status != 'approved' && status != 'rejected') {
        throw ArgumentError(
          'A charge request can only be approved or rejected.',
        );
      }
      final response = await _apiClient.post(
        '/api/additional-charges/respond',
        {'requestId': requestId, 'status': status},
      );
      if (response['status'] != status || response['chargeId'] != requestId) {
        throw StateError('The server did not confirm your charge decision.');
      }
    } catch (e) {
      debugPrint('RESPOND TO CHARGE API ERROR: $e');
      rethrow;
    }
  }

  // Technician cancels a pending request
  Future<void> cancelChargeRequest({
    required String requestId,
    required String technicianId,
  }) async {
    try {
      final uid = _requireCurrentUserId();
      if (technicianId != uid) {
        throw StateError(
          'Only the signed-in assigned technician can cancel this request.',
        );
      }
      final response = await _apiClient.post('/api/additional-charges/cancel', {
        'requestId': requestId,
      });
      if (response['status'] != 'cancelled' ||
          response['chargeId'] != requestId) {
        throw StateError('The server did not confirm charge cancellation.');
      }
    } catch (e) {
      debugPrint('CANCEL CHARGE API ERROR: $e');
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
