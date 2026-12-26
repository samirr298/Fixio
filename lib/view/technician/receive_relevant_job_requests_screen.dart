import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../repository/booking_repository.dart';
import '../../viewmodel/booking_viewmodel.dart';

class ReceiveRelevantJobRequestsScreen extends StatelessWidget {
  const ReceiveRelevantJobRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final technicianId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Assigned Jobs'),
      ),
      body: technicianId == null
          ? const _MessageView(
              icon: Icons.lock_outline,
              message: 'Sign in as a technician to view assigned jobs.',
            )
          : StreamBuilder<List<BookingModel>>(
              stream: context.read<BookingRepository>().watchAssignedBookings(
                technicianId,
              ),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _MessageView(
                    icon: Icons.error_outline,
                    message: 'Unable to load assigned jobs. Please try again.',
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final bookings = snapshot.data ?? const <BookingModel>[];
                if (bookings.isEmpty) {
                  return const _MessageView(
                    icon: Icons.work_outline,
                    message: 'No jobs are currently assigned to you.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: bookings.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _AssignedBookingCard(booking: bookings[index]),
                );
              },
            ),
    );
  }
}

class _AssignedBookingCard extends StatelessWidget {
  final BookingModel booking;

  const _AssignedBookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final serviceTitle = booking.serviceDisplayName.isNotEmpty
        ? booking.serviceDisplayName
        : booking.category.trim().isNotEmpty
        ? booking.category
        : 'Service details unavailable';
    final appointment = booking.appointmentDate == null
        ? 'Not scheduled'
        : '${booking.appointmentDate!.toLocal().toString().split(' ').first}'
              '${booking.appointmentTime.trim().isEmpty ? '' : ' at ${booking.appointmentTime}'}';

    return Card(
      color: Colors.white,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              serviceTitle,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _BookingDetail(
              icon: Icons.info_outline,
              text: 'Status: ${booking.status}',
            ),
            _BookingDetail(
              icon: Icons.person_outline,
              text: booking.customerName.trim().isEmpty
                  ? 'Customer name unavailable'
                  : booking.customerName,
            ),
            _BookingDetail(
              icon: Icons.location_on_outlined,
              text: booking.address.trim().isEmpty
                  ? 'Address unavailable'
                  : booking.address,
            ),
            _BookingDetail(
              icon: Icons.calendar_today_outlined,
              text: appointment,
            ),
            if (booking.description.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(booking.description),
            ],
            if (const {
              'assigned',
              'accepted',
              'in_progress',
            }.contains(booking.status))
              Consumer<BookingViewModel>(
                builder: (context, viewModel, _) {
                  final nextStatus = switch (booking.status) {
                    'assigned' => 'accepted',
                    'accepted' => 'in_progress',
                    _ => 'completed',
                  };
                  final actionLabel = nextStatus == 'accepted'
                      ? 'Accept booking'
                      : nextStatus == 'in_progress'
                      ? 'Start job'
                      : 'Submit completion';

                  return Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: viewModel.isLoading
                            ? null
                            : () => _updateBookingStatus(
                                context,
                                viewModel,
                                nextStatus,
                              ),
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
                                    ? Icons.check
                                    : nextStatus == 'in_progress'
                                    ? Icons.play_arrow_rounded
                                    : Icons.task_alt,
                              ),
                        label: Text(actionLabel),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateBookingStatus(
    BuildContext context,
    BookingViewModel viewModel,
    String status,
  ) async {
    final success = await viewModel.updateAssignedBookingStatus(
      booking.id,
      status,
    );
    if (!context.mounted) return;

    final message = success
        ? status == 'accepted'
              ? 'Booking accepted.'
              : status == 'in_progress'
              ? 'Job started.'
              : 'Completion sent to the customer for confirmation.'
        : viewModel.errorMessage ?? 'Unable to update booking.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? const Color(0xFF15803D) : null,
      ),
    );
  }
}

class _BookingDetail extends StatelessWidget {
  final IconData icon;
  final String text;

  const _BookingDetail({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  final IconData icon;
  final String message;

  const _MessageView({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: const Color(0xFF64748B)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
