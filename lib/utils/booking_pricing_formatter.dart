import '../model/booking_model.dart';

class BookingPricingSummary {
  const BookingPricingSummary({
    required this.label,
    required this.amount,
    required this.note,
    required this.chargeBaseNpr,
    required this.isProblemEstimate,
    required this.trustedServiceAmount,
    required this.travelFee,
  });

  final String label;
  final String amount;
  final String? note;
  final double? chargeBaseNpr;
  final bool isProblemEstimate;
  final String? trustedServiceAmount;
  final String? travelFee;

  factory BookingPricingSummary.fromBooking(BookingModel booking) {
    final legacyAmount = _trustedStoredAmount(booking);
    final travelFee = _travelFee(booking.pricingSnapshot);
    final trustedServiceAmount = legacyAmount == null
        ? null
        : formatNpr(legacyAmount);

    switch (booking.pricingStatus) {
      case 'pendingInspection':
        return BookingPricingSummary(
          label: 'Labour price',
          amount: 'Pending technician inspection',
          note: 'The technician will check the job and send a price.',
          chargeBaseNpr: null,
          isProblemEstimate: true,
          trustedServiceAmount: trustedServiceAmount,
          travelFee: travelFee,
        );
      case 'quotationPendingApproval':
        final quote = _validPositive(booking.quotedLabourPrice);
        return BookingPricingSummary(
          label: 'Labour quotation',
          amount: quote == null
              ? 'Quotation pending customer approval'
              : '${formatNpr(quote)} · awaiting approval',
          note: 'Work starts after you approve the price.',
          chargeBaseNpr: null,
          isProblemEstimate: true,
          trustedServiceAmount: trustedServiceAmount,
          travelFee: travelFee,
        );
      case 'confirmed':
        final confirmed = _validPositive(booking.confirmedLabourPrice);
        return BookingPricingSummary(
          label: 'Confirmed labour price',
          amount: confirmed == null
              ? 'Confirmed price unavailable'
              : formatNpr(confirmed),
          note: 'Materials cost extra. We will ask before buying.',
          chargeBaseNpr: confirmed,
          isProblemEstimate: true,
          trustedServiceAmount: trustedServiceAmount,
          travelFee: travelFee,
        );
      case 'rejected':
        return BookingPricingSummary(
          label: 'Labour quotation',
          amount: 'Quotation rejected',
          note: 'The technician must submit a revised quotation.',
          chargeBaseNpr: null,
          isProblemEstimate: true,
          trustedServiceAmount: trustedServiceAmount,
          travelFee: travelFee,
        );
    }

    if (booking.problemId != null) {
      final minimum = booking.estimatedMinPrice;
      final maximum = booking.estimatedMaxPrice;
      final validRange =
          minimum != null &&
          maximum != null &&
          minimum.isFinite &&
          maximum.isFinite &&
          minimum >= 0 &&
          maximum >= minimum;
      return BookingPricingSummary(
        label: 'Estimated labour and service charge',
        amount: validRange
            ? '${formatNpr(minimum)} – ${formatNpr(maximum)}'
            : 'Estimate unavailable',
        note: validRange
            ? 'Price may change after inspection. Materials cost extra with your approval.'
            : null,
        chargeBaseNpr: legacyAmount,
        isProblemEstimate: true,
        trustedServiceAmount: trustedServiceAmount,
        travelFee: travelFee,
      );
    }

    return BookingPricingSummary(
      label: 'Trusted service estimate',
      amount: legacyAmount == null
          ? 'Estimate unavailable'
          : formatNpr(legacyAmount),
      note: null,
      chargeBaseNpr: legacyAmount,
      isProblemEstimate: false,
      trustedServiceAmount: trustedServiceAmount,
      travelFee: travelFee,
    );
  }

  static String formatNpr(num amount) {
    final value = amount.toDouble();
    final decimals = value == value.roundToDouble() ? 0 : 2;
    return 'NPR ${value.toStringAsFixed(decimals)}';
  }

  static double? _trustedStoredAmount(BookingModel booking) {
    final snapshotPaisa = booking.pricingSnapshot?['totalPaisa'];
    if (snapshotPaisa is num && snapshotPaisa.isFinite && snapshotPaisa > 0) {
      return snapshotPaisa.toDouble() / 100;
    }
    final paisa = booking.estimatedTotalPaisa;
    if (paisa != null && paisa > 0) return paisa / 100;
    return _validPositive(booking.estimatedTotalNpr);
  }

  static double? _validPositive(double? value) =>
      value != null && value.isFinite && value > 0 ? value : null;

  static String? _travelFee(Map<String, dynamic>? snapshot) {
    final components = snapshot?['components'];
    if (components is! List) return null;
    for (final component in components.whereType<Map>()) {
      if (component['key'] != 'travel_fee' ||
          component['amountPaisa'] is! num) {
        continue;
      }
      final paisa = (component['amountPaisa'] as num).toDouble();
      if (!paisa.isFinite || paisa <= 0) continue;
      return formatNpr(paisa / 100);
    }
    return null;
  }
}

String bookingStatusLabel(String status) {
  final normalized = status.trim().toLowerCase().replaceAll('-', '_');
  return switch (normalized) {
    'pending' => 'Awaiting technician',
    'assigned' => 'Technician assigned',
    'accepted' || 'confirmed' => 'Confirmed',
    'in_progress' || 'inprogress' => 'In progress',
    'completion_pending_customer' => 'Awaiting your confirmation',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    'disputed' => 'Under review',
    'rescheduled' => 'Rescheduled',
    '' => 'Status unavailable',
    _ => normalized.replaceAll('_', ' '),
  };
}
