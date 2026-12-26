import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../services/firestore_service.dart';
import '../../viewmodel/booking_viewmodel.dart';

class ScheduleEstimateScreen extends StatefulWidget {
  final BookingDraft draft;

  const ScheduleEstimateScreen({super.key, required this.draft});

  @override
  State<ScheduleEstimateScreen> createState() => _ScheduleEstimateScreenState();
}

class _ScheduleEstimateScreenState extends State<ScheduleEstimateScreen> {
  int? selectedDateIndex;
  int? selectedTimeIndex;
  bool _isSaving = false;
  bool _isCheckingAvailability = false;
  int _availabilityRequestId = 0;
  Set<String> _availableTimes = {};
  Map<String, String> _unavailableReasons = {};
  Map<String, Map<String, dynamic>> _pricingEstimatesByTime = {};
  String? _availabilityMessage;

  static const List<String> timeSlots = [
    '09:00 AM',
    '11:30 AM',
    '02:30 PM',
    '04:00 PM',
    '05:30 PM',
  ];

  List<DateTime> get dates {
    final today = DateTime.now();
    final firstAvailableDate = DateTime(today.year, today.month, today.day + 1);
    return List.generate(
      7,
      (index) => firstAvailableDate.add(Duration(days: index)),
    );
  }

  static const _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatDate(DateTime date) =>
      '${_weekdayNames[date.weekday - 1]}, ${date.day} ${_monthNames[date.month - 1]} ${date.year}';

  void _selectDate(int index) {
    setState(() {
      selectedDateIndex = index;
      selectedTimeIndex = null;
      _availableTimes = {};
      _unavailableReasons = {};
      _pricingEstimatesByTime = {};
      _availabilityMessage = null;
      _isCheckingAvailability = true;
    });
    unawaited(_loadAvailability(index));
  }

