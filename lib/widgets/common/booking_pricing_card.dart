import 'package:flutter/material.dart';

import '../../model/booking_model.dart';
import '../../utils/booking_pricing_formatter.dart';

class BookingPricingCard extends StatelessWidget {
  const BookingPricingCard({
    super.key,
    required this.booking,
    this.compact = false,
  });

  final BookingModel booking;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final summary = BookingPricingSummary.fromBooking(booking);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 14 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              summary.label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              summary.amount,
              style:
                  (compact
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.headlineSmall)
                      ?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
            ),
            if (summary.note != null) ...[
              const SizedBox(height: 6),
              Text(summary.note!, style: theme.textTheme.bodyMedium),
            ],
            if (summary.travelFee != null) ...[
              const SizedBox(height: 8),
              Text(
                'Travel fee: ${summary.travelFee}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (!compact &&
                summary.isProblemEstimate &&
                summary.trustedServiceAmount != null) ...[
              const SizedBox(height: 8),
              Text(
                'Separate trusted service estimate: '
                '${summary.trustedServiceAmount}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
