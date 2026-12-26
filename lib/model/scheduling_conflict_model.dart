import 'package:cloud_firestore/cloud_firestore.dart';

class SchedulingConflictModel {
  const SchedulingConflictModel({
    required this.id,
    required this.bookingId,
    required this.technicianId,
    required this.customerId,
    required this.reason,
    required this.status,
    this.proposedDateKey,
    this.proposedTime,
    this.createdAt,
    this.respondedAt,
    this.respondedBy,
  });

  final String id;
  final String bookingId;
  final String technicianId;
  final String customerId;
  final String reason;
  final String status;
  final String? proposedDateKey;
  final String? proposedTime;
  final DateTime? createdAt;
  final DateTime? respondedAt;
  final String? respondedBy;

  factory SchedulingConflictModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    return SchedulingConflictModel(
      id: id,
      bookingId: map['bookingId'] is String ? map['bookingId'] as String : '',
      technicianId: map['technicianId'] is String
          ? map['technicianId'] as String
          : '',
      customerId: map['customerId'] is String
          ? map['customerId'] as String
          : '',
      reason: map['reason'] is String ? map['reason'] as String : '',
      status: map['status'] is String ? map['status'] as String : '',
      proposedDateKey: map['proposedDateKey'] is String
          ? map['proposedDateKey'] as String
          : null,
      proposedTime: map['proposedTime'] is String
          ? map['proposedTime'] as String
          : null,
      createdAt: parseDate(map['createdAt']),
      respondedAt: parseDate(map['respondedAt']),
      respondedBy: map['respondedBy'] is String
          ? map['respondedBy'] as String
          : null,
    );
  }
}
