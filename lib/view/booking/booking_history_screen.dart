import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_history_model.dart';
import '../../model/booking_model.dart';
import '../../model/technician_directory_profile.dart';
import '../../viewmodel/booking_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import 'booking_history_detail_sheet.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  // Search & Filter States
  final TextEditingController searchController = TextEditingController();
  String selectedFilter = 'All';
  String selectedDateRange = 'All Time';

  String? searchError;
  final Map<String, Future<AssignedTechnicianProfile>> _technicianFutures = {};

  final List<String> filterTabs = ['All', 'Upcoming', 'Completed', 'Cancelled'];
  final List<String> dateRanges = [
    'All Time',
    'This Month',
    'Past 30 Days',
    'Past 90 Days',
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<AssignedTechnicianProfile> _loadTechnician(
    String bookingId,
    String technicianId,
  ) {
    return _technicianFutures.putIfAbsent(
      bookingId,
      () => context
          .read<TechnicianViewModel>()
          .technicianRepository
          .getAssignedTechnicianProfile(
            technicianId: technicianId,
            bookingId: bookingId,
          ),
    );
  }

  BookingHistoryModel _convertBookingToHistory(
    BookingModel booking,
    AssignedTechnicianProfile? technician, {
    bool loadingTechnician = false,
  }) => BookingHistoryModel.fromBooking(
    booking,
    technician: technician,
    loadingTechnician: loadingTechnician,
  );

  void _onSearchChanged(String val) {
    setState(() {
      if (val.isNotEmpty && val.trim().length < 2) {
        searchError = 'Search term must be at least 2 characters.';
      } else {
        searchError = null;
      }
    });
  }

  Widget _buildBookingListItem(BuildContext context, BookingModel booking) {
    final technicianId = booking.assignedTechnicianId;
    if (technicianId == null || technicianId.trim().isEmpty) {
      return _buildBookingCard(
        context,
        _convertBookingToHistory(booking, null),
      );
    }

    return FutureBuilder<AssignedTechnicianProfile>(
      future: _loadTechnician(booking.id, technicianId),
      builder: (context, snapshot) {
        return _buildBookingCard(
          context,
          _convertBookingToHistory(
            booking,
            snapshot.data,
            loadingTechnician:
                snapshot.connectionState == ConnectionState.waiting,
          ),
        );
      },
    );
  }

  Widget _buildBookingCard(BuildContext context, BookingHistoryModel item) {
    final estimateLabel = item.estimatedTotalNpr == null
        ? 'Estimate unavailable'
        : 'Rs. ${item.estimatedTotalNpr!.toStringAsFixed(0)}';
    final addressLabel = item.serviceAddress.trim().isEmpty
        ? 'Address unavailable'
        : item.serviceAddress;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item.bookingId,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.status == HistoryBookingStatus.completed
                        ? const Color(0xFFDCFCE7)
                        : item.status == HistoryBookingStatus.cancelled
                        ? const Color(0xFFFEE2E2)
                        : item.status == HistoryBookingStatus.unknown
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: item.status == HistoryBookingStatus.completed
                          ? const Color(0xFF16A34A)
                          : item.status == HistoryBookingStatus.cancelled
                          ? const Color(0xFFDC2626)
                          : item.status == HistoryBookingStatus.unknown
                          ? const Color(0xFF64748B)
                          : const Color(0xFF0066FF),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.serviceTitle,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$addressLabel • $estimateLabel',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 4),
            Text(
              item.specialistName,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          BookingHistoryDetailSheet(booking: item),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text(
                  'View Details',
                  style: TextStyle(fontSize: 11, color: Color(0xFF0F172A)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final bookingViewModel = Provider.of<BookingViewModel>(context);

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view booking history.')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        title: const Text(
          'Booking History (US-13)',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<List<BookingModel>>(
        stream: bookingViewModel.watchCustomerBookings(currentUser.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF0066FF)),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error loading bookings: ${snapshot.error}',
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            );
          }

          final rawBookings = snapshot.data ?? [];
          final query = searchController.text.trim().toLowerCase();
          final now = DateTime.now();

          final filteredList = rawBookings.where((booking) {
            final status = HistoryBookingStatus.fromBookingStatus(
              booking.status,
            );

            if (selectedFilter == 'Upcoming' &&
                (status != HistoryBookingStatus.upcoming &&
                    status != HistoryBookingStatus.rescheduled)) {
              return false;
            }
            if (selectedFilter == 'Completed' &&
                status != HistoryBookingStatus.completed) {
              return false;
            }
            if (selectedFilter == 'Cancelled' &&
                status != HistoryBookingStatus.cancelled) {
              return false;
            }

            final date = booking.appointmentDate;
            if (selectedDateRange == 'This Month' &&
                (date == null ||
                    date.month != now.month ||
                    date.year != now.year)) {
              return false;
            }
            if (selectedDateRange == 'Past 30 Days' &&
                (date == null ||
                    date.isAfter(now) ||
                    date.isBefore(now.subtract(const Duration(days: 30))))) {
              return false;
            }
            if (selectedDateRange == 'Past 90 Days' &&
                (date == null ||
                    date.isAfter(now) ||
                    date.isBefore(now.subtract(const Duration(days: 90))))) {
              return false;
            }

            if (query.isNotEmpty) {
              final matchesTitle = booking.serviceTitle.toLowerCase().contains(
                query,
              );
              final matchesTechnicianId =
                  booking.assignedTechnicianId?.toLowerCase().contains(query) ??
                  false;
              final matchesId = booking.id.toLowerCase().contains(query);
              final matchesCategory = booking.category.toLowerCase().contains(
                query,
              );
              return matchesTitle ||
                  matchesTechnicianId ||
                  matchesId ||
                  matchesCategory;
            }

            return true;
          }).toList();

          return Column(
            children: [
              // Search & Filter Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search bookings by service, ID, or pro...',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 20,
                          color: Colors.grey,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF0066FF),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    if (searchError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        searchError!,
                        style: const TextStyle(color: Colors.red, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),

              // Filter Tabs
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filterTabs.length,
                  itemBuilder: (context, index) {
                    final tab = filterTabs[index];
                    final isSelected = selectedFilter == tab;
                    return GestureDetector(
                      onTap: () => setState(() => selectedFilter = tab),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF0066FF)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tab,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // Booking List
              Expanded(
                child: filteredList.isEmpty
                    ? Center(
                        child: Text(
                          rawBookings.isEmpty
                              ? 'No bookings yet.'
                              : 'No bookings match these filters.',
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: filteredList.length,
                        itemBuilder: (context, index) {
                          return _buildBookingListItem(
                            context,
                            filteredList[index],
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
