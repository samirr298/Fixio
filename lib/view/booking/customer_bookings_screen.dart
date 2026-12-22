import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import 'booking_screen.dart';
import 'reschedule_cancel_booking_screen.dart';

String? activeBookingStatusLabel(String status) {
  final normalized = status
      .trim()
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  switch (normalized) {
    case 'pending':
    case 'rescheduled':
      return 'Pending';
    case 'assigned':
    case 'confirmed':
      return 'Confirmed';
    case 'accepted':
      return 'Accepted';
    case 'in progress':
    case 'inprogress':
      return 'In Progress';
    default:
      return null;
  }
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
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
                  backgroundColor: const Color(0xFF0066FF),
                  foregroundColor: Colors.white,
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
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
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

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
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
                      color: Color(0xFF0F172A),
                      fontSize: 16,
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
            const SizedBox(height: 14),
            if (booking.status == 'pending' &&
                booking.assignedTechnicianId == null) ...[
              _DispatchStatusPanel(booking: booking),
              const SizedBox(height: 8),
            ],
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
                child: const Text('View Details'),
              ),
            ),
          ],
        ),
      ),
    );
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

  String get _statusMessage => switch (widget.booking.dispatchStatus) {
    'offered' =>
      'Sent to eligible technicians. Waiting for the first acceptance.',
    'no_eligible_technician' => 'No technician currently matches this service, location, and appointment time.',
    'invalid_request' =>
      'The booking location or schedule needs to be updated.',
    _ => 'Technician matching has not been confirmed yet.',
  };

  Future<void> _retryDispatch() async {
    setState(() => _isRetrying = true);
    final viewModel = context.read<BookingViewModel>();
    final status = await viewModel.dispatchBooking(widget.booking.id);
    if (!mounted) return;
    setState(() => _isRetrying = false);
    final message = status == 'offered'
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
            label: Text(_isRetrying ? 'Retrying' : 'Retry dispatch'),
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
    return Container(
      constraints: const BoxConstraints(maxWidth: 112),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF1D4ED8),
          fontSize: 12,
          fontWeight: FontWeight.w700,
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            softWrap: true,
            style: const TextStyle(color: Color(0xFF475569), fontSize: 14),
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
