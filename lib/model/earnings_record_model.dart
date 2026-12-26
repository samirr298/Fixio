import 'package:cloud_firestore/cloud_firestore.dart';

class EarningsRecordModel {
  final String id;
  final String technicianId;
  final String bookingId;
  final String jobType;
  final String serviceTitle;
  final double grossAmount;
  final double platformFee;
  final double netAmount;
  final String paymentStatus; // 'completed', 'pending', 'refunded', 'failed'
  final String
  paymentMethod; // 'Credit Card', 'Digital Wallet', 'Cash on Completion'
  final DateTime completedAt;
  final String? notes;

  EarningsRecordModel({
    required this.id,
    required this.technicianId,
    required this.bookingId,
    this.jobType = 'booking',
    required this.serviceTitle,
    required this.grossAmount,
    required this.platformFee,
    required this.netAmount,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.completedAt,
    this.notes,
  });

  bool get isCompleted =>
      paymentStatus.toLowerCase() == 'completed' ||
      paymentStatus.toLowerCase() == 'paid';
  bool get isCashConfirmed => paymentStatus.toLowerCase() == 'cash_confirmed';
  bool get isPaid => isCompleted || isCashConfirmed;
  bool get isPending => paymentStatus.toLowerCase() == 'pending';
  bool get isRefunded => paymentStatus.toLowerCase() == 'refunded';
  bool get isFailed => paymentStatus.toLowerCase() == 'failed';

  bool get isElectronicPayment {
    final method = paymentMethod.toLowerCase();
    return method.contains('wallet') ||
        method.contains('card') ||
        method.contains('esewa') ||
        method.contains('online') ||
        method.contains('digital');
  }

  bool get canConfirmCash => isPending && !isElectronicPayment;

  Map<String, dynamic> toMap() {
    return {
      'technicianId': technicianId,
      'bookingId': bookingId,
      if (jobType != 'booking') 'jobType': jobType,
      'serviceTitle': serviceTitle,
      'grossAmount': grossAmount,
      'platformFee': platformFee,
      'netAmount': netAmount,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      'completedAt': Timestamp.fromDate(completedAt),
      if (notes != null) 'notes': notes,
    };
  }

  factory EarningsRecordModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parsedDate;
    final dateVal = map['completedAt'];
    if (dateVal is Timestamp) {
      parsedDate = dateVal.toDate();
    } else if (dateVal is String) {
      parsedDate = DateTime.tryParse(dateVal) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final gross = (map['grossAmount'] ?? 0.0).toDouble();
    final fee = (map['platformFee'] ?? 0.0).toDouble();
    final net = (map['netAmount'] ?? (gross - fee)).toDouble();

    return EarningsRecordModel(
      id: id,
      technicianId: map['technicianId'] ?? '',
      bookingId: map['bookingId'] ?? '',
      jobType: map['jobType'] ?? 'booking',
      serviceTitle: map['serviceTitle'] ?? 'Completed Service',
      grossAmount: gross,
      platformFee: fee,
      netAmount: net,
      paymentStatus: map['paymentStatus'] ?? 'completed',
      paymentMethod: map['paymentMethod'] ?? 'Credit Card',
      completedAt: parsedDate,
      notes: map['notes'],
    );
  }
}
