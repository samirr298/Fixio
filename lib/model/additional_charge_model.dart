import 'package:cloud_firestore/cloud_firestore.dart';

enum AdditionalChargeStatus { pending, approved, rejected, cancelled }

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
    final hasBooking = bookingId?.trim().isNotEmpty == true;
    final hasEmergency = emergencyRequestId?.trim().isNotEmpty == true;
    if (hasBooking == hasEmergency) {
      throw ArgumentError(
        'Request must belong to exactly one booking or emergency request.',
      );
    }
  }

  static double calculateTotal(double labour, double material, double other) {
    return labour + material + other;
  }

  static int? _toPaisa(double npr) {
    if (!npr.isFinite) return null;
    final scaled = npr * 100;
    if (!scaled.isFinite) return null;
    final rounded = scaled.round();
    if ((scaled - rounded).abs() > 0.000001 ||
        rounded.abs() > 9007199254740991) {
      return null;
    }
    return rounded;
  }

  static double _nprFromMap(
    Map<String, dynamic> map,
    String paisaKey,
    String legacyNprKey, {
    double fallback = 0,
  }) {
    final paisa = map[paisaKey];
    if (paisa is int && paisa.abs() <= 9007199254740991) {
      return paisa / 100;
    }
    if (!map.containsKey(paisaKey)) {
      final legacyNpr = map[legacyNprKey];
      if (legacyNpr is num && legacyNpr.isFinite) {
        return legacyNpr.toDouble();
      }
    }
    return fallback;
  }

  int get labourCostPaisa => _toPaisa(labourCost)!;
  int get materialCostPaisa => _toPaisa(materialCost)!;
  int get otherCostPaisa => _toPaisa(otherCost)!;
  int get totalAmountPaisa => _toPaisa(totalAmount)!;
  int get originalBookingAmountPaisa => _toPaisa(originalBookingAmount)!;

  String? validate() {
    if (id.trim().isEmpty || id.contains('/')) {
      return 'A valid additional charge request ID is required.';
    }
    if (customerId.trim().isEmpty || technicianId.trim().isEmpty) {
      return 'Customer and technician are required.';
    }
    if (description.trim().isEmpty) {
      return 'Additional work description is required.';
    }
    if (reason.trim().isEmpty) {
      return 'Reason for additional charges is required.';
    }
    final costsPaisa = [
      _toPaisa(labourCost),
      _toPaisa(materialCost),
      _toPaisa(otherCost),
    ];
    if (costsPaisa.any((cost) => cost == null || cost < 0)) {
      return 'Costs cannot be negative and may have at most two decimal places.';
    }
    final originalAmountPaisa = _toPaisa(originalBookingAmount);
    if (originalAmountPaisa == null || originalAmountPaisa < 0) {
      return 'Original booking amount must be a safe non-negative NPR amount with at most two decimal places.';
    }
    final chargeAmountPaisa = _toPaisa(totalAmount);
    if (chargeAmountPaisa == null) {
      return 'The additional amount must use no more than two decimal places.';
    }
    if (chargeAmountPaisa <= 0) {
      return 'Total additional amount must be greater than zero.';
    }
    if (chargeAmountPaisa > 5000000) {
      return 'Additional charge exceeds maximum allowed limit (NPR 50,000).';
    }
    if (chargeAmountPaisa !=
        costsPaisa.fold<int>(
          0,
          (runningTotal, amount) => runningTotal + amount!,
        )) {
      return 'Total additional amount must match the cost breakdown.';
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
      'labourCostPaisa': labourCostPaisa,
      'materialCostPaisa': materialCostPaisa,
      'otherCostPaisa': otherCostPaisa,
      'totalAmountPaisa': totalAmountPaisa,
      'originalBookingAmountPaisa': originalBookingAmountPaisa,
      'currency': 'NPR',
      'attachmentUrl': attachmentUrl,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'respondedAt': respondedAt != null
          ? Timestamp.fromDate(respondedAt!)
          : null,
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

    final labour = _nprFromMap(map, 'labourCostPaisa', 'labourCost');
    final material = _nprFromMap(map, 'materialCostPaisa', 'materialCost');
    final other = _nprFromMap(map, 'otherCostPaisa', 'otherCost');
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
      totalAmount: _nprFromMap(
        map,
        'totalAmountPaisa',
        'totalAmount',
        fallback: computedTotal,
      ),
      originalBookingAmount: _nprFromMap(
        map,
        'originalBookingAmountPaisa',
        'originalBookingAmount',
      ),
      attachmentUrl: map['attachmentUrl'] as String?,
      status: parseStatus(map['status'] as String?),
      createdAt: parseTimestamp(map['createdAt']),
      updatedAt: map['updatedAt'] != null
          ? parseTimestamp(map['updatedAt'])
          : null,
      respondedAt: map['respondedAt'] != null
          ? parseTimestamp(map['respondedAt'])
          : null,
      respondedBy: map['respondedBy'] as String?,
    );
  }
}
