import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/additional_charge_model.dart';
import '../../repository/additional_charge_repository.dart';

class RequestAdditionalChargeDialog extends StatefulWidget {
  final String? bookingId;
  final String? emergencyRequestId;
  final String customerId;
  final String technicianId;
  final String technicianName;
  final double originalBookingAmount;

  const RequestAdditionalChargeDialog({
    super.key,
    this.bookingId,
    this.emergencyRequestId,
    required this.customerId,
    required this.technicianId,
    required this.technicianName,
    required this.originalBookingAmount,
  });

  static Future<bool?> show(
    BuildContext context, {
    String? bookingId,
    String? emergencyRequestId,
    required String customerId,
    required String technicianId,
    required String technicianName,
    required double originalBookingAmount,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RequestAdditionalChargeDialog(
        bookingId: bookingId,
        emergencyRequestId: emergencyRequestId,
        customerId: customerId,
        technicianId: technicianId,
        technicianName: technicianName,
        originalBookingAmount: originalBookingAmount,
      ),
    );
  }

  @override
  State<RequestAdditionalChargeDialog> createState() =>
      _RequestAdditionalChargeDialogState();
}

class _RequestAdditionalChargeDialogState
    extends State<RequestAdditionalChargeDialog> {
  final _formKey = GlobalKey<FormState>();

  final _descriptionController = TextEditingController();
  final _reasonController = TextEditingController();
  final _labourCostController = TextEditingController(text: '0');
  final _materialCostController = TextEditingController(text: '0');
  final _otherCostController = TextEditingController(text: '0');

  String _selectedCategory = 'Parts & Materials';
  bool _isAttachmentAdded = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  final List<String> _categories = [
    'Parts & Materials',
    'Extended Labour',
    'Unforeseen Structural Fix',
    'Safety Equipment',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    _reasonController.dispose();
    _labourCostController.dispose();
    _materialCostController.dispose();
    _otherCostController.dispose();
    super.dispose();
  }

  double get _labourCost => double.tryParse(_labourCostController.text) ?? 0.0;
  double get _materialCost =>
      double.tryParse(_materialCostController.text) ?? 0.0;
  double get _otherCost => double.tryParse(_otherCostController.text) ?? 0.0;

  double get _calculatedTotal =>
      AdditionalChargeModel.calculateTotal(_labourCost, _materialCost, _otherCost);

  void _handleSubmit() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_calculatedTotal <= 0) {
      setState(() {
        _errorMessage =
            'At least one additional cost (Labour, Material, or Other) must be greater than zero.';
      });
      return;
    }

    if (_calculatedTotal > 50000) {
      setState(() {
        _errorMessage =
            'Total additional amount exceeds maximum allowed limit (Rs. 50,000).';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final chargeRepo =
          Provider.of<AdditionalChargeRepository>(context, listen: false);

      final newChargeRequest = AdditionalChargeModel(
        id: 'CHG-${DateTime.now().millisecondsSinceEpoch}',
        bookingId: widget.bookingId,
        emergencyRequestId: widget.emergencyRequestId,
        customerId: widget.customerId,
        technicianId: widget.technicianId,
        technicianName: widget.technicianName,
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        reason: _reasonController.text.trim(),
        labourCost: _labourCost,
        materialCost: _materialCost,
        otherCost: _otherCost,
        totalAmount: _calculatedTotal,
        originalBookingAmount: widget.originalBookingAmount,
        attachmentUrl: _isAttachmentAdded ? 'attached_photo_evidence.jpg' : null,
        createdAt: DateTime.now(),
      );

      await chargeRepo.createAdditionalChargeRequest(newChargeRequest);

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: EdgeInsets.only(top: 60, bottom: bottomInset),
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Request Additional Charges',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Original Amount Box (Non-editable)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Original Booking Charge:',
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                    Text(
                      'Rs. ${widget.originalBookingAmount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Color(0xFFDC2626), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Work Category Dropdown
              const Text(
                'Work Category *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                items: _categories
                    .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Additional Work Description
              const Text(
                'Additional Work Description *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'e.g. Replaced eroded 2-inch PVC junction elbow pipe.',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Description is required.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 14),

              // Reason for Extra Charges
              const Text(
                'Reason for Additional Charge *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _reasonController,
                decoration: InputDecoration(
                  hintText: 'e.g. Unforeseen pipe corrosion discovered behind wall.',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Reason is required.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Cost Breakdown Inputs
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Labour (Rs.)',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        TextFormField(
                          controller: _labourCostController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.all(10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          validator: (val) {
                            final numVal = double.tryParse(val ?? '');
                            if (numVal == null || numVal < 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Material (Rs.)',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        TextFormField(
                          controller: _materialCostController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.all(10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          validator: (val) {
                            final numVal = double.tryParse(val ?? '');
                            if (numVal == null || numVal < 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Other (Rs.)',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        TextFormField(
                          controller: _otherCostController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.all(10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          validator: (val) {
                            final numVal = double.tryParse(val ?? '');
                            if (numVal == null || numVal < 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Total Additional Box
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Additional Amount:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E40AF),
                      ),
                    ),
                    Text(
                      'Rs. ${_calculatedTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0066FF),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Optional Attachment
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _isAttachmentAdded = !_isAttachmentAdded;
                      });
                    },
                    icon: Icon(
                      _isAttachmentAdded
                          ? Icons.check_circle
                          : Icons.camera_alt_outlined,
                      color: _isAttachmentAdded
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF64748B),
                      size: 18,
                    ),
                    label: Text(
                      _isAttachmentAdded ? 'Photo Attached' : 'Attach Photo Evidence',
                      style: TextStyle(
                        color: _isAttachmentAdded
                            ? const Color(0xFF16A34A)
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Submit Button
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Submit Request to Customer',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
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
