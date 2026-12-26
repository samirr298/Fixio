import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../widgets/common/booking_progress_timeline.dart';
import '../../widgets/common/pricing_breakdown_card.dart';
import '../../widgets/common/scheduling_conflict_history_panel.dart';
import '../booking/customer_additional_charge_card.dart';
import 'request_additional_charge_dialog.dart';
import 'report_scheduling_conflict_sheet.dart';

class ReviewJobDetailsScreen extends StatelessWidget {
  final BookingModel booking;
  final bool isOffer;

  const ReviewJobDetailsScreen({
    super.key,
    required this.booking,
    this.isOffer = false,
  });

  @override
  Widget build(BuildContext context) {
    final technicianId = FirebaseAuth.instance.currentUser?.uid;
    if (technicianId == null) {
      return _unavailableBookingScreen();
    }
    if (booking.assignedTechnicianId == technicianId) {
      final assignedBookings = context
          .read<BookingViewModel>()
          .watchAssignedBookings(technicianId);
      return StreamBuilder<List<BookingModel>>(
        stream: assignedBookings,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              appBar: AppBar(title: const Text('Job details')),
              body: const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Unable to refresh this job. Check your connection and reopen the details.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          final liveBooking = snapshot.data
              ?.where((item) => item.id == booking.id)
              .firstOrNull;
          return _buildDetails(context, liveBooking ?? booking, technicianId);
        },
      );
    }
    return _buildDetails(context, booking, technicianId);
  }

  Widget _unavailableBookingScreen() => Scaffold(
    appBar: AppBar(title: const Text('Job details')),
    body: const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'This booking is not available to the signed-in technician.',
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );

  Widget _buildDetails(
    BuildContext context,
    BookingModel booking,
    String technicianId,
  ) {
    final status = booking.status.toLowerCase();
    final isAssigned = booking.assignedTechnicianId == technicianId;
    final isOffered =
        const {'pending', 'rescheduled'}.contains(status) &&
        booking.offeredTechnicianIds.contains(technicianId);
    if (!isAssigned && !isOffered) {
      return _unavailableBookingScreen();
    }

    final serviceTitle = booking.serviceTitle.trim().isNotEmpty
        ? booking.serviceTitle
        : booking.serviceName.trim().isNotEmpty
        ? booking.serviceName
        : booking.category;

    final hasConflict =
        booking.schedulingConflictStatus != null &&
        booking.schedulingConflictStatus!.trim().isNotEmpty;
    final hasOpenConflict = const {
      'pending_review',
      'pending_customer_response',
    }.contains(booking.schedulingConflictStatus?.trim().toLowerCase());

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Job details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasConflict) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFDC2626),
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Scheduling Conflict Reported',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_conflictStatusLabel(booking.schedulingConflictStatus!)}. '
                    '${hasOpenConflict ? 'Waiting for the customer to choose whether to reschedule or cancel.' : 'The booking reflects the confirmed schedule.'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF7F1D1D),
                    ),
                  ),
                  if (booking.schedulingConflictReason != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Reason: ${booking.schedulingConflictReason}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7F1D1D),
                      ),
                    ),
                  ],
                  if (booking.schedulingConflictProposedDateKey != null &&
                      booking.schedulingConflictProposedTime != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Proposed time: '
                      '${booking.schedulingConflictProposedDateKey} at '
                      '${booking.schedulingConflictProposedTime}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7F1D1D),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    serviceTitle.isEmpty
                        ? 'Service details unavailable'
                        : serviceTitle,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Booking ID', value: booking.id),
                  _DetailRow(label: 'Status', value: booking.status),
                  _DetailRow(
                    label: 'Customer',
                    value: booking.customerName.trim().isEmpty
                        ? 'Name unavailable'
                        : booking.customerName,
                  ),
                  if (booking.customerPhone.trim().isNotEmpty)
                    _DetailRow(label: 'Phone', value: booking.customerPhone),
                  _DetailRow(
                    label: 'Address',
                    value: booking.address.trim().isEmpty
                        ? 'Address unavailable'
                        : booking.address,
                  ),
                  _DetailRow(
                    label: 'Appointment',
                    value: _appointmentLabel(booking),
                  ),
                  if (booking.description.trim().isNotEmpty)
                    _DetailRow(
                      label: 'Description',
                      value: booking.description,
                    ),
                  if (booking.accessNotes.trim().isNotEmpty)
                    _DetailRow(
                      label: 'Customer guidance',
                      value: booking.accessNotes,
                    ),
                  if (booking.estimatedTotalNpr == null &&
                      booking.payoutRate?.trim().isNotEmpty == true)
                    _DetailRow(label: 'Estimate', value: booking.payoutRate!),
                ],
              ),
            ),
          ),
          BookingProgressTimeline(
            status: booking.status,
            technicianCompleted: booking.technicianCompleted,
            customerCompleted: booking.customerCompleted,
          ),
          if (booking.disputeReason?.trim().isNotEmpty == true)
            Card(
              color: const Color(0xFFFFF7ED),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Customer reported: ${booking.disputeReason}',
                  style: const TextStyle(color: Color(0xFF92400E)),
                ),
              ),
            ),
          if (booking.estimatedTotalNpr != null)
            PricingBreakdownCard(
              snapshot: booking.pricingSnapshot,
              fallbackNpr: booking.estimatedTotalNpr,
            ),
          if (isAssigned)
            SchedulingConflictHistoryPanel(
              bookingId: booking.id,
              participantId: technicianId,
              isTechnician: true,
            ),
          if (isAssigned)
            AdditionalChargeRequestsPanel(
              bookingId: booking.id,
              baseAmountNpr: booking.estimatedTotalNpr,
              currentUserId: technicianId,
              isTechnician: true,
            ),
          if (isAssigned &&
              const {
                'assigned',
                'accepted',
                'in_progress',
              }.contains(status)) ...[
            const SizedBox(height: 12),
            Consumer<BookingViewModel>(
              builder: (context, viewModel, _) {
                final nextStatus = switch (status) {
                  'assigned' => 'accepted',
                  'accepted' => 'in_progress',
                  _ => 'completed',
                };
                final actionLabel = switch (nextStatus) {
                  'accepted' => 'Accept booking',
                  'in_progress' => 'Start job',
                  _ => 'Submit completion for customer confirmation',
                };
                return SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: viewModel.isLoading
                        ? null
                        : () =>
                              _updateJobStatus(context, booking.id, nextStatus),
                    icon: viewModel.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            nextStatus == 'accepted'
                                ? Icons.check_rounded
                                : nextStatus == 'in_progress'
                                ? Icons.play_arrow_rounded
                                : Icons.task_alt_rounded,
                          ),
                    label: Text(actionLabel),
                  ),
                );
              },
            ),
          ],
          if (isAssigned && status == 'completion_pending_customer')
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.hourglass_top, color: Color(0xFFD97706)),
              title: Text('Waiting for customer confirmation'),
              subtitle: Text(
                'The job is not complete until the customer confirms.',
              ),
            ),
          if (isAssigned &&
              booking.estimatedTotalNpr != null &&
              const {
                'assigned',
                'accepted',
                'in_progress',
              }.contains(booking.status.toLowerCase())) ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () =>
                    _requestAdditionalCharges(context, technicianId),
                icon: const Icon(Icons.add_card_outlined),
                label: const Text('Request additional charges (US-37)'),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (isAssigned &&
              !hasOpenConflict &&
              const {
                'assigned',
                'accepted',
                'in_progress',
              }.contains(status)) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => ReportSchedulingConflictSheet(
                      booking: booking,
                      technicianId: technicianId,
                    ),
                  );
                },
                icon: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFDC2626),
                ),
                label: const Text(
                  'Report Scheduling Conflict (US-43)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFDC2626),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFDC2626)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
          if (isOffer) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _respondToOffer(context, decline: false),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Accept this booking'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _respondToOffer(context, decline: true),
              icon: const Icon(Icons.close_rounded),
              label: const Text('Decline booking'),
            ),
          ],
        ],
      ),
    );
  }

  String _conflictStatusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending_review':
      case 'pending_customer_response':
        return 'Waiting for customer response';
      case 'rescheduled':
        return 'Resolved: appointment rescheduled';
      case 'rejected':
        return 'Resolved: customer rejected the proposed time';
      case 'cancelled':
        return 'Resolved: booking cancelled';
      case 'resolved':
        return 'Resolved';
      default:
        return 'Status: ${status.replaceAll('_', ' ')}';
    }
  }

  Future<void> _respondToOffer(
    BuildContext context, {
    required bool decline,
  }) async {
    final viewModel = context.read<BookingViewModel>();
    final succeeded = decline
        ? await viewModel.declineBookingOffer(booking.id)
        : await viewModel.acceptBookingOffer(
            booking.id,
            expectedEstimateNpr: booking.estimatedTotalNpr,
          );
    if (!context.mounted) return;
    if (!succeeded) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            viewModel.errorMessage ?? 'Unable to update this booking.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _updateJobStatus(
    BuildContext context,
    String bookingId,
    String status,
  ) async {
    final viewModel = context.read<BookingViewModel>();
    final success = await viewModel.updateAssignedBookingStatus(
      bookingId,
      status,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? status == 'in_progress'
                    ? 'Job started.'
                    : 'Completion sent to the customer.'
              : viewModel.errorMessage ?? 'Unable to update this job.',
        ),
      ),
    );
  }

  Future<void> _requestAdditionalCharges(
    BuildContext context,
    String technicianId,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    final submitted = await RequestAdditionalChargeDialog.show(
      context,
      bookingId: booking.id,
      customerId: booking.customerId,
      technicianId: technicianId,
      technicianName: user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : 'Assigned technician',
      originalBookingAmount: booking.estimatedTotalNpr!,
    );
    if (!context.mounted || submitted != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Charge request sent to the customer for approval. The confirmed amount is unchanged.',
        ),
      ),
    );
  }

  String _appointmentLabel(BookingModel booking) {
    final date = booking.appointmentDate;
    if (date == null) return 'Not scheduled';

    final dateLabel = date.toLocal().toString().split(' ').first;
    final time = booking.appointmentTime.trim();
    return time.isEmpty ? dateLabel : '$dateLabel at $time';
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isStatus = label == 'Status';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: isStatus ? FontWeight.w600 : FontWeight.normal,
                color: isStatus
                    ? const Color(0xFF2563EB)
                    : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