  Future<void> _loadAvailability(int dateIndex) async {
    final requestId = ++_availabilityRequestId;
    final bookingViewModel = context.read<BookingViewModel>();
    final result = await bookingViewModel.checkBookingAvailability(
      serviceId: widget.draft.serviceId,
      latitude: widget.draft.latitude,
      longitude: widget.draft.longitude,
      appointmentDate: dates[dateIndex],
      appointmentTimes: timeSlots,
      preferredTechnicianId: widget.draft.preferredTechnicianId,
    );
    if (!mounted || requestId != _availabilityRequestId) return;

    final rawTimes = result?['availableTimes'];
    if (result == null || rawTimes is! List) {
      setState(() {
        _isCheckingAvailability = false;
        _availabilityMessage =
            bookingViewModel.errorMessage ??
            'Unable to check availability. Please try again.';
      });
      return;
    }

    final availableTimes = rawTimes.whereType<String>().toSet();
    final rawReasons = result['unavailableReasons'];
    final reasons = <String, String>{};
    if (rawReasons is Map) {
      for (final entry in rawReasons.entries) {
        if (entry.key is String && entry.value is String) {
          reasons[entry.key as String] = entry.value as String;
        }
      }
    }
    final pricingEstimates = <String, Map<String, dynamic>>{};
    final rawPricingEstimates = result['pricingEstimatesByTime'];
    if (rawPricingEstimates is Map) {
      for (final entry in rawPricingEstimates.entries) {
        if (entry.key is String && entry.value is Map) {
          pricingEstimates[entry.key as String] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
    }
    final savedTechnicianMessage = result['savedTechnicianMessage'];
    setState(() {
      _isCheckingAvailability = false;
      _availableTimes = availableTimes;
      _unavailableReasons = reasons;
      _pricingEstimatesByTime = pricingEstimates;
      _availabilityMessage = savedTechnicianMessage is String
          ? savedTechnicianMessage
          : availableTimes.isEmpty
          ? reasons.isEmpty
                ? 'No eligible technician is available for this date.'
                : reasons.values.first
          : null;
    });
  }

  Future<void> _handleContinueToReview() async {
    if (selectedDateIndex == null || selectedTimeIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Please select both a date and a preferred time slot before proceeding.",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    final chosenDate = dates[selectedDateIndex!];
    final chosenTime = timeSlots[selectedTimeIndex!];
    if (!_availableTimes.contains(chosenTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose a time that is currently available.'),
        ),
      );
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("User session expired. Please log in again."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final bookingViewModel = Provider.of<BookingViewModel>(
      context,
      listen: false,
    );
    setState(() => _isSaving = true);

    try {
      widget.draft.validate();
      final userProfile = await FirestoreService().getUserData(
        uid: currentUser.uid,
      );
      if (userProfile == null ||
          userProfile.fullName.trim().isEmpty ||
          userProfile.phone.trim().isEmpty) {
        throw StateError(
          'Complete your name and phone number in your profile before booking.',
        );
      }

      final bookingId = FirebaseFirestore.instance
          .collection('bookings')
          .doc()
          .id;
      final newBooking = widget.draft.toBooking(
        id: bookingId,
        customerId: currentUser.uid,
        customerName: userProfile.fullName.trim(),
        customerPhone: userProfile.phone.trim(),
        appointmentDate: chosenDate,
        appointmentTime: chosenTime,
        createdAt: DateTime.now(),
      );
      newBooking.validateForCreation();

      final success = await bookingViewModel.createBooking(newBooking);
      if (!mounted) return;

      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              bookingViewModel.errorMessage ??
                  'Failed to save booking. Please try again.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final dispatchStatus = await bookingViewModel.dispatchBooking(bookingId);
      final dispatchError = bookingViewModel.errorMessage;
      if (!mounted) return;
      final dispatchMessage = switch (dispatchStatus) {
        'offered' =>
          widget.draft.preferredTechnicianId == null
              ? 'Your booking is saved and has been offered to eligible technicians. The first technician to accept will be assigned.'
              : 'Your saved technician gets the first offer if they are still saved and eligible. If they do not respond, you can offer the request to other eligible technicians from My Bookings.',
        'no_eligible_technician' => 'Your booking is saved, but no eligible technician matched the service, location, and selected working hours. You can retry from My Bookings.',
        null =>
          'Your booking is saved, but technicians could not be contacted${dispatchError == null ? '' : ': $dispatchError'}. You can retry from My Bookings.',
        _ =>
          'Your booking is saved. Dispatch status: $dispatchStatus. You can retry from My Bookings if needed.',
      };

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Colors.green.shade600,
                  size: 28,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Booking Request Saved',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$dispatchMessage The selected date and time are preferences; availability and the final quote still need confirmation.',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.blue.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Booking ID: $bookingId',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Preferred date: ${_formatDate(chosenDate)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Preferred time: $chosenTime',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Quote: Pending',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(this.context).pop(true);
                },
                child: const Text(
                  'Done',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError ? error.message.toString() : error.toString(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Schedule & Estimate",
              style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              "STEP 2 OF 3",
              style: TextStyle(
                color: Colors.blue,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Select Preferred Appointment Date",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 80,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: dates.length,
                itemBuilder: (context, index) {
                  final date = dates[index];
                  final isSelected = selectedDateIndex == index;
                  return GestureDetector(
                    onTap: () => _selectDate(index),
                    child: Container(
                      width: 64,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.blue.shade600
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.blue.shade700
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _monthNames[date.month - 1].toUpperCase(),
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white70
                                  : Colors.grey.shade600,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _weekdayNames[date.weekday - 1],
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              "Select Preferred Time",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (selectedDateIndex == null)
              const Text('Choose a date to check available appointment times.')
            else if (_isCheckingAvailability)
              const LinearProgressIndicator()
            else if (_availabilityMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _availabilityMessage!,
                  style: TextStyle(
                    color: _availableTimes.isEmpty
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Unavailable times are disabled. Availability is checked again when a technician accepts.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ...List.generate(timeSlots.length, (index) {
              final slot = timeSlots[index];
              final isSelected = selectedTimeIndex == index;
              final isAvailable = _availableTimes.contains(slot);
              final reason = _unavailableReasons[slot];
              return Tooltip(
                message: isAvailable
                    ? 'Available'
                    : reason ?? 'Choose a date to check availability.',
                child: GestureDetector(
                  onTap: isAvailable
                      ? () => setState(() => selectedTimeIndex = index)
                      : null,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: !isAvailable
                          ? Colors.grey.shade100
                          : isSelected
                          ? Colors.blue.shade50
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: !isAvailable
                            ? Colors.grey.shade300
                            : isSelected
                            ? Colors.blue.shade600
                            : Colors.grey.shade300,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: !isAvailable
                                  ? Colors.grey
                                  : isSelected
                                  ? Colors.blue.shade600
                                  : Colors.grey,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              slot,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: !isAvailable
                                    ? Colors.grey
                                    : isSelected
                                    ? Colors.blue.shade900
                                    : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                        if (!isAvailable)
                          const Text(
                            'Unavailable',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            if (selectedTimeIndex != null) ...[
              const SizedBox(height: 4),
              _SelectedTimeEstimate(
                estimate:
                    _pricingEstimatesByTime[timeSlots[selectedTimeIndex!]],
                customerBudgetPaisa: widget.draft.customerBudgetPaisa,
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isSaving ? null : _handleContinueToReview,
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    "Submit Booking Request",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SelectedTimeEstimate extends StatelessWidget {
  const _SelectedTimeEstimate({
    required this.estimate,
    required this.customerBudgetPaisa,
  });

  final Map<String, dynamic>? estimate;
  final int? customerBudgetPaisa;

  String _formatPaisa(int paisa) {
    final npr = paisa / 100;
    return 'NPR ${npr.toStringAsFixed(paisa % 100 == 0 ? 0 : 2)}';
  }

  @override
  Widget build(BuildContext context) {
    final minimum = estimate?['minimumPaisa'];
    final maximum = estimate?['maximumPaisa'];
    final valid =
        minimum is int && maximum is int && minimum >= 0 && maximum >= minimum;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.payments_outlined),
        title: Text(
          valid
              ? minimum == maximum
                    ? 'Estimated service price'
                    : 'Estimated service price range'
              : 'No price estimate available yet',
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              valid
                  ? minimum == maximum
                        ? _formatPaisa(minimum)
                        : '${_formatPaisa(minimum)} to ${_formatPaisa(maximum)}'
                  : 'A technician will need to confirm pricing for this service.',
            ),
            if (customerBudgetPaisa != null) ...[
              const SizedBox(height: 4),
              Text(
                'Your proposed budget: ${_formatPaisa(customerBudgetPaisa!)}'
                '${!valid
                    ? ''
                    : maximum <= customerBudgetPaisa!
                    ? ' · Within budget'
                    : minimum > customerBudgetPaisa!
                    ? ' · Estimate exceeds budget'
                    : ' · Estimate range overlaps budget'}',
              ),
            ],
          ],
        ),
        trailing: valid ? const Icon(Icons.info_outline, size: 18) : null,
      ),
    );
  }
}
