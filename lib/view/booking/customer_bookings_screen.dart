import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../utils/booking_pricing_formatter.dart';
import '../../widgets/common/booking_pricing_card.dart';
import 'booking_screen.dart';
import 'customer_additional_charge_card.dart';
import 'reschedule_cancel_booking_screen.dart';

String? activeBookingStatusLabel(String status) {
  final normalized = status
      .trim()
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  const activeStatuses = {
    'pending',
    'assigned',
    'confirmed',
    'accepted',
    'in progress',
    'inprogress',
    'completion pending customer',
    'disputed',
    'rescheduled',
  };
  return activeStatuses.contains(normalized)
      ? bookingStatusLabel(normalized.replaceAll(' ', '_'))
      : null;
}

List<BookingModel> filterActiveBookings(Iterable<BookingModel> bookings) =>
    bookings
        .where((booking) => activeBookingStatusLabel(booking.status) != null)
        .toList(growable: false);

class CustomerBookingsScreen extends StatefulWidget {
  final String customerId;

  const CustomerBookingsScreen({super.key, required this.customerId});

  @override
  State<CustomerBookingsScreen> createState() => _CustomerBookingsScreenState();
}

class _CustomerBookingsScreenState extends State<CustomerBookingsScreen> {
  int _retryToken = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text(
          'My Bookings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CreateBookingScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text(
                  'Create Booking',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Active Bookings',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(child: _buildBookingsContent()),
        ],
      ),
    );
  }

  Widget _buildBookingsContent() {
    if (widget.customerId.trim().isEmpty) {
      return const _BookingsMessage(
        icon: Icons.error_outline,
        title: 'Unable to load bookings',
        message: 'Sign in again to view your bookings.',
      );
    }

    return StreamBuilder<List<BookingModel>>(
      key: ValueKey(_retryToken),
      stream: context.read<BookingViewModel>().watchCustomerBookings(
        widget.customerId,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _BookingsMessage(
            icon: Icons.error_outline,
            title: 'Unable to load bookings',
            message: 'Check your connection and try again.',
            actionLabel: 'Try Again',
            onAction: () => setState(() => _retryToken++),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final bookings = filterActiveBookings(snapshot.data ?? const []);
        if (bookings.isEmpty) {
          return const _BookingsMessage(
            icon: Icons.event_note_outlined,
            title: 'No active bookings yet',
            message: 'Your active bookings will appear here.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          itemCount: bookings.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) =>
              _BookingCard(booking: bookings[index]),
        );
      },
    );
  }
}

class _BookingCard extends StatelessWidget {
  final BookingModel booking;

  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final serviceName = booking.serviceDisplayName.isNotEmpty
        ? booking.serviceDisplayName
        : 'Service unavailable';
    final statusLabel = activeBookingStatusLabel(booking.status)!;
    final dateLabel = booking.appointmentDate == null
        ? 'Date not provided'
        : MaterialLocalizations.of(context)
              .formatMediumDate(booking.appointmentDate!);
    final timeLabel = booking.appointmentTime.trim().isEmpty
        ? 'Time not provided'
        : booking.appointmentTime;
    final needsConflictResponse = const {
      'pending_review',
      'pending_customer_response',
    }.contains(booking.schedulingConflictStatus?.trim().toLowerCase());
    final pricing = BookingPricingSummary.fromBooking(booking);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    serviceName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(label: statusLabel),
              ],
            ),
            const SizedBox(height: 14),
            _BookingMetaRow(
              icon: Icons.calendar_today_outlined,
              text: dateLabel,
            ),
            const SizedBox(height: 8),
            _BookingMetaRow(icon: Icons.access_time, text: timeLabel),
            if (booking.problemName?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              _BookingMetaRow(
                icon: Icons.build_outlined,
                text: booking.problemName!,
              ),
            ],
            const SizedBox(height: 8),
            BookingPricingCard(booking: booking, compact: true),
            if (booking.pricingStatus == 'quotationPendingApproval')
              _LabourQuotationDecision(booking: booking),
            const SizedBox(height: 14),
            if (booking.status == 'pending' &&
                booking.assignedTechnicianId == null) ...[
              _DispatchStatusPanel(booking: booking),
              const SizedBox(height: 8),
            ],
            if (booking.schedulingConflictStatus?.trim().isNotEmpty == true)
              _SchedulingConflictNotice(booking: booking),
            if (booking.assignedTechnicianId?.isNotEmpty == true)
              AdditionalChargeRequestsPanel(
                bookingId: booking.id,
                baseAmountNpr: pricing.chargeBaseNpr,
                baseAmountLabel: booking.confirmedLabourPrice == null
                    ? 'Trusted service estimate'
                    : 'Confirmed labour price',
                currentUserId: booking.customerId,
              ),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          RescheduleCancelBookingScreen(bookingId: booking.id),
                    ),
                  );
                },
                child: Text(
                  needsConflictResponse
                      ? 'Review scheduling issue'
                      : booking.status == 'completion_pending_customer'
                      ? 'Review completed job'
                      : booking.status == 'disputed'
                      ? 'View reported problem'
                      : 'View Details',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabourQuotationDecision extends StatefulWidget {
  const _LabourQuotationDecision({required this.booking});

  final BookingModel booking;

  @override
  State<_LabourQuotationDecision> createState() =>
      _LabourQuotationDecisionState();
}

class _LabourQuotationDecisionState extends State<_LabourQuotationDecision> {
  bool _isResponding = false;

  Future<void> _respond(bool approve) async {
    setState(() => _isResponding = true);
    final viewModel = context.read<BookingViewModel>();
    final success = await viewModel.respondToLabourQuotation(
      bookingId: widget.booking.id,
      approve: approve,
    );
    if (!mounted) return;
    setState(() => _isResponding = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? approve
                    ? 'Labour quotation approved.'
                    : 'Labour quotation rejected.'
              : viewModel.errorMessage ?? 'Unable to update the quotation.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFFFFBEB),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Technician labour quotation',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            widget.booking.quotedLabourPrice == null
                ? 'Quotation amount unavailable'
                : 'NPR ${widget.booking.quotedLabourPrice!.toStringAsFixed(2)}',
          ),
          const SizedBox(height: 8),
          const Text(
            'Materials are separate and will require your approval.',
            style: TextStyle(fontSize: 12),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _isResponding ? null : () => _respond(true),
                  child: const Text('Approve'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: _isResponding ? null : () => _respond(false),
                  child: const Text('Reject'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SchedulingConflictNotice extends StatelessWidget {
  const _SchedulingConflictNotice({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7ED),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFDBA74)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Technician reported a scheduling issue',
                style: TextStyle(
                  color: Color(0xFF92400E),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        if (booking.schedulingConflictReason?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 6),
          Text(
            booking.schedulingConflictReason!,
            style: const TextStyle(color: Color(0xFF78350F)),
          ),
        ],
        if (booking.schedulingConflictProposedDateKey != null &&
            booking.schedulingConflictProposedTime != null) ...[
          const SizedBox(height: 6),
          Text(
            'Proposed time: ${booking.schedulingConflictProposedDateKey} at '
            '${booking.schedulingConflictProposedTime}',
            style: const TextStyle(
              color: Color(0xFF78350F),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          '${_schedulingConflictStatusLabel(booking.schedulingConflictStatus!)}. '
          '${booking.schedulingConflictStatus == 'pending_customer_response' || booking.schedulingConflictStatus == 'pending_review' ? 'Your original appointment remains scheduled until you choose.' : 'The booking reflects the confirmed schedule.'}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
        ),
      ],
    ),
  );
}

String _schedulingConflictStatusLabel(String status) {
  switch (status.trim().toLowerCase()) {
    case 'pending_review':
    case 'pending_customer_response':
      return 'Waiting for your response';
    case 'rescheduled':
      return 'Resolved: appointment rescheduled';
    case 'rejected':
      return 'Resolved: proposed time rejected';
    case 'cancelled':
      return 'Resolved: booking cancelled';
    case 'resolved':
      return 'Resolved';
    default:
      return 'Status: ${status.replaceAll('_', ' ')}';
  }
}

class _DispatchStatusPanel extends StatefulWidget {
  const _DispatchStatusPanel({required this.booking});

  final BookingModel booking;

  @override
  State<_DispatchStatusPanel> createState() => _DispatchStatusPanelState();
}

class _DispatchStatusPanelState extends State<_DispatchStatusPanel> {
  bool _isRetrying = false;

  String get _statusMessage {
    final noEligibleTechnician =
        widget.booking.dispatchStatus == 'no_eligible_technician';
    if (widget.booking.preferredTechnicianStatus == 'waiting' &&
        widget.booking.dispatchStatus == 'offered') {
      return 'Your saved technician has the first offer. You can keep waiting or offer it to others.';
    }
    if (widget.booking.preferredTechnicianStatus == 'unavailable') {
      return noEligibleTechnician
          ? 'Your saved technician is not currently eligible, and no other eligible technicians match this appointment yet.'
          : 'Your saved technician is not currently eligible. The request is being offered to other eligible technicians.';
    }
    if (widget.booking.preferredTechnicianStatus == 'not_saved') {
      return noEligibleTechnician
          ? 'That technician is no longer saved, and no other eligible technicians match this appointment yet.'
          : 'That technician is no longer saved. The request is being offered to other eligible technicians.';
    }
    if (widget.booking.preferredTechnicianStatus == 'declined') {
      return noEligibleTechnician
          ? 'Your saved technician declined, and no other eligible technicians match this appointment yet.'
          : 'Your saved technician declined. The request is being offered to other eligible technicians.';
    }
    if (widget.booking.preferredTechnicianStatus == 'fallback') {
      return noEligibleTechnician
          ? 'No other eligible technicians match this appointment yet. You can retry dispatch later.'
          : 'The request is now being offered to other eligible technicians.';
    }
    return switch (widget.booking.dispatchStatus) {
      'offered' =>
        'Sent to eligible technicians. Waiting for the first acceptance.',
      'no_eligible_technician' => 'No technician currently matches this service, location, and appointment time.',
      'invalid_request' =>
        'The booking location or schedule needs to be updated.',
      _ => 'Technician matching has not been confirmed yet.',
    };
  }

  Future<void> _retryDispatch() async {
    setState(() => _isRetrying = true);
    final viewModel = context.read<BookingViewModel>();
    final isReleasingPreferredTechnician =
        widget.booking.preferredTechnicianStatus == 'waiting';
    final status = await viewModel.dispatchBooking(
      widget.booking.id,
      releasePreferredTechnicianFallback: isReleasingPreferredTechnician,
    );
    if (!mounted) return;
    setState(() => _isRetrying = false);
    final message = isReleasingPreferredTechnician && status == 'offered'
        ? 'Your request is now available to other eligible technicians.'
        : isReleasingPreferredTechnician && status == 'no_eligible_technician'
        ? 'No other eligible technicians are available right now. Your request remains saved.'
        : isReleasingPreferredTechnician && status == null
        ? viewModel.errorMessage ??
              'Unable to offer this request to other technicians.'
        : status == 'offered'
        ? 'Booking sent to eligible technicians.'
        : status == 'no_eligible_technician'
        ? 'No eligible technician is available for this appointment yet.'
        : status == null
        ? viewModel.errorMessage ?? 'Unable to retry technician matching.'
        : 'Dispatch status: $status.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: widget.booking.dispatchStatus == 'offered'
          ? const Color(0xFFEFF6FF)
          : const Color(0xFFFFFBEB),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: widget.booking.dispatchStatus == 'offered'
            ? const Color(0xFFBFDBFE)
            : const Color(0xFFFDE68A),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _statusMessage,
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _isRetrying ? null : _retryDispatch,
            icon: _isRetrying
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              _isRetrying
                  ? 'Please wait'
                  : widget.booking.preferredTechnicianStatus == 'waiting'
                  ? 'Offer to Other Technicians'
                  : 'Retry dispatch',
            ),
          ),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  final String label;

  const _StatusBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 112),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _BookingMetaRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _BookingMetaRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            softWrap: true,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
          ),
        ),
      ],
    );
  }
}

class _BookingsMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _BookingsMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: const Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
