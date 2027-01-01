import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../utils/booking_pricing_formatter.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../widgets/common/booking_pricing_card.dart';
import '../../widgets/common/booking_progress_timeline.dart';
import '../../widgets/common/pricing_breakdown_card.dart';
import '../../widgets/common/scheduling_conflict_history_panel.dart';
import '../booking/customer_additional_charge_card.dart';
import 'report_scheduling_conflict_sheet.dart';
import 'request_additional_charge_dialog.dart';
import 'raise_job_dispute_dialog.dart';
import 'upload_job_photos_dialog.dart';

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

    final theme = Theme.of(context);
    final price = BookingPricingSummary.fromBooking(booking);
    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(title: const Text('Job details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _ServiceHeader(
            serviceTitle: serviceTitle,
            problemName: booking.problemName,
            status: booking.status,
          ),
          BookingPricingCard(booking: booking),
          BookingProgressTimeline(
            status: booking.status,
            technicianCompleted: booking.technicianCompleted,
            customerCompleted: booking.customerCompleted,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Customer', style: theme.textTheme.titleMedium),
                  _DetailRow(
                    icon: Icons.person_outline,
                    label: 'Name',
                    value: booking.customerName.trim().isEmpty
                        ? 'Name unavailable'
                        : booking.customerName,
                  ),
                  if (booking.customerPhone.trim().isNotEmpty)
                    _DetailRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: booking.customerPhone,
                    ),
                  const Divider(height: 24),
                  Text('Appointment', style: theme.textTheme.titleMedium),
                  _DetailRow(
                    icon: Icons.calendar_month_outlined,
                    label: 'Date and time',
                    value: _appointmentLabel(booking),
                  ),
                  const Divider(height: 24),
                  Text('Location', style: theme.textTheme.titleMedium),
                  _DetailRow(
                    icon: Icons.location_on_outlined,
                    label: 'Address',
                    value: booking.address.trim().isEmpty
                        ? 'Address unavailable'
                        : booking.address,
                  ),
                ],
              ),
            ),
          ),
          if (booking.description.trim().isNotEmpty ||
              booking.problemDescription?.trim().isNotEmpty == true ||
              booking.accessNotes.trim().isNotEmpty ||
              booking.photoUrls.isNotEmpty)
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: const Icon(Icons.notes_outlined),
                title: const Text('Problem details and photos'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (booking.description.trim().isNotEmpty)
                    _DetailRow(
                      icon: Icons.description_outlined,
                      label: 'Description',
                      value: booking.description,
                    ),
                  if (booking.problemDescription?.trim().isNotEmpty == true)
                    _DetailRow(
                      icon: Icons.build_outlined,
                      label: 'Inspection details',
                      value: booking.problemDescription!,
                    ),
                  if (booking.accessNotes.trim().isNotEmpty)
                    _DetailRow(
                      icon: Icons.info_outline,
                      label: 'Customer guidance',
                      value: booking.accessNotes,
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
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _DetailRow(
                    icon: Icons.tag_outlined,
                    label: 'Booking ID',
                    value: booking.id,
                  ),
                ],
              ),
            ),
          if (hasConflict)
            _ConflictNotice(booking: booking, hasOpenConflict: hasOpenConflict),
          if (booking.disputeReason?.trim().isNotEmpty == true)
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.report_problem_outlined,
                  color: theme.colorScheme.error,
                ),
                title: const Text('Customer reported a problem'),
                subtitle: Text(booking.disputeReason!),
              ),
            ),
          if (booking.problemId == null && booking.estimatedTotalNpr != null)
            PricingBreakdownCard(
              snapshot: booking.pricingSnapshot,
              fallbackNpr: booking.estimatedTotalNpr,
              title: 'Trusted service pricing breakdown',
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
              baseAmountNpr: price.chargeBaseNpr,
              baseAmountLabel: booking.confirmedLabourPrice == null
                  ? 'Trusted service estimate'
                  : 'Confirmed labour price',
              currentUserId: technicianId,
              isTechnician: true,
            ),
          if (isAssigned &&
              const {
                'pendingInspection',
                'rejected',
              }.contains(booking.pricingStatus)) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _submitLabourQuotation(context),
              icon: const Icon(Icons.request_quote_outlined),
              label: Text(
                booking.pricingStatus == 'rejected'
                    ? 'Submit revised labour quotation'
                    : 'Submit labour quotation',
              ),
            ),
          ],
          if (isAssigned && booking.pricingStatus == 'quotationPendingApproval')
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.hourglass_top, color: Color(0xFFD97706)),
              title: Text('Pending customer quotation approval'),
              subtitle: Text('Do not begin repair work until approved.'),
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
                final awaitingQuotation =
                    booking.problemId?.endsWith('_other') == true &&
                    booking.pricingStatus != 'confirmed' &&
                    nextStatus == 'in_progress';
                return SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: viewModel.isLoading || awaitingQuotation
                        ? null
                        : () {
                            if (nextStatus == 'completed') {
                              UploadJobPhotosDialog.show(context, booking: booking);
                            } else {
                              _updateJobStatus(context, booking.id, nextStatus);
                            }
                          },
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
                    label: Text(
                      awaitingQuotation
                          ? 'Waiting for quotation approval'
                          : actionLabel,
                    ),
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
              price.chargeBaseNpr != null &&
              const {
                'assigned',
                'accepted',
                'in_progress',
              }.contains(booking.status.toLowerCase())) ...[
            FilledButton.icon(
              onPressed: () => _requestAdditionalCharges(
                context,
                technicianId,
                price.chargeBaseNpr!,
              ),
              icon: const Icon(Icons.add_card_outlined),
              label: const Text('Request additional charges'),
            ),
          ],
          if (isAssigned &&
              !hasOpenConflict &&
              const {
                'assigned',
                'accepted',
                'in_progress',
                'completed',
                'disputed',
              }.contains(status)) ...[
            const SizedBox(height: 12),
            if (booking.status == 'disputed' || booking.disputeReason != null) ...[
              Card(
                color: const Color(0xFFFEF2F2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.report_problem,
                              color: Color(0xFFDC2626), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Active Job Dispute',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF991B1B),
                            ),
                          ),
                          Spacer(),
                          Text(
                            'PENDING REVIEW',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Reason: ${booking.disputeReason ?? "Dispute submitted"}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'This dispute is assigned to authorized platform reviewers. Technicians cannot self-resolve open disputes.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF7F1D1D)),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    RaiseJobDisputeDialog.show(
                      context,
                      booking: booking,
                      technicianId: technicianId,
                    );
                  },
                  icon: const Icon(Icons.report_problem_outlined,
                      color: Color(0xFFDC2626)),
                  label: const Text(
                    'Raise Job Dispute',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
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
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text('Report scheduling issue'),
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
    double baseAmountNpr,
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
      originalBookingAmount: baseAmountNpr,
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

  Future<void> _submitLabourQuotation(BuildContext context) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final amount = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Labour quotation'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Labour price (NPR)',
              hintText: 'Materials are requested separately',
            ),
            validator: (value) {
              final parsed = double.tryParse(value?.trim() ?? '');
              if (parsed == null ||
                  !parsed.isFinite ||
                  parsed <= 0 ||
                  parsed > 50000) {
                return 'Enter a price greater than NPR 0 and no more than NPR 50,000.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, double.parse(controller.text.trim()));
              }
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || !context.mounted) return;
    final viewModel = context.read<BookingViewModel>();
    final submitted = await viewModel.submitLabourQuotation(
      bookingId: booking.id,
      priceNpr: amount,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          submitted
              ? 'Labour quotation sent to the customer.'
              : viewModel.errorMessage ?? 'Unable to submit the quotation.',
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

class _ServiceHeader extends StatelessWidget {
  const _ServiceHeader({
    required this.serviceTitle,
    required this.problemName,
    required this.status,
  });

  final String serviceTitle;
  final String? problemName;
  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = serviceTitle.trim().isEmpty
        ? 'Service details unavailable'
        : serviceTitle.trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: const Icon(Icons.home_repair_service_outlined),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (problemName?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      problemName!.trim(),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 10),
                  _StatusChip(status: status),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = bookingStatusLabel(status);
    final isTerminal = const {
      'completed',
      'cancelled',
      'disputed',
    }.contains(status.trim().toLowerCase());
    final color = isTerminal
        ? theme.colorScheme.tertiary
        : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ConflictNotice extends StatelessWidget {
  const _ConflictNotice({required this.booking, required this.hasOpenConflict});

  final BookingModel booking;
  final bool hasOpenConflict;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Scheduling issue',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasOpenConflict
                  ? 'Waiting for the customer to respond. The current appointment remains in place.'
                  : 'The booking reflects the confirmed schedule.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            if (booking.schedulingConflictReason?.trim().isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Reason: ${booking.schedulingConflictReason}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            if (booking.schedulingConflictProposedDateKey != null &&
                booking.schedulingConflictProposedTime != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Proposed time: ${booking.schedulingConflictProposedDateKey} at ${booking.schedulingConflictProposedTime}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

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
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
