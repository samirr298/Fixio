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
        final startOfDay = DateTime(
          startOfWeek.year,
          startOfWeek.month,
          startOfWeek.day,
        );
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
        .where((r) => r.isPaid)
        .fold(0.0, (sum, r) => sum + r.grossAmount);
  }

  double get totalFees {
    return filteredRecords
        .where((r) => r.isPaid)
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
    return filteredRecords.where((r) => r.isPaid).length;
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
      _allRecords = await _earningsService.getTechnicianEarnings(technicianId);
    } catch (e) {
      _errorMessage =
          'Failed to retrieve earnings from Firestore: ${e.toString().replaceAll('Exception: ', '')}';
      debugPrint('LOAD EARNINGS ERROR: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Technician confirms cash payment received for authorized job (US-38)
  Future<bool> confirmCashPayment({
    required String paymentId,
    required String technicianId,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _earningsService.confirmCashPayment(
        paymentId: paymentId,
        technicianId: technicianId,
      );
      await loadEarnings(technicianId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      debugPrint('CONFIRM CASH PAYMENT VM ERROR: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
