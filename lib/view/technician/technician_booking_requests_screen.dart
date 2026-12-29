import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../booking/history_date_filter.dart';
import '../../widgets/common/booking_pricing_card.dart';
import '../../widgets/common/slide_to_accept.dart';
import 'review_job_details_screen.dart';
import 'upload_job_photos_dialog.dart';

class TechnicianBookingRequestsScreen extends StatelessWidget {
  const TechnicianBookingRequestsScreen({
    super.key,
    required this.technicianId,
  });

  final String technicianId;

  @override
  Widget build(BuildContext context) {
    final bookingViewModel = context.read<BookingViewModel>();
    return StreamBuilder<List<BookingModel>>(
      stream: bookingViewModel.watchBookingOffers(technicianId),
      builder: (context, offersSnapshot) {
        if (offersSnapshot.hasError) {
          return const _BookingMessage(
            icon: Icons.error_outline,
            message: 'Unable to load new booking offers. Please try again.',
          );
        }
        if (offersSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final offers = offersSnapshot.data ?? const <BookingModel>[];
        return StreamBuilder<List<BookingModel>>(
          stream: bookingViewModel.watchAssignedBookings(technicianId),
          builder: (context, assignedSnapshot) {
            if (assignedSnapshot.hasError) {
              return const _BookingMessage(
                icon: Icons.error_outline,
                message: 'Unable to load your accepted bookings.',
              );
            }
            if (assignedSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final assigned =
                (assignedSnapshot.data ?? const <BookingModel>[])
                    .where(
                      (booking) =>
                          booking.status == 'accepted' ||
                          booking.status == 'assigned',
                    )
                    .toList()
                  ..sort(_sortByAppointment);

            if (offers.isEmpty && assigned.isEmpty) {
              return const _BookingMessage(
                icon: Icons.event_available_outlined,
                message: 'No regular service bookings are available right now.',
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (offers.isNotEmpty) ...[
                  _SectionHeading(
                    title: 'New offers',
                    count: offers.length,
                    color: const Color(0xFF2563EB),
                  ),
                  const SizedBox(height: 8),
                  ...offers.map(
                    (booking) =>
                        _BookingRequestCard(booking: booking, isOffer: true),
                  ),
                  const SizedBox(height: 12),
                ],
                if (assigned.isNotEmpty) ...[
                  _SectionHeading(
                    title: 'My scheduled work',
                    count: assigned.length,
                    color: const Color(0xFF059669),
                  ),
                  const SizedBox(height: 8),
                  ...assigned.map(
                    (booking) =>
                        _BookingRequestCard(booking: booking, isOffer: false),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  static int _sortByAppointment(BookingModel left, BookingModel right) {
    final leftDate =
        left.appointmentDate ?? DateTime.fromMillisecondsSinceEpoch(0);
    final rightDate =
        right.appointmentDate ?? DateTime.fromMillisecondsSinceEpoch(0);
    final dateComparison = leftDate.compareTo(rightDate);
    return dateComparison != 0
        ? dateComparison
        : left.appointmentTime.compareTo(right.appointmentTime);
  }
}

class TechnicianBookingHistoryScreen extends StatefulWidget {
  const TechnicianBookingHistoryScreen({super.key, required this.technicianId});

  final String technicianId;

  @override
  State<TechnicianBookingHistoryScreen> createState() =>
      _TechnicianBookingHistoryScreenState();
}

class _TechnicianBookingHistoryScreenState
    extends State<TechnicianBookingHistoryScreen> {
  DateTime _selectedDate = historyDateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BookingModel>>(
      stream: context.read<BookingViewModel>().watchAssignedBookings(
        widget.technicianId,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _BookingMessage(
            icon: Icons.error_outline,
            message: 'Unable to load completed service bookings.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final history =
            (snapshot.data ?? const <BookingModel>[])
                .where(
                  (booking) =>
                      booking.status == 'completed' ||
                      booking.status == 'cancelled',
                )
                .where(
                  (booking) =>
                      isOnHistoryDate(booking.appointmentDate, _selectedDate),
                )
                .toList()
              ..sort((left, right) {
                final leftDate =
                    left.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                final rightDate =
                    right.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                return rightDate.compareTo(leftDate);
              });
        return Column(
          children: [
            HistoryDateFilter(
              selectedDate: _selectedDate,
              onDateChanged: (date) => setState(() => _selectedDate = date),
            ),
            Expanded(
              child: history.isEmpty
                  ? const _BookingMessage(
                      icon: Icons.work_history_outlined,
                      message: 'No service booking history for this date.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: history.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final booking = history[index];
                        final title = booking.serviceDisplayName;
                        final isCompleted = booking.status == 'completed';
                        return Card(
                          color: const Color(0xFFF8FAFC),
                          child: ListTile(
                            title: Text(
                              title.isEmpty ? 'Service booking' : title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${isCompleted ? 'Completed' : 'Cancelled'}'
                              '${booking.appointmentDate == null ? '' : ' • ${MaterialLocalizations.of(context).formatMediumDate(booking.appointmentDate!)}'}',
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isCompleted
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                isCompleted ? 'Completed' : 'Cancelled',
                                style: TextStyle(
                                  color: isCompleted
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFF475569),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 8),
        CircleAvatar(
          radius: 11,
          backgroundColor: color.withValues(alpha: 0.1),
          child: Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

class _BookingRequestCard extends StatefulWidget {
  const _BookingRequestCard({required this.booking, required this.isOffer});

  final BookingModel booking;
  final bool isOffer;

  @override
  State<_BookingRequestCard> createState() => _BookingRequestCardState();
}

class _BookingRequestCardState extends State<_BookingRequestCard> {
  bool _isUpdating = false;

  String? get _assignedActionStatus => switch (widget.booking.status) {
    'assigned' => 'accepted',
    'accepted' => 'in_progress',
    'in_progress' => 'completed',
    _ => null,
  };

  Future<bool> _updateBooking({bool declineOffer = false}) async {
    if (declineOffer) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Decline this booking?'),
          content: const Text(
            'You will no longer receive this offer. It remains available to other technicians.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep offer'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Decline'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return false;
    }
    setState(() => _isUpdating = true);
    final viewModel = context.read<BookingViewModel>();
    final assignedActionStatus = _assignedActionStatus;

    if (!widget.isOffer && assignedActionStatus == 'completed') {
      setState(() => _isUpdating = false);
      final uploaded = await UploadJobPhotosDialog.show(
        context,
        booking: widget.booking,
      );
      return uploaded == true;
    }

    final success = widget.isOffer
        ? declineOffer
              ? await viewModel.declineBookingOffer(widget.booking.id)
              : await viewModel.acceptBookingOffer(
                  widget.booking.id,
                  expectedEstimateNpr: widget.booking.estimatedTotalNpr,
                )
        : assignedActionStatus == null
        ? false
        : await viewModel.updateAssignedBookingStatus(
            widget.booking.id,
            assignedActionStatus,
          );
    if (!mounted) return success;
    setState(() => _isUpdating = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? widget.isOffer
                    ? declineOffer
                          ? 'Booking declined.'
                          : 'Booking accepted and reserved for you.'
                    : assignedActionStatus == 'accepted'
                    ? 'Booking accepted.'
                    : assignedActionStatus == 'in_progress'
                    ? 'Job started.'
                    : 'Completion sent to the customer for confirmation.'
              : viewModel.errorMessage ?? 'Unable to update this booking.',
        ),
      ),
    );
    return success;
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final assignedActionStatus = _assignedActionStatus;
    final appointment = booking.appointmentDate == null
        ? 'Appointment date unavailable'
        : '${MaterialLocalizations.of(context).formatMediumDate(booking.appointmentDate!)}'
              '${booking.appointmentTime.isEmpty ? '' : ' • ${booking.appointmentTime}'}';
    final serviceTitle = booking.serviceDisplayName;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: widget.isOffer ? const Color(0xFFF8FAFF) : const Color(0xFFF0FDF4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: widget.isOffer
              ? const Color(0xFFBFDBFE)
              : const Color(0xFFD1FAE5),
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ReviewJobDetailsScreen(
                booking: booking,
                isOffer: widget.isOffer,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      serviceTitle.isEmpty ? 'Service booking' : serviceTitle,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const Text(
                    'View details →',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF2563EB),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              _BookingDetail(
                icon: Icons.calendar_month_outlined,
                text: appointment,
              ),
              _BookingDetail(
                icon: Icons.person_outline,
                text: booking.customerName.isEmpty
                    ? 'Customer details unavailable'
                    : booking.customerName,
              ),
              _BookingDetail(
                icon: Icons.location_on_outlined,
                text: booking.address.isEmpty
                    ? 'Service address unavailable'
                    : booking.address,
              ),
              if (booking.description.trim().isNotEmpty)
                _BookingDetail(
                  icon: Icons.notes_rounded,
                  text: booking.description,
                ),
              if (booking.accessNotes.trim().isNotEmpty)
                _BookingDetail(
                  icon: Icons.info_outline_rounded,
                  text: 'Customer guidance: ${booking.accessNotes}',
                ),
              BookingPricingCard(booking: booking, compact: true),
              const SizedBox(height: 10),
              if (widget.isOffer) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isUpdating
                            ? null
                            : () => _updateBooking(declineOffer: true),
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ReviewJobDetailsScreen(
                              booking: booking,
                              isOffer: true,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.description_outlined),
                        label: const Text('Full details'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_isUpdating)
                  const Center(child: CircularProgressIndicator())
                else
                  SlideToAccept(
                    label: 'Slide to accept booking',
                    onAccepted: _updateBooking,
                  ),
              ] else if (assignedActionStatus != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isUpdating ? null : _updateBooking,
                    icon: _isUpdating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            assignedActionStatus == 'accepted'
                                ? Icons.check_rounded
                                : assignedActionStatus == 'in_progress'
                                ? Icons.play_arrow_rounded
                                : Icons.task_alt_rounded,
                          ),
                    label: Text(
                      _isUpdating
                          ? 'Please wait'
                          : assignedActionStatus == 'accepted'
                          ? 'Accept booking'
                          : assignedActionStatus == 'in_progress'
                          ? 'Start job'
                          : 'Submit completion',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingDetail extends StatelessWidget {
  const _BookingDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(color: Color(0xFF475569))),
        ),
      ],
    ),
  );
}

class _BookingMessage extends StatelessWidget {
  const _BookingMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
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
