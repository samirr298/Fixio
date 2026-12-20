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
  final String status; // 'pending', 'assigned', 'en_route', 'completed', 'cancelled'
  final String? assignedTechnicianId;
  final double estimatedEtaMinutes;
  final double estimatedCostNpr;
  final DateTime? createdAt;

  EmergencyRequestModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.category,
    required this.description,
    this.latitude = 27.7172,
    this.longitude = 85.3240,
    required this.address,
    this.status = 'pending',
    this.assignedTechnicianId,
    this.estimatedEtaMinutes = 15.0,
    this.estimatedCostNpr = 1500.0,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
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
      'estimatedEtaMinutes': estimatedEtaMinutes,
      'estimatedCostNpr': estimatedCostNpr,
    };
    if (createdAt != null) {
      map['createdAt'] = Timestamp.fromDate(createdAt!);
    }
    return map;
  }

  factory EmergencyRequestModel.fromMap(String id, Map<String, dynamic> map) {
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
      latitude: (map['latitude'] ?? 27.7172).toDouble(),
      longitude: (map['longitude'] ?? 85.3240).toDouble(),
      address: map['address'] ?? 'Kathmandu Valley',
      status: map['status'] ?? 'pending',
      assignedTechnicianId: map['assignedTechnicianId'],
      estimatedEtaMinutes: (map['estimatedEtaMinutes'] ?? 15.0).toDouble(),
      estimatedCostNpr: (map['estimatedCostNpr'] ?? 1500.0).toDouble(),
      createdAt: map['createdAt'] != null ? parseDate(map['createdAt']) : null,
    );
  }
}
