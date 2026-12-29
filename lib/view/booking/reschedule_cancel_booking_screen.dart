import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../model/booking_payment_summary.dart';
import '../../utils/booking_pricing_formatter.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../widgets/common/booking_pricing_card.dart';
import '../../widgets/common/booking_progress_timeline.dart';
import '../../widgets/common/pricing_breakdown_card.dart';
import '../../widgets/common/scheduling_conflict_history_panel.dart';
import 'customer_additional_charge_card.dart';
import 'cancel_booking_sheet.dart';
import 'reschedule_appointment_screen.dart';
import '../technician_profile/technician_profile_screen.dart';

class RescheduleCancelBookingScreen extends StatefulWidget {
  const RescheduleCancelBookingScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<RescheduleCancelBookingScreen> createState() =>
      _RescheduleCancelBookingScreenState();
}

class _RescheduleCancelBookingScreenState
    extends State<RescheduleCancelBookingScreen> {
  Future<BookingModel?>? _bookingFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bookingFuture ??= _loadBooking();
  }

  Future<BookingModel?> _loadBooking() {
    if (widget.bookingId.trim().isEmpty) {
      return Future.error(ArgumentError('A booking ID is required.'));
    }
    return context.read<BookingViewModel>().getBookingById(widget.bookingId);
  }

  void _reloadBooking() {
    setState(() {
      _bookingFuture = _loadBooking();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Manage Booking')),
    body: FutureBuilder<BookingModel?>(
      future: _bookingFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final hasBookingId = widget.bookingId.trim().isNotEmpty;
          return _MessageState(
            icon: Icons.error_outline,
            message: hasBookingId
                ? 'We could not load this booking.'
                : 'A valid booking ID is required.',
            details: hasBookingId
                ? 'Check your connection and try again.'
                : null,
            actionLabel: hasBookingId ? 'Retry' : null,
            onAction: hasBookingId ? _reloadBooking : null,
          );
        }
        final booking = snapshot.data;
        if (booking == null) {
          return const _MessageState(
            icon: Icons.event_busy_outlined,
            message: 'This booking could not be found.',
          );
        }
        return StreamBuilder<List<BookingModel>>(
          stream: context.read<BookingViewModel>().watchCustomerBookings(
            booking.customerId,
          ),
          builder: (context, bookingSnapshot) {
            if (bookingSnapshot.hasError) {
              return const _MessageState(
                icon: Icons.error_outline,
                message: 'Unable to refresh this booking.',
                details: 'Check your connection and try again.',
              );
            }
            final currentBooking = bookingSnapshot.data
                ?.where((item) => item.id == booking.id)
                .firstOrNull;
            return _buildBooking(context, currentBooking ?? booking);
          },
        );
      },
    ),
  );

  Widget _buildBooking(BuildContext context, BookingModel booking) {
    final canManage = _canManage(booking.status);
    final hasOpenConflict = const {
      'pending_review',
      'pending_customer_response',
    }.contains(booking.schedulingConflictStatus?.trim().toLowerCase());
    final isResponding = context.watch<BookingViewModel>().isLoading;
    final theme = Theme.of(context);
    final pricing = BookingPricingSummary.fromBooking(booking);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        booking.serviceDisplayName.isEmpty
                            ? 'Service name unavailable'
                            : booking.serviceDisplayName,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _BookingStatusChip(status: booking.status),
                  ],
                ),
                if (booking.problemName?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 6),
                  Text(booking.problemName!, style: theme.textTheme.bodyMedium),
                ],
              ],
            ),
          ),
        ),
        BookingPricingCard(booking: booking),
        if (booking.pricingSnapshot != null)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Trusted service pricing breakdown'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: PricingBreakdownCard(
                    snapshot: booking.pricingSnapshot,
                    fallbackNpr: booking.estimatedTotalNpr,
                    title: 'Server-calculated service estimate',
                  ),
                ),
              ],
            ),
          ),
        BookingProgressTimeline(
          status: booking.status,
          technicianCompleted: booking.technicianCompleted,
          customerCompleted: booking.customerCompleted,
        ),
        if (booking.schedulingConflictStatus?.trim().isNotEmpty == true)
          _SchedulingConflictCard(
            booking: booking,
            hasOpenConflict: hasOpenConflict,
            canManage: canManage,
            isResponding: isResponding,
            onAccept: () => _respondToProposal(context, booking, accept: true),
            onReject: () => _respondToProposal(context, booking, accept: false),
            onReschedule: () => _openReschedule(context, booking),
            onCancel: () => _openCancellation(context, booking),
          ),
        if (booking.status == 'completed')
          _FinalPayableCard(bookingId: booking.id),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appointment', style: theme.textTheme.titleMedium),
                _BookingDetail(
                  icon: Icons.calendar_month_outlined,
                  label: 'Date',
                  value: booking.appointmentDate == null
                      ? 'Not provided'
                      : MaterialLocalizations.of(context)
                            .formatMediumDate(booking.appointmentDate!),
                ),
                _BookingDetail(
                  icon: Icons.access_time,
                  label: 'Time',
                  value: _display(booking.appointmentTime),
                ),
                const Divider(height: 24),
                Text('Service location', style: theme.textTheme.titleMedium),
                _BookingDetail(
                  icon: Icons.location_on_outlined,
                  label: 'Address',
                  value: _display(booking.address),
                ),
                if (booking.accessNotes.trim().isNotEmpty)
                  _BookingDetail(
                    icon: Icons.info_outline,
                    label: 'Access notes',
                    value: booking.accessNotes,
                  ),
              ],
            ),
          ),
        ),
        if (booking.description.trim().isNotEmpty ||
            booking.problemDescription?.trim().isNotEmpty == true ||
            booking.photoUrls.isNotEmpty)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Problem details and photos'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (booking.description.trim().isNotEmpty)
                  _BookingDetail(
                    icon: Icons.notes_outlined,
                    label: 'Description',
                    value: booking.description,
                  ),
                if (booking.problemDescription?.trim().isNotEmpty == true)
                  _BookingDetail(
                    icon: Icons.build_outlined,
                    label: 'Inspection details',
                    value: booking.problemDescription!,
                  ),
                if (booking.photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Customer photos', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: booking.photoUrls
                        .map(
                          (url) => ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              url,
                              width: 88,
                              height: 88,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 88,
                                height: 88,
                                color: theme.colorScheme.surfaceContainerHigh,
                                alignment: Alignment.center,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ],
              ],
            ),
          ),
        if (booking.assignedTechnicianId?.trim().isNotEmpty == true) ...[
          AdditionalChargeRequestsPanel(
            bookingId: booking.id,
            baseAmountNpr: pricing.chargeBaseNpr,
            baseAmountLabel: booking.confirmedLabourPrice == null
                ? 'Trusted service estimate'
                : 'Confirmed labour price',
            currentUserId: booking.customerId,
          ),
          FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AssignedTechnicianProfileScreen(
                  technicianId: booking.assignedTechnicianId!,
                  bookingId: booking.id,
                ),
              ),
            ),
            icon: const Icon(Icons.person_outline),
            label: const Text('View technician profile'),
          ),
        ],
        if (booking.rescheduleReason?.trim().isNotEmpty == true)
          Card(
            child: ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Reschedule reason'),
              subtitle: Text(booking.rescheduleReason!),
            ),
          ),
        if (booking.status == 'completion_pending_customer') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'The technician marked this job complete. Confirm the work or report a problem.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: isResponding
                        ? null
                        : () => _confirmCompletion(context, booking),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Confirm completed work'),
                  ),
                  OutlinedButton.icon(
                    onPressed: isResponding
                        ? null
                        : () => _reportCompletionProblem(context, booking),
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('Report a problem'),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (booking.status == 'disputed' &&
            booking.disputeReason?.trim().isNotEmpty == true)
          Card(
            child: ListTile(
              leading: Icon(
                Icons.report_problem_outlined,
                color: theme.colorScheme.error,
              ),
              title: const Text('Reported problem'),
              subtitle: Text(booking.disputeReason!),
            ),
          ),
        if (!canManage) ...[
          const SizedBox(height: 16),
          const Text('This booking can no longer be changed.'),
        ],
        SchedulingConflictHistoryPanel(
          bookingId: booking.id,
          participantId: booking.customerId,
          isTechnician: false,
        ),
        if (!hasOpenConflict) ...[
          const SizedBox(height: 24),
          if (canManage)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openReschedule(context, booking),
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Reschedule appointment'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openCancellation(context, booking),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel booking'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }

  Future<void> _openReschedule(
    BuildContext context,
    BookingModel booking,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RescheduleAppointmentScreen(
          booking: booking,
          onBookingUpdated: _reloadBooking,
        ),
      ),
    );
    if (mounted) _reloadBooking();
  }

  Future<void> _openCancellation(
    BuildContext context,
    BookingModel booking,
  ) async {
    await CancelBookingSheet.show(
      context,
      booking: booking,
      onBookingCancelled: _reloadBooking,
    );
  }

  Future<void> _respondToProposal(
    BuildContext context,
    BookingModel booking, {
    required bool accept,
  }) async {
    final viewModel = context.read<BookingViewModel>();
    final success = await viewModel.respondToSchedulingProposal(
      bookingId: booking.id,
      accept: accept,
    );
    if (!context.mounted) return;
    if (success) _reloadBooking();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? accept
                    ? 'Appointment proposal accepted.'
                    : 'Appointment proposal rejected. Your original time remains scheduled.'
              : viewModel.errorMessage ??
                    'Unable to update the scheduling proposal.',
        ),
      ),
    );
  }

  Future<void> _confirmCompletion(
    BuildContext context,
    BookingModel booking,
  ) async {
    final viewModel = context.read<BookingViewModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm completed work?'),
        content: const Text(
          'This confirms the service is complete. It does not record a payment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final success = await viewModel.confirmBookingCompletion(booking.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Completion confirmed.'
              : viewModel.errorMessage ?? 'Unable to confirm completion.',
        ),
      ),
    );
  }

  Future<void> _reportCompletionProblem(
    BuildContext context,
    BookingModel booking,
  ) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Report a problem'),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 5,
          maxLength: 1000,
          decoration: const InputDecoration(
            hintText: 'Describe what needs attention (at least 10 characters).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Submit report'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !context.mounted) return;
    if (reason.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Describe the problem in at least 10 characters.'),
        ),
      );
      return;
    }
    final viewModel = context.read<BookingViewModel>();
    final success = await viewModel.disputeBookingCompletion(
      bookingId: booking.id,
      reason: reason,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Problem reported. The technician has been notified.'
              : viewModel.errorMessage ?? 'Unable to report the problem.',
        ),
      ),
    );
  }

  bool _canManage(String? status) {
    const manageableStatuses = {
      'pending',
      'assigned',
      'accepted',
      'confirmed',
      'rescheduled',
    };
    return manageableStatuses.contains(status?.trim().toLowerCase());
  }

  String _display(String? value) =>
      value == null || value.trim().isEmpty ? 'Not provided' : value;
}

