import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../emergency/customer_emergency_history_screen.dart';
import 'history_date_filter.dart';

class BookingHistoryScreen extends StatefulWidget {
  final String customerId;

  const BookingHistoryScreen({super.key, required this.customerId});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  DateTime _selectedDate = historyDateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'Booking History',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Services'),
              Tab(text: 'Emergency SOS'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            widget.customerId.trim().isEmpty
                ? const Center(
                    child: Text(
                      'Please sign in to view your booking history.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  )
                : StreamBuilder<List<BookingModel>>(
                    stream: context
                        .read<BookingViewModel>()
                        .watchCustomerBookings(widget.customerId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              'Error loading booking history: ${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFDC2626)),
                            ),
                          ),
                        );
                      }

                      final bookings = snapshot.data ?? [];
                      final historyBookings = bookings.where((b) {
                        final status = b.status.trim().toLowerCase();
                        return (status == 'completed' ||
                                status == 'cancelled') &&
                            isOnHistoryDate(b.appointmentDate, _selectedDate);
                      }).toList();

                      return Column(
                        children: [
                          HistoryDateFilter(
                            selectedDate: _selectedDate,
                            onDateChanged: (date) =>
                                setState(() => _selectedDate = date),
                          ),
                          Expanded(
                            child: historyBookings.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 64,
                                          height: 64,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFF1F5F9),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.history_rounded,
                                            size: 32,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'No booking history for this date',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Choose another date to view past bookings.',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: historyBookings.length,
                                    separatorBuilder: (context, index) =>
                                        const SizedBox(height: 12),
                                    itemBuilder: (context, index) {
                                      final booking = historyBookings[index];
                                      final isCompleted =
                                          booking.status.trim().toLowerCase() ==
                                          'completed';
                                      return Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    booking
                                                            .serviceDisplayName
                                                            .isNotEmpty
                                                        ? booking
                                                              .serviceDisplayName
                                                        : 'Service unavailable',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                      color: Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: isCompleted
                                                        ? const Color(
                                                            0xFFDCFCE7,
                                                          )
                                                        : const Color(
                                                            0xFFFEF2F2,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    isCompleted
                                                        ? 'Completed'
                                                        : 'Cancelled',
                                                    style: TextStyle(
                                                      color: isCompleted
                                                          ? const Color(
                                                              0xFF16A34A,
                                                            )
                                                          : const Color(
                                                              0xFFDC2626,
                                                            ),
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'Category: ${booking.category}',
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Address: ${booking.address}',
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                fontSize: 13,
                                              ),
                                            ),
                                            if (booking
                                                .description
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                'Notes: ${booking.description}',
                                                style: const TextStyle(
                                                  color: Color(0xFF64748B),
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
            CustomerEmergencyHistoryScreen(
              customerId: widget.customerId,
              embedded: true,
            ),
          ],
        ),
      ),
    );
  }
}
