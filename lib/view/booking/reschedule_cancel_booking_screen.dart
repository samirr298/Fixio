import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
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
        return _buildBooking(context, booking);
      },
    ),
  );

  Widget _buildBooking(BuildContext context, BookingModel booking) {
    final canManage = _canManage(booking.status);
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
        if (booking.estimatedTotalNpr != null)
          _BookingDetail(
            label: 'Estimate',
            value: booking.estimatedTotalNpr!.toString(),
          ),
        if (booking.assignedTechnicianId?.trim().isNotEmpty == true) ...[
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
        if (!canManage) ...[
          const SizedBox(height: 16),
          const Text('This booking can no longer be changed.'),
        ],
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: canManage
              ? () async {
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
              : null,
          icon: const Icon(Icons.calendar_month),
          label: const Text('Reschedule appointment'),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: canManage
              ? () async {
                  await CancelBookingSheet.show(
                    context,
                    booking: booking,
                    onBookingCancelled: _reloadBooking,
                  );
                }
              : null,
          icon: const Icon(Icons.cancel_outlined),
          label: const Text('Cancel booking'),
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
        ),
      ],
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
