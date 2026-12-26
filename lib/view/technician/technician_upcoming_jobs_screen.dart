import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import 'review_job_details_screen.dart';
import 'technician_work_history_screen.dart';

class TechnicianUpcomingJobsScreen extends StatefulWidget {
  final String technicianId;

  const TechnicianUpcomingJobsScreen({super.key, required this.technicianId});

  @override
  State<TechnicianUpcomingJobsScreen> createState() =>
      _TechnicianUpcomingJobsScreenState();
}

class _TechnicianUpcomingJobsScreenState
    extends State<TechnicianUpcomingJobsScreen> {
  String _selectedFilter = 'All'; // 'All', 'Upcoming', 'Conflicts', 'Completed'

  @override
  Widget build(BuildContext context) {
    final bookingViewModel = context.read<BookingViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Upcoming Jobs & Schedule (US-42)',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'View work history',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TechnicianWorkHistoryScreen(
                  technicianId: widget.technicianId,
                ),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<BookingModel>>(
        stream: bookingViewModel.watchAssignedBookings(widget.technicianId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error.toString());
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final rawJobs = snapshot.data ?? const <BookingModel>[];
          return _buildScheduleView(rawJobs);
        },
      ),
    );
  }

  Widget _buildScheduleView(List<BookingModel> jobs) {
    // Sort jobs chronologically by appointmentDate and time (US-42 criterion 1)
    final sortedJobs = List<BookingModel>.from(jobs)
      ..sort((a, b) {
        final dateA = a.appointmentDate ?? DateTime(2099);
        final dateB = b.appointmentDate ?? DateTime(2099);
        final dateComp = dateA.compareTo(dateB);
        if (dateComp != 0) return dateComp;
        return a.appointmentTime.compareTo(b.appointmentTime);
      });

    // Detect slot conflict overlaps for scheduling rule highlighting (US-42 criterion 4)
    final activeJobs = sortedJobs
        .where(
          (job) => const {
            'assigned',
            'accepted',
            'rescheduled',
            'in_progress',
          }.contains(job.status.toLowerCase()),
        )
        .toList(growable: false);
    final Set<String> conflictingSlotIds = _detectOverlappingSlots(activeJobs);

    // Filter jobs based on selected tab
    final filteredJobs = sortedJobs.where((job) {
      if (_selectedFilter == 'Upcoming') {
        return job.status == 'assigned' ||
            job.status == 'accepted' ||
            job.status == 'rescheduled' ||
            job.status == 'in_progress';
      }
      if (_selectedFilter == 'Conflicts') {
        return conflictingSlotIds.contains(job.id);
      }
      if (_selectedFilter == 'Completed') {
        return job.status == 'completed';
      }
      return const {
        'assigned',
        'accepted',
        'rescheduled',
        'in_progress',
        'completion_pending_customer',
        'disputed',
      }.contains(job.status.toLowerCase());
    }).toList();

    return Column(
      children: [
        // Filter Tabs
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', filteredJobs.length),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Upcoming',
                  sortedJobs
                      .where(
                        (j) =>
                            j.status == 'assigned' ||
                            j.status == 'accepted' ||
                            j.status == 'rescheduled' ||
                            j.status == 'in_progress',
                      )
                      .length,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Conflicts',
                  sortedJobs
                      .where((j) => conflictingSlotIds.contains(j.id))
                      .length,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Completed',
                  sortedJobs.where((j) => j.status == 'completed').length,
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // Content
        Expanded(
          child: filteredJobs.isEmpty
              ? _buildEmptyScheduleView()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredJobs.length,
                  itemBuilder: (context, index) {
                    final job = filteredJobs[index];
                    final isSlotConflict = conflictingSlotIds.contains(job.id);
                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ReviewJobDetailsScreen(booking: job),
                        ),
                      ),
                      child: _buildJobCard(job, isSlotConflict),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int count) {
    final isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      selectedColor: const Color(0xFF0066FF),
      backgroundColor: const Color(0xFFF1F5F9),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFF475569),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        fontSize: 12,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedFilter = label);
        }
      },
    );
  }

  Widget _buildJobCard(BookingModel job, bool isSlotConflict) {
    final conflictStatus = job.schedulingConflictStatus?.trim().toLowerCase();
    final hasReportedConflict = conflictStatus?.isNotEmpty == true;
    final waitingForCustomer = const {
      'pending_review',
      'pending_customer_response',
    }.contains(conflictStatus);
    final dateStr = job.appointmentDate != null
        ? '${job.appointmentDate!.year}-${job.appointmentDate!.month.toString().padLeft(2, '0')}-${job.appointmentDate!.day.toString().padLeft(2, '0')}'
        : 'Date not set';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSlotConflict || hasReportedConflict
              ? const Color(0xFFD97706)
              : const Color(0xFFE2E8F0),
          width: isSlotConflict || hasReportedConflict ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Conflict Warning Banner if overlapping (US-42 criterion 4)
            if (isSlotConflict) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFD97706),
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Scheduling Conflict: Overlapping Appointment Slot!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (hasReportedConflict) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDBA74)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      waitingForCustomer
                          ? 'Scheduling issue — waiting for customer'
                          : 'Scheduling issue: ${_conflictStatusLabel(conflictStatus!)}',
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (job.schedulingConflictReason?.trim().isNotEmpty ==
                        true) ...[
                      const SizedBox(height: 4),
                      Text(job.schedulingConflictReason!),
                    ],
                    if (job.schedulingConflictProposedDateKey != null &&
                        job.schedulingConflictProposedTime != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Proposed: '
                        '${job.schedulingConflictProposedDateKey} at '
                        '${job.schedulingConflictProposedTime}',
                      ),
                    ],
                    if (waitingForCustomer) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'The current appointment remains scheduled until the customer responds.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Top Status & Service Name Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    job.serviceTitle.isNotEmpty
                        ? job.serviceTitle
                        : job.serviceName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                _buildStatusBadge(job.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Job ID: ${job.id}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
            const Divider(height: 20, color: Color(0xFFF1F5F9)),

            // Date & Time (US-42 criterion 2)
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Color(0xFF0066FF),
                ),
                const SizedBox(width: 8),
                Text(
                  '$dateStr at ${job.appointmentTime}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Customer Name & Contact (US-42 criterion 2)
            Row(
              children: [
                const Icon(
                  Icons.person_outline,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Text(
                  job.customerName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.phone_outlined,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 4),
                SelectableText(
                  job.customerPhone,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Address
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    job.address,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),

            if (job.accessNotes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 14,
                      color: Color(0xFF475569),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Access Note: ${job.accessNotes}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Estimated Amount Footer
            if (job.estimatedTotalNpr != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Est: NPR ${job.estimatedTotalNpr!.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _conflictStatusLabel(String status) {
    switch (status) {
      case 'pending_review':
      case 'pending_customer_response':
        return 'waiting for customer response';
      case 'rescheduled':
        return 'appointment rescheduled';
      case 'rejected':
        return 'customer rejected the proposed time';
      case 'cancelled':
        return 'booking cancelled';
      case 'resolved':
        return 'resolved';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  Widget _buildStatusBadge(String status) {
    Color bg = const Color(0xFFEFF6FF);
    Color fg = const Color(0xFF0066FF);
    String label = status.toUpperCase();

    switch (status) {
      case 'accepted':
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF16A34A);
        label = 'ACCEPTED';
        break;
      case 'completed':
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        label = 'COMPLETED';
        break;
      case 'rescheduled':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'RESCHEDULED';
        break;
      case 'assigned':
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF0066FF);
        label = 'ASSIGNED';
        break;
      case 'completion_pending_customer':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'AWAITING CUSTOMER';
        break;
      case 'disputed':
        bg = const Color(0xFFFFEDD5);
        fg = const Color(0xFFB45309);
        label = 'UNDER REVIEW';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }

  // US-42 Criterion 5: An empty schedule is shown clearly
  Widget _buildEmptyScheduleView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFEFF6FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.calendar_month_outlined,
                size: 48,
                color: Color(0xFF0066FF),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _selectedFilter == 'Completed'
                  ? 'No Completed Jobs'
                  : 'No Upcoming Jobs Scheduled',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _selectedFilter == 'Completed'
                  ? 'Completed bookings will appear here after you finish them. '
                        'Use the history button above to view all job records.'
                  : 'You currently have no scheduled jobs under this view filter. '
                        'Assigned service requests will appear here chronologically.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFDC2626),
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Unable to load upcoming schedule: $message',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Set<String> _detectOverlappingSlots(List<BookingModel> jobs) {
    final Set<String> conflictingIds = {};
    for (var i = 0; i < jobs.length; i++) {
      for (var j = i + 1; j < jobs.length; j++) {
        final jobA = jobs[i];
        final jobB = jobs[j];
        if (jobA.appointmentDate != null &&
            jobB.appointmentDate != null &&
            jobA.appointmentDate!.year == jobB.appointmentDate!.year &&
            jobA.appointmentDate!.month == jobB.appointmentDate!.month &&
            jobA.appointmentDate!.day == jobB.appointmentDate!.day &&
            jobA.appointmentTime.trim().toLowerCase() ==
                jobB.appointmentTime.trim().toLowerCase()) {
          conflictingIds.add(jobA.id);
          conflictingIds.add(jobB.id);
        }
      }
    }
    return conflictingIds;
  }
}
