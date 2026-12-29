class BookingPaymentSummary {
  const BookingPaymentSummary({
    required this.grossAmountPaisa,
    required this.paymentStatus,
  });

  final int? grossAmountPaisa;
  final String? paymentStatus;

  factory BookingPaymentSummary.fromMap(Map<String, dynamic> map) {
    final amount = map['grossAmountPaisa'];
    final status = map['paymentStatus'];
    return BookingPaymentSummary(
      grossAmountPaisa: amount is int && amount >= 0 ? amount : null,
      paymentStatus: status is String ? status : null,
    );
  }
}
