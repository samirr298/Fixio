import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/earnings_record_model.dart';
import '../../model/user_model.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/earnings_viewmodel.dart';
import 'request_withdrawal_screen.dart';

class EarningsSummaryScreen extends StatefulWidget {
  final UserModel? user;

  const EarningsSummaryScreen({super.key, this.user});

  @override
  State<EarningsSummaryScreen> createState() => _EarningsSummaryScreenState();
}

class _EarningsSummaryScreenState extends State<EarningsSummaryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTechnicianEarnings();
    });
  }

  String? get _resolvedUid {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser != null && authUser.uid.isNotEmpty) {
      return authUser.uid;
    }
    if (widget.user != null && widget.user!.uid.isNotEmpty) {
      return widget.user!.uid;
    }
    final authVm = context.read<AuthViewModel>();
    return authVm.currentUser?.uid;
  }

  void _loadTechnicianEarnings() {
    final uid = _resolvedUid;
    if (uid == null || uid.isEmpty) return;
    context.read<EarningsViewModel>().loadEarnings(uid);
  }

  void _showCustomDateRangePicker() async {
    final vm = context.read<EarningsViewModel>();
    final initialRange =
        vm.customDateRange ??
        DateTimeRange(
          start: DateTime.now().subtract(const Duration(days: 30)),
          end: DateTime.now(),
        );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: initialRange,
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0066FF),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      vm.setFilter('Custom', customRange: picked);
    }
  }

  void _showRecordDetailsBottomSheet(EarningsRecordModel record) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Earnings Breakdown',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  _buildStatusPill(record.paymentStatus),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Payment Ref: ${record.id} • Job: ${record.bookingId}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),

              // Detail List
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _detailRow('Service Title', record.serviceTitle),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _detailRow(
                      'Gross Amount Charged',
                      'NPR ${record.grossAmount.toStringAsFixed(2)}',
                      textColor: const Color(0xFF0F172A),
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _detailRow(
                      'Platform Fees & Deductions',
                      '-NPR ${record.platformFee.toStringAsFixed(2)}',
                      textColor: const Color(0xFFDC2626),
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _detailRow(
                      'Net Payout Amount',
                      'NPR ${record.netAmount.toStringAsFixed(2)}',
                      textColor: const Color(0xFF16A34A),
                      isBold: true,
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _detailRow('Payment Method', record.paymentMethod),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _detailRow(
                      'Transaction Timestamp',
                      '${record.completedAt.day}/${record.completedAt.month}/${record.completedAt.year} ${record.completedAt.hour}:${record.completedAt.minute.toString().padLeft(2, '0')}',
                    ),
                    if (record.notes != null) ...[
                      const Divider(height: 20, color: Color(0xFFE2E8F0)),
                      _detailRow('Notes', record.notes!),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // AC3: Electronic payment lock notice or Cash confirmation button
              if (record.isElectronicPayment) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: const [
                      Icon(
                        Icons.lock_outline,
                        color: Color(0xFF64748B),
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Verified via Electronic Payment Gateway. Status cannot be manually modified.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (record.canConfirmCash) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _showConfirmCashDialog(record);
                    },
                    icon: const Icon(Icons.price_check, color: Colors.white),
                    label: const Text(
                      'Confirm Cash Payment Received',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Close Breakdown',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(
    String label,
    String value, {
    Color? textColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: textColor ?? const Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EarningsViewModel>(
      builder: (context, vm, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),

          // Header App Bar (Section A)
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF0F172A),
              ),
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
            ),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Earnings Summary',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Track your income, fees, and net payouts',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          RequestWithdrawalScreen(user: widget.user),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.outbox_rounded,
                  size: 16,
                  color: Color(0xFF0066FF),
                ),
                label: const Text(
                  'Withdraw',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Color(0xFF0066FF),
                ),
                onPressed: _resolvedUid == null
                    ? null
                    : _loadTechnicianEarnings,
              ),
            ],
          ),

          body: _resolvedUid == null
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Sign in as a technician to view earnings.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : vm.isLoading
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text(
                        'Retrieving earnings from Firestore...',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Error State Banner (Section F)
                      if (vm.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: Color(0xFFDC2626),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  vm.errorMessage!,
                                  style: const TextStyle(
                                    color: Color(0xFFB91C1C),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              ElevatedButton(
                                onPressed: _loadTechnicianEarnings,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFDC2626),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                                child: const Text(
                                  'Retry',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Date Range Filter Bar (Section C)
                      _buildDateRangeFilterBar(vm),

                      const SizedBox(height: 20),

                      // Financial Overview Cards (Section B)
                      _buildOverviewCardsGrid(vm),

                      const SizedBox(height: 24),

                      // Visual Earnings Breakdown Chart (Section D)
                      _buildEarningsChartSection(vm),

                      const SizedBox(height: 24),

                      // Completed Jobs / History (Section E)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Completed Jobs & Payouts',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            '${vm.filteredRecords.length} Records',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // History List or Empty State (Section E & F)
                      if (vm.filteredRecords.isEmpty)
                        _buildEmptyState(vm)
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: vm.filteredRecords.length,
                          itemBuilder: (context, index) {
                            final record = vm.filteredRecords[index];
                            return _buildRecordCard(record);
                          },
                        ),

                      const SizedBox(height: 32),
                    ],
                  ),
                ),
        );
      },
    );
  }

  // Section C: Date Range Filter Pills
  Widget _buildDateRangeFilterBar(EarningsViewModel vm) {
    final filters = [
      'Today',
      'This Week',
      'This Month',
      'Last Month',
      'Custom',
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filters.map((filter) {
          final isSelected = vm.selectedFilter == filter;

          return GestureDetector(
            onTap: () {
              if (filter == 'Custom') {
                _showCustomDateRangePicker();
              } else {
                vm.setFilter(filter);
              }
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF0066FF) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0066FF)
                      : const Color(0xFFCBD5E1),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    filter == 'Custom' && vm.customDateRange != null
                        ? '${vm.customDateRange!.start.day}/${vm.customDateRange!.start.month} - ${vm.customDateRange!.end.day}/${vm.customDateRange!.end.month}'
                        : filter,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  if (filter == 'Custom') ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 13,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFF64748B),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Section B: 4 Financial Overview Cards
  Widget _buildOverviewCardsGrid(EarningsViewModel vm) {
    return Column(
      children: [
        // Top Row: Gross & Net
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                title: 'Gross Earnings',
                amount: 'NPR ${vm.totalGrossEarnings.toStringAsFixed(2)}',
                subtitle: '${vm.completedJobsCount} Jobs Completed',
                icon: Icons.account_balance_wallet_outlined,
                color: const Color(0xFF0066FF),
                bgTint: const Color(0xFFEFF6FF),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                title: 'Net Payout',
                amount: 'NPR ${vm.totalNetEarnings.toStringAsFixed(2)}',
                subtitle: 'After Platform Fees',
                icon: Icons.payments_outlined,
                color: const Color(0xFF16A34A),
                bgTint: const Color(0xFFF0FDF4),
                isHighlight: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Bottom Row: Deductions & Pending
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                title: 'Fees & Deductions',
                amount: '-NPR ${vm.totalFees.toStringAsFixed(2)}',
                subtitle: 'Platform & Service Fees',
                icon: Icons.receipt_long_outlined,
                color: const Color(0xFFDC2626),
                bgTint: const Color(0xFFFEF2F2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildOverviewCard(
                title: 'Pending Settlement',
                amount: 'NPR ${vm.totalPendingEarnings.toStringAsFixed(2)}',
                subtitle: 'Awaiting Settlement',
                icon: Icons.hourglass_top_outlined,
                color: const Color(0xFFD97706),
                bgTint: const Color(0xFFFFFBEB),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewCard({
    required String title,
    required String amount,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bgTint,
    bool isHighlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isHighlight ? const Color(0xFF16A34A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlight
              ? const Color(0xFF16A34A)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isHighlight ? Colors.white70 : const Color(0xFF64748B),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isHighlight ? Colors.white24 : bgTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: isHighlight ? Colors.white : color,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: isHighlight ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: isHighlight ? Colors.white70 : const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  // Section D: Visual Chart Breakdown over Time
  Widget _buildEarningsChartSection(EarningsViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Earnings Trend',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    'Net income timeline breakdown',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  vm.selectedFilter,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Custom Chart Painter or Empty State Graphic
          if (vm.filteredRecords.isEmpty)
            Container(
              height: 120,
              alignment: Alignment.center,
              child: const Text(
                'No earnings records to render chart for selected period.',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
            )
          else
            SizedBox(
              height: 130,
              child: CustomPaint(
                size: const Size(double.infinity, 130),
                painter: EarningsBarChartPainter(records: vm.filteredRecords),
              ),
            ),
        ],
      ),
    );
  }

  // Section E: Individual Record Card
  Widget _buildRecordCard(EarningsRecordModel record) {
    return GestureDetector(
      onTap: () => _showRecordDetailsBottomSheet(record),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            // Left Status Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _getStatusBgColor(record.paymentStatus),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getStatusIcon(record.paymentStatus),
                color: _getStatusColor(record.paymentStatus),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),

            // Middle Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.serviceTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Job: ${record.bookingId} • ${record.paymentMethod}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${record.completedAt.day}/${record.completedAt.month}/${record.completedAt.year}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),

            // Right Amounts
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      'NPR ${record.netAmount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: record.isCompleted
                            ? const Color(0xFF16A34A)
                            : record.isPending
                            ? const Color(0xFFD97706)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Gross: NPR ${record.grossAmount.toStringAsFixed(0)} | Fee: -NPR ${record.platformFee.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF64748B),
                    ),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  _buildStatusPill(record.paymentStatus),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Section F: Informative Empty State
  Widget _buildEmptyState(EarningsViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 48,
            color: Color(0xFFCBD5E1),
          ),
          const SizedBox(height: 12),
          Text(
            'No Earnings Records for "${vm.selectedFilter}"',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'There are no eligible completed jobs or payment records in this selected date range.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => vm.setFilter('This Month'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0066FF),
              side: const BorderSide(color: Color(0xFF0066FF)),
            ),
            child: const Text('Reset Filter to This Month'),
          ),
        ],
      ),
    );
  }

  void _showConfirmCashDialog(EarningsRecordModel record) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.price_check, color: Color(0xFF059669), size: 26),
            SizedBox(width: 8),
            Text('Confirm Cash Payment'),
          ],
        ),
        content: Text(
          'Confirm that you received NPR ${record.grossAmount.toStringAsFixed(0)} cash payment for job #${record.bookingId} (${record.serviceTitle})?',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final uid = _resolvedUid;
              if (uid == null || uid.isEmpty) {
                Navigator.pop(context);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Unable to identify the technician account.'),
                    backgroundColor: Color(0xFFDC2626),
                  ),
                );
                return;
              }
              final vm = this.context.read<EarningsViewModel>();
              Navigator.pop(context);
              final success = await vm.confirmCashPayment(
                paymentId: record.id,
                technicianId: uid,
              );
              if (!mounted) return;
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(
                    success
                        ? 'Cash payment confirmed successfully!'
                        : (vm.errorMessage ??
                              'Failed to confirm cash payment.'),
                  ),
                  backgroundColor: success
                      ? const Color(0xFF059669)
                      : const Color(0xFFDC2626),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Cash Received'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(String status) {
    Color bg = _getStatusBgColor(status);
    Color fg = _getStatusColor(status);
    final displayLabel = status.toLowerCase() == 'cash_confirmed'
        ? 'CASH CONFIRMED'
        : status.toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        displayLabel,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'paid':
        return const Color(0xFF16A34A);
      case 'cash_confirmed':
        return const Color(0xFF059669);
      case 'pending':
        return const Color(0xFFD97706);
      case 'refunded':
      case 'failed':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF0066FF);
    }
  }

  Color _getStatusBgColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'paid':
        return const Color(0xFFF0FDF4);
      case 'cash_confirmed':
        return const Color(0xFFECFDF5);
      case 'pending':
        return const Color(0xFFFFFBEB);
      case 'refunded':
      case 'failed':
        return const Color(0xFFFEF2F2);
      default:
        return const Color(0xFFEFF6FF);
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'paid':
        return Icons.check_circle_outline_rounded;
      case 'cash_confirmed':
        return Icons.price_check_rounded;
      case 'pending':
        return Icons.hourglass_top_rounded;
      case 'refunded':
        return Icons.undo_rounded;
      case 'failed':
        return Icons.cancel_outlined;
      default:
        return Icons.payment_rounded;
    }
  }
}

