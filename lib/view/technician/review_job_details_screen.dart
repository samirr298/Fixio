import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../model/booking_model.dart';
import 'report_scheduling_conflict_sheet.dart';

class ReviewJobDetailsScreen extends StatelessWidget {
  final BookingModel booking;

  const ReviewJobDetailsScreen({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    final technicianId = FirebaseAuth.instance.currentUser?.uid;
    if (technicianId == null || booking.assignedTechnicianId != technicianId) {
      return Scaffold(
        appBar: AppBar(title: const Text('Job details')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This booking is not assigned to the signed-in technician.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final serviceTitle = booking.serviceTitle.trim().isNotEmpty
        ? booking.serviceTitle
        : booking.serviceName.trim().isNotEmpty
        ? booking.serviceName
        : booking.category;

    final hasConflict = booking.schedulingConflictStatus != null &&
        booking.schedulingConflictStatus!.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Assigned job details'),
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
                      Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 20),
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
                    'Status: ${booking.schedulingConflictStatus} • Original appointment remains authoritative.',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF7F1D1D)),
                  ),
                  if (booking.schedulingConflictReason != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Reason: ${booking.schedulingConflictReason}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF7F1D1D)),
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
                      label: 'Access notes',
                      value: booking.accessNotes,
                    ),
                  if (booking.estimatedTotalNpr != null)
                    _DetailRow(
                      label: 'Estimate',
                      value:
                          'NPR ${booking.estimatedTotalNpr!.toStringAsFixed(2)}',
                    )
                  else if (booking.payoutRate?.trim().isNotEmpty == true)
                    _DetailRow(label: 'Estimate', value: booking.payoutRate!),
                ],
              ),
            ),
          ),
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
              icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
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
                color: isStatus ? const Color(0xFF2563EB) : const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
