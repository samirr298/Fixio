import 'package:flutter_test/flutter_test.dart';

import 'package:fixio/model/booking_model.dart';
import 'package:fixio/utils/booking_pricing_formatter.dart';

BookingModel booking({
  String? pricingStatus,
  double? minimum,
  double? maximum,
  double? estimate,
  double? quotation,
  double? confirmed,
  String? problemId = 'plumbing_leaking_tap',
  Map<String, dynamic>? pricingSnapshot,
}) => BookingModel(
  id: 'booking-1',
  customerId: 'customer-1',
  customerName: 'Customer',
  customerPhone: '',
  serviceId: 'plumbing',
  serviceName: 'Plumbing',
  serviceTitle: 'Plumbing',
  category: 'Plumbing',
  description: 'Repair the leaking tap.',
  address: 'Example address',
  appointmentDate: null,
  appointmentTime: '',
  problemId: problemId,
  pricingStatus: pricingStatus,
  estimatedMinPrice: minimum,
  estimatedMaxPrice: maximum,
  estimatedTotalNpr: estimate,
  quotedLabourPrice: quotation,
  confirmedLabourPrice: confirmed,
  pricingSnapshot: pricingSnapshot,
);

void main() {
  test('problem estimate takes precedence over legacy total in the UI', () {
    final summary = BookingPricingSummary.fromBooking(
      booking(minimum: 270, maximum: 520, estimate: 500),
    );

    expect(summary.amount, 'NPR 270 – NPR 520');
    expect(summary.chargeBaseNpr, 500);
    expect(summary.trustedServiceAmount, 'NPR 500');
  });

  test(
    'unknown problem prices stay unavailable instead of using legacy total',
    () {
      final summary = BookingPricingSummary.fromBooking(booking(estimate: 500));

      expect(summary.amount, 'Estimate unavailable');
    },
  );

  test(
    'quotation and confirmation statuses display only their valid prices',
    () {
      expect(
        BookingPricingSummary.fromBooking(
          booking(pricingStatus: 'quotationPendingApproval', quotation: 750),
        ).amount,
        'NPR 750 · awaiting approval',
      );
      expect(
        BookingPricingSummary.fromBooking(
          booking(pricingStatus: 'confirmed', confirmed: 900),
        ).amount,
        'NPR 900',
      );
    },
  );

  test(
    'legacy booking uses trusted paisa value and exposes travel component',
    () {
      final summary = BookingPricingSummary.fromBooking(
        booking(
          problemId: null,
          estimate: 500,
          pricingSnapshot: {
            'components': [
              {'key': 'travel_fee', 'amountPaisa': 12500},
            ],
          },
        ),
      );

      expect(summary.amount, 'NPR 500');
      expect(summary.travelFee, 'NPR 125');
    },
  );
}
