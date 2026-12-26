import 'package:cloud_firestore/cloud_firestore.dart';

class WithdrawalRequestModel {
  final String id;
  final String technicianId;
  final double requestedAmount;
  final String currency;
  final String payoutMethod; // 'Bank Transfer', 'Digital Wallet', 'Direct Deposit'
  final String accountHolderName;
  final String bankOrProviderName;
  final String maskedAccountIdentifier;
  final String status; // 'pending', 'processing', 'paid', 'rejected'
  final DateTime requestedAt;
  final DateTime? updatedAt;
  final DateTime? processedAt;
  final String? rejectionReason;
  final String? transactionReference;

  WithdrawalRequestModel({
    required this.id,
    required this.technicianId,
    required this.requestedAmount,
    this.currency = 'USD',
    required this.payoutMethod,
    required this.accountHolderName,
    required this.bankOrProviderName,
    required this.maskedAccountIdentifier,
    this.status = 'pending',
    required this.requestedAt,
    this.updatedAt,
    this.processedAt,
    this.rejectionReason,
    this.transactionReference,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isProcessing => status.toLowerCase() == 'processing';
  bool get isPaid => status.toLowerCase() == 'paid';
  bool get isRejected => status.toLowerCase() == 'rejected';

  // Amount is reserved if pending or processing or paid
  bool get isReserved => isPending || isProcessing || isPaid;

  Map<String, dynamic> toMap() {
    return {
      'technicianId': technicianId,
      'requestedAmount': requestedAmount,
      'currency': currency,
      'payoutMethod': payoutMethod,
      'accountHolderName': accountHolderName,
      'bankOrProviderName': bankOrProviderName,
      'maskedAccountIdentifier': maskedAccountIdentifier,
      'status': status,
      'requestedAt': Timestamp.fromDate(requestedAt),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      if (processedAt != null) 'processedAt': Timestamp.fromDate(processedAt!),
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (transactionReference != null) 'transactionReference': transactionReference,
    };
  }

  factory WithdrawalRequestModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return WithdrawalRequestModel(
      id: id,
      technicianId: map['technicianId'] ?? '',
      requestedAmount: (map['requestedAmount'] ?? 0.0).toDouble(),
      currency: map['currency'] ?? 'USD',
      payoutMethod: map['payoutMethod'] ?? 'Bank Transfer',
      accountHolderName: map['accountHolderName'] ?? '',
      bankOrProviderName: map['bankOrProviderName'] ?? '',
      maskedAccountIdentifier: map['maskedAccountIdentifier'] ?? '•••• ****',
      status: map['status'] ?? 'pending',
      requestedAt: parseDate(map['requestedAt']),
      updatedAt: map['updatedAt'] != null ? parseDate(map['updatedAt']) : null,
      processedAt: map['processedAt'] != null ? parseDate(map['processedAt']) : null,
      rejectionReason: map['rejectionReason'],
      transactionReference: map['transactionReference'],
    );
  }
}
