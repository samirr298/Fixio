import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/additional_charge_model.dart';
import '../../repository/additional_charge_repository.dart';

class CustomerAdditionalChargeCard extends StatefulWidget {
  final AdditionalChargeModel request;
  final String currentCustomerId;

  const CustomerAdditionalChargeCard({
    super.key,
    required this.request,
    required this.currentCustomerId,
  });

  @override
  State<CustomerAdditionalChargeCard> createState() =>
      _CustomerAdditionalChargeCardState();
}

class _CustomerAdditionalChargeCardState
    extends State<CustomerAdditionalChargeCard> {
  bool _isProcessing = false;

  void _handleRespond(AdditionalChargeStatus newStatus) {
    final actionName =
        newStatus == AdditionalChargeStatus.approved ? 'Approve' : 'Reject';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$actionName Additional Charge?'),
        content: Text(
          newStatus == AdditionalChargeStatus.approved
              ? 'You are approving an additional charge of Rs. ${widget.request.totalAmount.toStringAsFixed(0)} for "${widget.request.description}".'
              : 'You are rejecting the additional charge request of Rs. ${widget.request.totalAmount.toStringAsFixed(0)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isProcessing = true);
              try {
                final chargeRepo = Provider.of<AdditionalChargeRepository>(
                  context,
                  listen: false,
                );
                await chargeRepo.respondToChargeRequest(
                  requestId: widget.request.id,
                  status: newStatus.name,
                  customerId: widget.currentCustomerId,
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      newStatus == AdditionalChargeStatus.approved
                          ? 'Additional charge approved!'
                          : 'Additional charge rejected.',
                    ),
                    backgroundColor:
                        newStatus == AdditionalChargeStatus.approved
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Action failed: $e'),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              } finally {
                if (mounted) setState(() => _isProcessing = false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: newStatus == AdditionalChargeStatus.approved
                  ? const Color(0xFF16A34A)
                  : const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: Text(actionName),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final overallTotal = req.originalBookingAmount + req.totalAmount;
    final isPending = req.status == AdditionalChargeStatus.pending;

    Color statusColor;
    String statusLabel;
    switch (req.status) {
      case AdditionalChargeStatus.approved:
        statusColor = const Color(0xFF16A34A);
        statusLabel = 'APPROVED';
        break;
      case AdditionalChargeStatus.rejected:
        statusColor = const Color(0xFFDC2626);
        statusLabel = 'REJECTED';
        break;
      case AdditionalChargeStatus.cancelled:
        statusColor = const Color(0xFF64748B);
        statusLabel = 'CANCELLED';
        break;
      case AdditionalChargeStatus.pending:
      default:
        statusColor = const Color(0xFFD97706);
        statusLabel = 'PENDING APPROVAL';
        break;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPending ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0),
          width: isPending ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.engineering_outlined,
                      color: Color(0xFF0066FF), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    req.technicianName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Work Description & Category
          Text(
            req.description,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Reason: ${req.reason}',
            style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),

          // Breakdown
          _buildBreakdownRow('Labour Cost:', req.labourCost),
          _buildBreakdownRow('Material Cost:', req.materialCost),
          _buildBreakdownRow('Other Costs:', req.otherCost),

          const SizedBox(height: 8),

          // Additional Amount Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Additional Requested:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                    Text(
                      '+ Rs. ${req.totalAmount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0066FF),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Original Booking Charge:',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    Text(
                      'Rs. ${req.originalBookingAmount.toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                    ),
                  ],
                ),
                const Divider(height: 12, color: Color(0xFFBFDBFE)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Payable Amount:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      'Rs. ${overallTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Actions for Customer
          if (isPending)
            _isProcessing
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              _handleRespond(AdditionalChargeStatus.rejected),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _handleRespond(AdditionalChargeStatus.approved),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String label, double amount) {
    if (amount <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          Text('Rs. ${amount.toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
        ],
      ),
    );
  }
}
