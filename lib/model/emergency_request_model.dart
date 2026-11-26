import 'package:cloud_firestore/cloud_firestore.dart';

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
  final String
  status; // 'pending', 'assigned', 'en_route', 'completed', 'cancelled'
  final String? assignedTechnicianId;
  final double estimatedEtaMinutes;
  final double estimatedCostNpr;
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
    this.estimatedEtaMinutes = 15.0,
    this.estimatedCostNpr = 1500.0,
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
      'assignedTechnicianId': assignedTechnicianId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory EmergencyRequestModel.fromMap(String id, Map<String, dynamic> map) {
    final latitude = map['latitude'];
    final longitude = map['longitude'];

    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return EmergencyRequestModel(
      id: id,
      customerId: map['customerId'] ?? '',
      customerName: map['customerName'] ?? 'Customer',
      customerPhone: map['customerPhone'] ?? '',
      category: map['category'] ?? 'Emergency General',
      description: map['description'] ?? '',
      latitude: latitude is num ? latitude.toDouble() : 0.0,
      longitude: longitude is num ? longitude.toDouble() : 0.0,
      address: map['address'] ?? '',
      status: map['status'] ?? 'pending',
      assignedTechnicianId: map['assignedTechnicianId'],
      estimatedEtaMinutes: (map['estimatedEtaMinutes'] ?? 15.0).toDouble(),
      estimatedCostNpr: (map['estimatedCostNpr'] ?? 1500.0).toDouble(),
      createdAt: map['createdAt'] != null ? parseDate(map['createdAt']) : null,
      updatedAt: map['updatedAt'] != null ? parseDate(map['updatedAt']) : null,
      hasStoredCoordinates: latitude is num && longitude is num,
    );
  }
}
