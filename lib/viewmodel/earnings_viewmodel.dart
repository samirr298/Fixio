import 'package:flutter/material.dart';
import '../model/earnings_record_model.dart';
import '../services/earnings_firestore_service.dart';

class EarningsViewModel extends ChangeNotifier {
  final EarningsFirestoreService _earningsService;

  EarningsViewModel({EarningsFirestoreService? earningsService})
      : _earningsService = earningsService ?? EarningsFirestoreService();

  List<EarningsRecordModel> _allRecords = [];
  String _selectedFilter = 'This Month'; // 'Today', 'This Week', 'This Month', 'Last Month', 'Custom'
  DateTimeRange? _customDateRange;

  bool _isLoading = false;
  String? _errorMessage;

  List<EarningsRecordModel> get allRecords => _allRecords;
  String get selectedFilter => _selectedFilter;
  DateTimeRange? get customDateRange => _customDateRange;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Filtered Records according to date boundaries
  List<EarningsRecordModel> get filteredRecords {
    final now = DateTime.now();

    return _allRecords.where((record) {
      final date = record.completedAt;

      if (_selectedFilter == 'Today') {
        return date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;
      } else if (_selectedFilter == 'This Week') {
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final startOfDay = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        return date.isAfter(startOfDay.subtract(const Duration(seconds: 1)));
      } else if (_selectedFilter == 'This Month') {
        return date.year == now.year && date.month == now.month;
      } else if (_selectedFilter == 'Last Month') {
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final year = now.month == 1 ? now.year - 1 : now.year;
        return date.year == year && date.month == lastMonth;
      } else if (_selectedFilter == 'Custom' && _customDateRange != null) {
        final start = DateTime(
          _customDateRange!.start.year,
          _customDateRange!.start.month,
          _customDateRange!.start.day,
        );
        final end = DateTime(
          _customDateRange!.end.year,
          _customDateRange!.end.month,
          _customDateRange!.end.day,
          23,
          59,
          59,
        );
        return date.isAfter(start.subtract(const Duration(seconds: 1))) &&
            date.isBefore(end.add(const Duration(seconds: 1)));
      }

      return true;
    }).toList();
  }

  // Financial Calculations (Acceptance Criteria #2 & #4)
  double get totalGrossEarnings {
    return filteredRecords
        .where((r) => r.isCompleted)
        .fold(0.0, (sum, r) => sum + r.grossAmount);
  }

  double get totalFees {
    return filteredRecords
        .where((r) => r.isCompleted)
        .fold(0.0, (sum, r) => sum + r.platformFee);
  }

  double get totalNetEarnings {
    return totalGrossEarnings - totalFees;
  }

  double get totalPendingEarnings {
    return filteredRecords
        .where((r) => r.isPending)
        .fold(0.0, (sum, r) => sum + r.grossAmount);
  }

  int get completedJobsCount {
    return filteredRecords.where((r) => r.isCompleted).length;
  }

  // Set Date Filter
  void setFilter(String filter, {DateTimeRange? customRange}) {
    _selectedFilter = filter;
    if (filter == 'Custom') {
      _customDateRange = customRange;
    }
    notifyListeners();
  }

  // Load Earnings from Firestore
  Future<void> loadEarnings(String technicianId) async {
    if (technicianId.isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      var records = await _earningsService.getTechnicianEarnings(technicianId);

      // Seed initial sample data if Firestore collection has no entries for this technician
      if (records.isEmpty) {
        await _seedInitialData(technicianId);
        records = await _earningsService.getTechnicianEarnings(technicianId);
      }

      _allRecords = records;
    } catch (e) {
      _errorMessage = 'Failed to retrieve earnings from Firestore: ${e.toString().replaceAll('Exception: ', '')}';
      debugPrint('LOAD EARNINGS ERROR: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Seed initial realistic sample transaction records in Firestore
  Future<void> _seedInitialData(String technicianId) async {
    final now = DateTime.now();
    final sampleData = [
      EarningsRecordModel(
        id: 'PAY-89012',
        technicianId: technicianId,
        bookingId: 'FX-EMG-9402',
        serviceTitle: 'Emergency Pipe Leak Repair',
        grossAmount: 150.0,
        platformFee: 15.0,
        netAmount: 135.0,
        paymentStatus: 'completed',
        paymentMethod: 'Credit Card',
        completedAt: now.subtract(const Duration(hours: 3)),
        notes: '24/7 Rapid SOS Dispatch',
      ),
      EarningsRecordModel(
        id: 'PAY-89011',
        technicianId: technicianId,
        bookingId: 'FIX-89201',
        serviceTitle: 'Drain Cleaning & Hydro-Jetting',
        grossAmount: 120.0,
        platformFee: 12.0,
        netAmount: 108.0,
        paymentStatus: 'completed',
        paymentMethod: 'Digital Wallet',
        completedAt: now.subtract(const Duration(days: 1, hours: 4)),
        notes: 'Standard appointment',
      ),
      EarningsRecordModel(
        id: 'PAY-89010',
        technicianId: technicianId,
        bookingId: 'FX-EMG-9388',
        serviceTitle: 'Water Heater Valve Replacement',
        grossAmount: 200.0,
        platformFee: 20.0,
        netAmount: 180.0,
        paymentStatus: 'pending',
        paymentMethod: 'Bank Transfer',
        completedAt: now.subtract(const Duration(days: 2)),
        notes: 'Pending bank settlement',
      ),
      EarningsRecordModel(
        id: 'PAY-89009',
        technicianId: technicianId,
        bookingId: 'FIX-89145',
        serviceTitle: 'Tap & Shower Fixture Repair',
        grossAmount: 85.0,
        platformFee: 8.5,
        netAmount: 76.5,
        paymentStatus: 'completed',
        paymentMethod: 'Cash on Completion',
        completedAt: now.subtract(const Duration(days: 4)),
      ),
      EarningsRecordModel(
        id: 'PAY-89008',
        technicianId: technicianId,
        bookingId: 'FIX-89110',
        serviceTitle: 'Bathroom Plumbing Audit',
        grossAmount: 95.0,
        platformFee: 9.5,
        netAmount: 85.5,
        paymentStatus: 'completed',
        paymentMethod: 'Credit Card',
        completedAt: now.subtract(const Duration(days: 8)),
      ),
      EarningsRecordModel(
        id: 'PAY-89007',
        technicianId: technicianId,
        bookingId: 'FX-EMG-9250',
        serviceTitle: 'Main Shut-Off Valve Fix',
        grossAmount: 180.0,
        platformFee: 18.0,
        netAmount: 162.0,
        paymentStatus: 'refunded',
        paymentMethod: 'Credit Card',
        completedAt: now.subtract(const Duration(days: 12)),
        notes: 'Customer cancellation refund',
      ),
    ];

    for (var record in sampleData) {
      await _earningsService.saveEarningsRecord(record);
    }
  }
}