// Section D: Custom Bar Chart Painter
class EarningsBarChartPainter extends CustomPainter {
  final List<EarningsRecordModel> records;

  EarningsBarChartPainter({required this.records});

  @override
  void paint(Canvas canvas, Size size) {
    final paintLine = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1.0;

    final paintBar = Paint()
      ..color = const Color(0xFF0066FF)
      ..style = PaintingStyle.fill;

    // Draw baseline
    canvas.drawLine(
      Offset(0, size.height - 20),
      Offset(size.width, size.height - 20),
      paintLine,
    );

    if (records.isEmpty) return;

    final count = records.length > 7 ? 7 : records.length;
    final barWidth = (size.width / count) * 0.4;
    final spacing = size.width / count;

    double maxVal = 0.0;
    for (var r in records.take(count)) {
      if (r.netAmount > maxVal) maxVal = r.netAmount;
    }
    if (maxVal == 0.0) maxVal = 100.0;

    for (int i = 0; i < count; i++) {
      final record = records[i];
      final heightRatio = (record.netAmount / maxVal).clamp(0.1, 1.0);
      final barHeight = (size.height - 40) * heightRatio;

      final x = (i * spacing) + (spacing / 2) - (barWidth / 2);
      final y = (size.height - 20) - barHeight;

      final RRect rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, paintBar);
    }
  }

  @override
  bool shouldRepaint(covariant EarningsBarChartPainter oldDelegate) => true;
}
