import 'package:cloud_firestore/cloud_firestore.dart';

class EmergencyTechnicianLocation {
  final String requestId;
  final String technicianId;
  final double latitude;
  final double longitude;
  final DateTime? updatedAt;
  final DateTime? expiresAt;

  const EmergencyTechnicianLocation({
    required this.requestId,
    required this.technicianId,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    required this.expiresAt,
  });

  bool get hasValidCoordinates =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  bool isFreshAt(DateTime now) =>
      hasValidCoordinates &&
      expiresAt != null &&
      expiresAt!.isAfter(now) &&
      updatedAt != null &&
      !updatedAt!.isAfter(now) &&
      now.difference(updatedAt!) < const Duration(minutes: 2);

  factory EmergencyTechnicianLocation.fromMap(Map<String, dynamic> map) {
    final latitude = map['latitude'];
    final longitude = map['longitude'];
    return EmergencyTechnicianLocation(
      requestId: map['requestId'] is String ? map['requestId'] as String : '',
      technicianId: map['technicianId'] is String
          ? map['technicianId'] as String
          : '',
      latitude: latitude is num ? latitude.toDouble() : double.nan,
      longitude: longitude is num ? longitude.toDouble() : double.nan,
      updatedAt: _parseDate(map['updatedAt']),
      expiresAt: _parseDate(map['expiresAt']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
