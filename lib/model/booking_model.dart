import 'package:cloud_firestore/cloud_firestore.dart';

class BookingModel {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String serviceId;
  final String serviceTitle;
  final String category;
  final String description;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime appointmentDate;
  final String appointmentTime;
  final String status; // 'pending', 'assigned', 'accepted', 'completed', 'cancelled'
  final String? assignedTechnicianId;
  final bool isEmergency;
  final String payoutRate;
  final double estimatedTotalNpr;
  final DateTime? createdAt;

  BookingModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.serviceId,
    required this.serviceTitle,
    required this.category,
    required this.description,
    required this.address,
    this.latitude = 27.7172,
    this.longitude = 85.3240,
    required this.appointmentDate,
    required this.appointmentTime,
    this.status = 'pending',
    this.assignedTechnicianId,
    this.isEmergency = false,
    this.payoutRate = 'Rs. 500 / hr',
    this.estimatedTotalNpr = 500.0,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'serviceId': serviceId,
      'serviceTitle': serviceTitle,
      'category': category,
      'description': description,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'appointmentDate': Timestamp.fromDate(appointmentDate),
      'appointmentTime': appointmentTime,
      'status': status,
      'assignedTechnicianId': assignedTechnicianId,
      'isEmergency': isEmergency,
      'payoutRate': payoutRate,
      'estimatedTotalNpr': estimatedTotalNpr,
    };
    if (createdAt != null) {
      map['createdAt'] = Timestamp.fromDate(createdAt!);
    }
    return map;
  }

  factory BookingModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return BookingModel(
      id: id,
      customerId: map['customerId'] ?? '',
      customerName: map['customerName'] ?? 'Customer',
      customerPhone: map['customerPhone'] ?? '',
      serviceId: map['serviceId'] ?? '',
      serviceTitle: map['serviceTitle'] ?? 'Home Maintenance Service',
      category: map['category'] ?? 'General',
      description: map['description'] ?? '',
      address: map['address'] ?? 'Kathmandu Valley',
      latitude: (map['latitude'] ?? 27.7172).toDouble(),
      longitude: (map['longitude'] ?? 85.3240).toDouble(),
      appointmentDate: parseDate(map['appointmentDate']),
      appointmentTime: map['appointmentTime'] ?? '10:00 AM',
      status: map['status'] ?? 'pending',
      assignedTechnicianId: map['assignedTechnicianId'],
      isEmergency: map['isEmergency'] ?? false,
      payoutRate: map['payoutRate'] ?? 'Rs. 500 / hr',
      estimatedTotalNpr: (map['estimatedTotalNpr'] ?? 500.0).toDouble(),
      createdAt: map['createdAt'] != null ? parseDate(map['createdAt']) : null,
    );
  }
}
