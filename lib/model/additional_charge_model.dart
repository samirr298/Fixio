import 'package:cloud_firestore/cloud_firestore.dart';

enum AdditionalChargeStatus {
  pending,
  approved,
  rejected,
  cancelled,
}

class AdditionalChargeModel {
  final String id;
  final String? bookingId;
  final String? emergencyRequestId;
  final String customerId;
  final String technicianId;
  final String technicianName;
  final String description;
  final String category;
  final String reason;
  final double labourCost;
  final double materialCost;
  final double otherCost;
  final double totalAmount;
  final double originalBookingAmount;
  final String? attachmentUrl;
  final AdditionalChargeStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? respondedAt;
  final String? respondedBy;

  AdditionalChargeModel({
    required this.id,
    this.bookingId,
    this.emergencyRequestId,
    required this.customerId,
    required this.technicianId,
    required this.technicianName,
    required this.description,
    this.category = 'Parts & Labour Extension',
    required this.reason,
    required this.labourCost,
    required this.materialCost,
    required this.otherCost,
    required this.totalAmount,
    required this.originalBookingAmount,
    this.attachmentUrl,
    this.status = AdditionalChargeStatus.pending,
    required this.createdAt,
    this.updatedAt,
    this.respondedAt,
    this.respondedBy,
  }) {
    if (bookingId == null && emergencyRequestId == null) {
      throw ArgumentError(
          'Request must belong to exactly one booking or emergency request.');
    }
  }

  static double calculateTotal(double labour, double material, double other) {
    return (labour >= 0 ? labour : 0) +
        (material >= 0 ? material : 0) +
        (other >= 0 ? other : 0);
  }

  String? validate() {
    if (description.trim().isEmpty) {
      return 'Additional work description is required.';
    }
    if (reason.trim().isEmpty) {
      return 'Reason for additional charges is required.';
    }
    if (labourCost < 0 || materialCost < 0 || otherCost < 0) {
      return 'Cost amounts cannot be negative.';
    }
    if (totalAmount <= 0) {
      return 'Total additional amount must be greater than zero.';
    }
    if (totalAmount > 50000) {
      return 'Additional charge exceeds maximum allowed limit (Rs. 50,000).';
    }
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bookingId': bookingId,
      'emergencyRequestId': emergencyRequestId,
      'customerId': customerId,
      'technicianId': technicianId,
      'technicianName': technicianName,
      'description': description,
      'category': category,
      'reason': reason,
      'labourCost': labourCost,
      'materialCost': materialCost,
      'otherCost': otherCost,
      'totalAmount': totalAmount,
      'originalBookingAmount': originalBookingAmount,
      'attachmentUrl': attachmentUrl,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'respondedAt': respondedAt != null ? Timestamp.fromDate(respondedAt!) : null,
      'respondedBy': respondedBy,
    };
  }

  factory AdditionalChargeModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    AdditionalChargeStatus parseStatus(String? statusStr) {
      switch (statusStr?.toLowerCase().trim()) {
        case 'approved':
          return AdditionalChargeStatus.approved;
        case 'rejected':
          return AdditionalChargeStatus.rejected;
        case 'cancelled':
          return AdditionalChargeStatus.cancelled;
        case 'pending':
        default:
          return AdditionalChargeStatus.pending;
      }
    }

    final labour = (map['labourCost'] ?? 0.0).toDouble();
    final material = (map['materialCost'] ?? 0.0).toDouble();
    final other = (map['otherCost'] ?? 0.0).toDouble();
    final computedTotal = calculateTotal(labour, material, other);

    return AdditionalChargeModel(
      id: id,
      bookingId: map['bookingId'] as String?,
      emergencyRequestId: map['emergencyRequestId'] as String?,
      customerId: map['customerId'] as String? ?? '',
      technicianId: map['technicianId'] as String? ?? '',
      technicianName: map['technicianName'] as String? ?? 'Technician',
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? 'Parts & Labour Extension',
      reason: map['reason'] as String? ?? '',
      labourCost: labour,
      materialCost: material,
      otherCost: other,
      totalAmount: (map['totalAmount'] ?? computedTotal).toDouble(),
      originalBookingAmount: (map['originalBookingAmount'] ?? 0.0).toDouble(),
      attachmentUrl: map['attachmentUrl'] as String?,
      status: parseStatus(map['status'] as String?),
      createdAt: parseTimestamp(map['createdAt']),
      updatedAt: map['updatedAt'] != null ? parseTimestamp(map['updatedAt']) : null,
      respondedAt: map['respondedAt'] != null ? parseTimestamp(map['respondedAt']) : null,
      respondedBy: map['respondedBy'] as String?,
    );
  }
}