class _BookingDetail extends StatelessWidget {
  const _BookingDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingStatusChip extends StatelessWidget {
  const _BookingStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = status.toLowerCase() == 'disputed'
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(maxWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        bookingStatusLabel(status),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _SchedulingConflictCard extends StatelessWidget {
  const _SchedulingConflictCard({
    required this.booking,
    required this.hasOpenConflict,
    required this.canManage,
    required this.isResponding,
    required this.onAccept,
    required this.onReject,
    required this.onReschedule,
    required this.onCancel,
  });

  final BookingModel booking;
  final bool hasOpenConflict;
  final bool canManage;
  final bool isResponding;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasProposedTime =
        booking.schedulingConflictProposedDateKey != null &&
        booking.schedulingConflictProposedTime != null;
    final conflictStatus = switch (booking.schedulingConflictStatus
        ?.trim()
        .toLowerCase()) {
      'pending_review' ||
      'pending_customer_response' => 'Waiting for your response',
      'rescheduled' => 'The appointment was rescheduled',
      'rejected' => 'The proposed time was rejected',
      'cancelled' => 'The booking was cancelled',
      'resolved' => 'Resolved',
      _ => 'Status unavailable',
    };

    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Scheduling issue',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$conflictStatus. '
              '${hasOpenConflict ? 'Your original appointment remains scheduled until you choose.' : 'The booking reflects the latest confirmed schedule.'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
            if (booking.schedulingConflictReason?.trim().isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  booking.schedulingConflictReason!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            if (hasProposedTime)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Proposed: ${booking.schedulingConflictProposedDateKey} at ${booking.schedulingConflictProposedTime}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            if (hasOpenConflict && canManage) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (hasProposedTime) ...[
                    FilledButton.icon(
                      onPressed: isResponding ? null : onAccept,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Accept proposed time'),
                    ),
                    OutlinedButton.icon(
                      onPressed: isResponding ? null : onReject,
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Reject proposal'),
                    ),
                  ],
                  OutlinedButton.icon(
                    onPressed: isResponding ? null : onReschedule,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Choose a different time'),
                  ),
                  OutlinedButton.icon(
                    onPressed: isResponding ? null : onCancel,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel booking'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FinalPayableCard extends StatefulWidget {
  const _FinalPayableCard({required this.bookingId});

  final String bookingId;

  @override
  State<_FinalPayableCard> createState() => _FinalPayableCardState();
}

class _FinalPayableCardState extends State<_FinalPayableCard> {
  late Future<BookingPaymentSummary?> _paymentFuture;

  @override
  void initState() {
    super.initState();
    _paymentFuture = context.read<BookingViewModel>().getBookingPaymentSummary(
      widget.bookingId,
    );
  }

  void _retry() {
    setState(() {
      _paymentFuture = context
          .read<BookingViewModel>()
          .getBookingPaymentSummary(widget.bookingId);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<BookingPaymentSummary?>(
    future: _paymentFuture,
    builder: (context, snapshot) {
      final theme = Theme.of(context);
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Card(
          child: ListTile(
            leading: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            title: Text('Loading final payable amount'),
          ),
        );
      }
      if (snapshot.hasError) {
        return Card(
          child: ListTile(
            leading: Icon(Icons.error_outline, color: theme.colorScheme.error),
            title: const Text('Unable to load final payable amount'),
            trailing: IconButton(
              tooltip: 'Retry',
              onPressed: _retry,
              icon: const Icon(Icons.refresh),
            ),
          ),
        );
      }
      final payment = snapshot.data;
      final amount = payment?.grossAmountPaisa;
      return Card(
        child: ListTile(
          leading: Icon(
            Icons.receipt_long_outlined,
            color: theme.colorScheme.primary,
          ),
          title: const Text('Final payable amount'),
          subtitle: Text(
            amount == null
                ? 'Final amount unavailable'
                : BookingPricingSummary.formatNpr(amount / 100),
          ),
          trailing: payment?.paymentStatus == null
              ? null
              : Text(
                  bookingPaymentStatusLabel(payment!.paymentStatus!),
                  style: theme.textTheme.labelMedium,
                ),
        ),
      );
    },
  );
}

String bookingPaymentStatusLabel(String status) =>
    switch (status.trim().toLowerCase()) {
      'pending' => 'Payment pending',
      'paid' || 'completed' => 'Paid',
      'failed' => 'Payment failed',
      _ => 'Status unavailable',
    };

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    this.details,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? details;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (details != null) ...[
            const SizedBox(height: 8),
            Text(details!, textAlign: TextAlign.center),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
