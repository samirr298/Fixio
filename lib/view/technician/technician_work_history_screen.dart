import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../model/emergency_request_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../booking/history_date_filter.dart';
import '../emergency/emergency_request_stream.dart';
import 'review_job_details_screen.dart';

class TechnicianWorkHistoryScreen extends StatefulWidget {
  const TechnicianWorkHistoryScreen({super.key, required this.technicianId});

  final String technicianId;

  @override
  State<TechnicianWorkHistoryScreen> createState() =>
      _TechnicianWorkHistoryScreenState();
}

class _TechnicianWorkHistoryScreenState
    extends State<TechnicianWorkHistoryScreen> {
  DateTime _selectedDate = historyDateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Work history')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: HistoryDateFilter(
              selectedDate: _selectedDate,
              onDateChanged: (date) => setState(() => _selectedDate = date),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<BookingModel>>(
              stream: context.read<BookingViewModel>().watchAssignedBookings(
                widget.technicianId,
              ),
              builder: (context, bookingsSnapshot) {
                if (bookingsSnapshot.hasError) {
                  return const _HistoryMessage(
                    message: 'Unable to load service booking history.',
                  );
                }
                if (bookingsSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                return StreamBuilder<List<EmergencyRequestModel>>(
                  stream: context
                      .read<EmergencyViewModel>()
                      .watchTechnicianEmergencyRequests(widget.technicianId),
                  builder: (context, emergenciesSnapshot) {
                    if (emergenciesSnapshot.hasError) {
                      return const _HistoryMessage(
                        message: 'Unable to load emergency work history.',
                      );
                    }
                    if (emergenciesSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final bookings =
                        (bookingsSnapshot.data ?? const <BookingModel>[])
                            .where(
                              (booking) =>
                                  const {
                                    'completed',
                                    'cancelled',
                                  }.contains(booking.status.toLowerCase()) &&
                                  isOnHistoryDate(
                                    booking.appointmentDate ??
                                        booking.createdAt,
                                    _selectedDate,
                                  ),
                            )
                            .toList()
                          ..sort((a, b) {
                            final aDate =
                                a.appointmentDate ??
                                a.createdAt ??
                                DateTime.fromMillisecondsSinceEpoch(0);
                            final bDate =
                                b.appointmentDate ??
                                b.createdAt ??
                                DateTime.fromMillisecondsSinceEpoch(0);
                            return bDate.compareTo(aDate);
                          });
                    final emergencies =
                        (emergenciesSnapshot.data ??
                                const <EmergencyRequestModel>[])
                            .where(
                              (request) =>
                                  const {
                                    'completed',
                                    'cancelled',
                                  }.contains(request.status.toLowerCase()) &&
                                  isOnHistoryDate(
                                    request.updatedAt ?? request.createdAt,
                                    _selectedDate,
                                  ),
                            )
                            .toList()
                          ..sort((a, b) {
                            final aDate =
                                a.updatedAt ??
                                a.createdAt ??
                                DateTime.fromMillisecondsSinceEpoch(0);
                            final bDate =
                                b.updatedAt ??
                                b.createdAt ??
                                DateTime.fromMillisecondsSinceEpoch(0);
                            return bDate.compareTo(aDate);
                          });

                    if (bookings.isEmpty && emergencies.isEmpty) {
                      return const _HistoryMessage(
                        message:
                            'No completed or cancelled jobs for this date.',
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        if (bookings.isNotEmpty) ...[
                          _HistorySectionHeader(
                            title: 'Service bookings',
                            count: bookings.length,
                          ),
                          for (final booking in bookings)
                            _BookingHistoryCard(booking: booking),
                        ],
                        if (emergencies.isNotEmpty) ...[
                          _HistorySectionHeader(
                            title: 'Emergency jobs',
                            count: emergencies.length,
                          ),
                          for (final request in emergencies)
                            _EmergencyHistoryCard(request: request),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingHistoryCard extends StatelessWidget {
  const _BookingHistoryCard({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final completed = booking.status.toLowerCase() == 'completed';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ReviewJobDetailsScreen(booking: booking),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.home_repair_service_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      booking.serviceDisplayName.isEmpty
                          ? 'Service booking'
                          : booking.serviceDisplayName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  _HistoryStatus(completed: completed),
                ],
              ),
              const SizedBox(height: 10),
              Text('Customer: ${booking.customerName}'),
              if (booking.address.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Address: ${booking.address}'),
              ],
              if (booking.description.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Work: ${booking.description}'),
              ],
              if (booking.accessNotes.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Customer guidance: ${booking.accessNotes}'),
              ],
              const SizedBox(height: 8),
              const Text(
                'Tap to view full job details',
                style: TextStyle(color: Color(0xFF2563EB), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmergencyHistoryCard extends StatelessWidget {
  const _EmergencyHistoryCard({required this.request});

  final EmergencyRequestModel request;

  @override
  Widget build(BuildContext context) {
    final completed = request.status.toLowerCase() == 'completed';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: const Icon(Icons.emergency_outlined, color: Color(0xFFDC2626)),
        title: Text(
          request.category.isEmpty ? 'Emergency job' : request.category,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        trailing: _HistoryStatus(completed: completed),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _HistoryDetail(label: 'Customer', value: request.customerName),
          _HistoryDetail(
            label: 'Status',
            value: emergencyStatusLabel(request.status),
          ),
          _HistoryDetail(label: 'Description', value: request.description),
          if (request.address.trim().isNotEmpty)
            _HistoryDetail(label: 'Address', value: request.address),
          if (request.customerPhone.trim().isNotEmpty)
            _HistoryDetail(label: 'Phone', value: request.customerPhone),
          if (request.hasValidCoordinates)
            _HistoryDetail(
              label: 'Coordinates',
              value:
                  '${request.latitude.toStringAsFixed(5)}, ${request.longitude.toStringAsFixed(5)}',
            ),
        ],
      ),
    );
  }
}

class _HistoryDetail extends StatelessWidget {
  const _HistoryDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: Text(value.isEmpty ? 'Not provided' : value)),
        ],
      ),
    );
  }
}

class _HistorySectionHeader extends StatelessWidget {
  const _HistorySectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Text(
        '$title ($count)',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _HistoryStatus extends StatelessWidget {
  const _HistoryStatus({required this.completed});

  final bool completed;

  @override
  Widget build(BuildContext context) {
    final color = completed ? const Color(0xFF15803D) : const Color(0xFF64748B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        completed ? 'Completed' : 'Cancelled',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
