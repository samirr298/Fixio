import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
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
    final hasProposedTime =
        booking.schedulingConflictProposedDateKey != null &&
        booking.schedulingConflictProposedTime != null;
    final isResponding = context.watch<BookingViewModel>().isLoading;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          booking.serviceName.trim().isNotEmpty
              ? booking.serviceName
              : 'Service name unavailable',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text('Booking ID: ${booking.id}'),
        const SizedBox(height: 20),
        _BookingDetail(label: 'Status', value: _display(booking.status)),
        _BookingDetail(
          label: 'Customer',
          value: _display(booking.customerName),
        ),
        _BookingDetail(
          label: 'Appointment date',
          value: booking.appointmentDate == null
              ? 'Not provided'
              : _formatDate(booking.appointmentDate!),
        ),
        _BookingDetail(
          label: 'Appointment time',
          value: _display(booking.appointmentTime),
        ),
        _BookingDetail(label: 'Address', value: _display(booking.address)),
        _BookingDetail(
          label: 'Description',
          value: _display(booking.description),
        ),
        if (booking.schedulingConflictStatus?.trim().isNotEmpty == true)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDBA74)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Technician reported a scheduling issue',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (booking.schedulingConflictReason?.trim().isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(booking.schedulingConflictReason!),
                  ),
                if (booking.schedulingConflictProposedDateKey != null &&
                    booking.schedulingConflictProposedTime != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Technician proposed: '
                      '${booking.schedulingConflictProposedDateKey} at '
                      '${booking.schedulingConflictProposedTime}',
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${_conflictStatusLabel(booking.schedulingConflictStatus!)}. '
                    '${hasOpenConflict ? 'Your response is needed; the current appointment remains in place until you choose.' : 'The current appointment reflects the latest confirmed schedule.'}',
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
                          onPressed: isResponding
                              ? null
                              : () => _respondToProposal(
                                  context,
                                  booking,
                                  accept: true,
                                ),
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Accept proposed time'),
                        ),
                        OutlinedButton.icon(
                          onPressed: isResponding
                              ? null
                              : () => _respondToProposal(
                                  context,
                                  booking,
                                  accept: false,
                                ),
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Reject proposal'),
                        ),
                      ],
                      OutlinedButton.icon(
                        onPressed: () => _openReschedule(context, booking),
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          hasProposedTime
                              ? 'Choose a different time'
                              : 'Choose a new time',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openCancellation(context, booking),
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Cancel booking'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        SchedulingConflictHistoryPanel(
          bookingId: booking.id,
          participantId: booking.customerId,
          isTechnician: false,
        ),
        const SizedBox(height: 16),
        BookingProgressTimeline(
          status: booking.status,
          technicianCompleted: booking.technicianCompleted,
          customerCompleted: booking.customerCompleted,
        ),
        if (booking.estimatedTotalNpr != null)
          PricingBreakdownCard(
            snapshot: booking.pricingSnapshot,
            fallbackNpr: booking.estimatedTotalNpr,
          ),
        if (booking.assignedTechnicianId?.trim().isNotEmpty == true) ...[
          AdditionalChargeRequestsPanel(
            bookingId: booking.id,
            baseAmountNpr: booking.estimatedTotalNpr,
            currentUserId: booking.customerId,
          ),
          _BookingDetail(
            label: 'Technician ID',
            value: booking.assignedTechnicianId!,
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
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
          _BookingDetail(
            label: 'Reschedule reason',
            value: booking.rescheduleReason!,
          ),
        if (booking.status == 'completion_pending_customer') ...[
          const SizedBox(height: 12),
          const Text(
            'The technician marked this job complete. Confirm the work or report a problem.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _confirmCompletion(context, booking),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Confirm completed work'),
          ),
          OutlinedButton.icon(
            onPressed: () => _reportCompletionProblem(context, booking),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Report a problem'),
          ),
        ],
        if (booking.status == 'disputed' &&
            booking.disputeReason?.trim().isNotEmpty == true)
          _BookingDetail(
            label: 'Reported problem',
            value: booking.disputeReason!,
          ),
        if (!canManage) ...[
          const SizedBox(height: 16),
          const Text('This booking can no longer be changed.'),
        ],
        if (!hasOpenConflict) ...[
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: canManage
                ? () => _openReschedule(context, booking)
                : null,
            icon: const Icon(Icons.calendar_month),
            label: const Text('Reschedule appointment'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: canManage
                ? () => _openCancellation(context, booking)
                : null,
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Cancel booking'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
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

  String _conflictStatusLabel(String status) {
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

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _BookingDetail extends StatelessWidget {
  const _BookingDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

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
