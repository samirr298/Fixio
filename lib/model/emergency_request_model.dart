import 'package:cloud_firestore/cloud_firestore.dart';

class EmergencyDispatchException implements Exception {
  const EmergencyDispatchException({
    required this.requestId,
    required this.status,
    required this.message,
  });

  final String requestId;
  final String status;
  final String message;

  @override
  String toString() => message;
}

class EmergencyRequestModel {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String category;
  final String description;
  final double latitude;
  final double longitude;
  final String address;
  final String status;
  final String? assignedTechnicianId;
  final String? dispatchStatus;
  final double? estimatedEtaMinutes;
  final double? estimatedCostNpr;
  final DateTime? assignedAt;
  final DateTime? cancelledAt;
  final String? cancelledBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasStoredCoordinates;

  EmergencyRequestModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.category,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.status = 'pending',
    this.assignedTechnicianId,
    this.dispatchStatus,
    this.estimatedEtaMinutes,
    this.estimatedCostNpr,
    this.assignedAt,
    this.cancelledAt,
    this.cancelledBy,
    this.createdAt,
    this.updatedAt,
    this.hasStoredCoordinates = true,
  });

  bool get hasValidCoordinates =>
      hasStoredCoordinates &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'category': category,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory EmergencyRequestModel.fromMap(String id, Map<String, dynamic> map) {
    final latitude = map['latitude'];
    final longitude = map['longitude'];

    return EmergencyRequestModel(
      id: id,
      customerId: map['customerId'] is String
          ? map['customerId'] as String
          : '',
      customerName: map['customerName'] is String
          ? map['customerName'] as String
          : '',
      customerPhone: map['customerPhone'] is String
          ? map['customerPhone'] as String
          : '',
      category: map['category'] is String ? map['category'] as String : '',
      description: map['description'] is String
          ? map['description'] as String
          : '',
      latitude: latitude is num ? latitude.toDouble() : 0.0,
      longitude: longitude is num ? longitude.toDouble() : 0.0,
      address: map['address'] is String ? map['address'] as String : '',
      status: map['status'] is String ? map['status'] as String : '',
      assignedTechnicianId:
          map['assignedTechnicianId'] is String &&
              (map['assignedTechnicianId'] as String).trim().isNotEmpty
          ? map['assignedTechnicianId'] as String
          : null,
      dispatchStatus: map['dispatchStatus'] is String
          ? map['dispatchStatus'] as String
          : null,
      estimatedEtaMinutes: _parsePositiveNumber(map['estimatedEtaMinutes']),
      estimatedCostNpr: _parseNonNegativeNumber(map['estimatedCostNpr']),
      assignedAt: _parseDate(map['assignedAt']),
      cancelledAt: _parseDate(map['cancelledAt']),
      cancelledBy: map['cancelledBy'] is String
          ? map['cancelledBy'] as String
          : null,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
      hasStoredCoordinates: latitude is num && longitude is num,
    );
  }

  static double? _parsePositiveNumber(dynamic value) {
    if (value is! num || !value.isFinite || value <= 0) return null;
    return value.toDouble();
  }

  static double? _parseNonNegativeNumber(dynamic value) {
    if (value is! num || !value.isFinite || value < 0) return null;
    return value.toDouble();
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
