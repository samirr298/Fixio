import 'package:flutter/material.dart';
import '../model/withdrawal_request_model.dart';
import '../services/earnings_firestore_service.dart';
import '../services/withdrawal_firestore_service.dart';

class WithdrawalViewModel extends ChangeNotifier {
  final WithdrawalFirestoreService _withdrawalService;
  final EarningsFirestoreService _earningsService;

  WithdrawalViewModel({
    WithdrawalFirestoreService? withdrawalService,
    EarningsFirestoreService? earningsService,
  })  : _withdrawalService = withdrawalService ?? WithdrawalFirestoreService(),
        _earningsService = earningsService ?? EarningsFirestoreService();

  List<WithdrawalRequestModel> _withdrawalRequests = [];
  double _eligibleNetEarnings = 0.0;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _successMessage;

  List<WithdrawalRequestModel> get withdrawalRequests => _withdrawalRequests;
  double get eligibleNetEarnings => _eligibleNetEarnings;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  // Reserved Amount = Pending + Processing + Paid requests (AC1 & AC4 & Formula)
  double get reservedWithdrawalAmount {
    return _withdrawalRequests
        .where((r) => r.isReserved)
        .fold(0.0, (sum, r) => sum + r.requestedAmount);
  }

  // Available Balance = Eligible Net Earnings - Reserved Amounts
  double get availableWithdrawalBalance {
    final balance = _eligibleNetEarnings - reservedWithdrawalAmount;
    return balance < 0 ? 0.0 : balance;
  }

  // Load Withdrawal & Earnings Data from Firestore
  Future<void> loadWithdrawalData(String technicianId) async {
    if (technicianId.isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // 1. Fetch US-39 Net Earnings
      final earningsRecords =
          await _earningsService.getTechnicianEarnings(technicianId);

      _eligibleNetEarnings = earningsRecords
          .where((r) => r.isCompleted)
          .fold(0.0, (sum, r) => sum + r.netAmount);

      // 2. Fetch US-40 Withdrawal Requests
      var requests =
          await _withdrawalService.getWithdrawalRequests(technicianId);

      // Seed initial sample withdrawal history if collection is empty
      if (requests.isEmpty) {
        await _seedInitialWithdrawalData(technicianId);
        requests =
            await _withdrawalService.getWithdrawalRequests(technicianId);
      }

      _withdrawalRequests = requests;
    } catch (e) {
      _errorMessage =
          'Failed to retrieve withdrawal data: ${e.toString().replaceAll('Exception: ', '')}';
      debugPrint('LOAD WITHDRAWAL DATA ERROR: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Submit Withdrawal Request (AC1, AC2, AC3, AC4)
  Future<WithdrawalRequestModel?> submitWithdrawalRequest({
    required String technicianId,
    required double amount,
    required String payoutMethod,
    required String accountHolderName,
    required String bankOrProviderName,
    required String accountNumber,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      if (technicianId.isEmpty) {
        throw Exception('Unauthenticated technician session.');
      }

      // Re-verify latest available balance from trusted source (Formula check)
      final earningsRecords =
          await _earningsService.getTechnicianEarnings(technicianId);
      final latestEligibleNet = earningsRecords
          .where((r) => r.isCompleted)
          .fold(0.0, (sum, r) => sum + r.netAmount);

      final latestRequests =
          await _withdrawalService.getWithdrawalRequests(technicianId);
      final latestReserved = latestRequests
          .where((r) => r.isReserved)
          .fold(0.0, (sum, r) => sum + r.requestedAmount);

      final latestAvailable = latestEligibleNet - latestReserved;

      // AC1 & AC4 Validation
      if (amount <= 0) {
        throw Exception('Withdrawal amount must be a positive monetary value.');
      }

      if (amount > latestAvailable) {
        throw Exception(
          'Requested amount (\$${amount.toStringAsFixed(2)}) exceeds your current available eligible balance (\$${latestAvailable.toStringAsFixed(2)}).',
        );
      }

      // AC2 Validation
      if (accountHolderName.trim().isEmpty) {
        throw Exception('Account holder name is required.');
      }

      if (bankOrProviderName.trim().isEmpty) {
        throw Exception('Bank or wallet provider name is required.');
      }

      if (accountNumber.trim().length < 4) {
        throw Exception('Please enter a valid account or phone identifier.');
      }

      // Mask sensitive identifier for privacy (e.g. •••• 4892)
      final cleanAcc = accountNumber.trim();
      final lastFour = cleanAcc.length >= 4
          ? cleanAcc.substring(cleanAcc.length - 4)
          : cleanAcc;
      final maskedIdentifier = '•••• $lastFour';

      // Generate Reference ID (AC3)
      final withdrawalId =
          'WTH-${(10000 + (DateTime.now().millisecondsSinceEpoch % 90000))}';

      final newRequest = WithdrawalRequestModel(
        id: withdrawalId,
        technicianId: technicianId,
        requestedAmount: amount,
        currency: 'USD',
        payoutMethod: payoutMethod,
        accountHolderName: accountHolderName.trim(),
        bankOrProviderName: bankOrProviderName.trim(),
        maskedAccountIdentifier: maskedIdentifier,
        status: 'pending', // Initial status (AC3)
        requestedAt: DateTime.now(),
      );

      // Save to Firestore
      await _withdrawalService.submitWithdrawalRequest(newRequest);

      // Refresh local state & lists
      await loadWithdrawalData(technicianId);

      _successMessage =
          'Withdrawal request $withdrawalId submitted successfully! Initial status: PENDING.';

      return newRequest;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      _errorMessage = errorStr;
      debugPrint('SUBMIT WITHDRAWAL ERROR: $e');
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Seed sample initial withdrawal request history if Firestore collection is empty
  Future<void> _seedInitialWithdrawalData(String technicianId) async {
    final now = DateTime.now();
    final sampleRequests = [
      WithdrawalRequestModel(
        id: 'WTH-90214',
        technicianId: technicianId,
        requestedAmount: 100.0,
        currency: 'USD',
        payoutMethod: 'Bank Transfer',
        accountHolderName: 'Navam Shrestha',
        bankOrProviderName: 'Nabil Bank',
        maskedAccountIdentifier: '•••• 4892',
        status: 'paid',
        requestedAt: now.subtract(const Duration(days: 10)),
        processedAt: now.subtract(const Duration(days: 9)),
        transactionReference: 'NBL-TXN-88401',
      ),
      WithdrawalRequestModel(
        id: 'WTH-90188',
        technicianId: technicianId,
        requestedAmount: 50.0,
        currency: 'USD',
        payoutMethod: 'Digital Wallet',
        accountHolderName: 'Navam Shrestha',
        bankOrProviderName: 'E-Sewa Wallet',
        maskedAccountIdentifier: '984****567',
        status: 'rejected',
        requestedAt: now.subtract(const Duration(days: 18)),
        processedAt: now.subtract(const Duration(days: 17)),
        rejectionReason:
            'Wallet phone number mismatch with verified technician profile.',
      ),
    ];

    for (var req in sampleRequests) {
      await _withdrawalService.submitWithdrawalRequest(req);
    }
  }
}
