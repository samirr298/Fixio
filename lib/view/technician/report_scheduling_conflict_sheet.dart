import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../viewmodel/booking_viewmodel.dart';

class ReportSchedulingConflictSheet extends StatefulWidget {
  final BookingModel booking;
  final String technicianId;

  const ReportSchedulingConflictSheet({
    super.key,
    required this.booking,
    required this.technicianId,
  });

  @override
  State<ReportSchedulingConflictSheet> createState() =>
      _ReportSchedulingConflictSheetState();
}

class _ReportSchedulingConflictSheetState
    extends State<ReportSchedulingConflictSheet> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _reasonController = TextEditingController();
  String? _selectedPresetReason;
  DateTime? _proposedDate;
  String? _proposedTime;
  bool _isLoading = false;

  static const _proposedTimeSlots = [
    '09:00 AM',
    '11:30 AM',
    '02:30 PM',
    '04:00 PM',
    '05:30 PM',
  ];

  final List<String> _presetReasons = [
    'Medical Emergency / Personal Health Issue',
    'Severe Weather & Travel Impairment',
    'Vehicle Breakdown / Transit Delay',
    'Schedule Overlap with Prior Accepted Job',
    'Other / Unforeseen Circumstances',
  ];

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submitConflict() async {
    final messenger = ScaffoldMessenger.of(context);
    final reason = _reasonController.text.trim().isNotEmpty
        ? _reasonController.text.trim()
        : _selectedPresetReason ?? '';
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select or enter an explanation for the scheduling conflict.',
          ),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }
    if ((_proposedDate == null) != (_proposedTime == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose both a proposed date and time, or leave both blank.',
          ),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final bookingVm = context.read<BookingViewModel>();
    final success = await bookingVm.reportSchedulingConflict(
      bookingId: widget.booking.id,
      technicianId: widget.technicianId,
      reason: reason,
      proposedDate: _proposedDate,
      proposedTime: _proposedTime,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (success) {
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Scheduling conflict reported successfully. Customer notified.',
          ),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bookingVm.errorMessage ?? 'Failed to report scheduling conflict.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _chooseProposedDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day + 1);
    final selected = await showDatePicker(
      context: context,
      initialDate: _proposedDate ?? firstDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 89)),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _proposedDate = selected;
      _proposedTime ??= _proposedTimeSlots.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Form(
            key: _formKey,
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
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFEF2F2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFDC2626),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'Report scheduling issue',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'The customer can accept or reject your proposed time, choose another time, or cancel. Your current appointment stays in place until they respond.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Select Conflict Reason',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPresetReason,
                  hint: const Text('Select primary reason...'),
                  isExpanded: true,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  items: _presetReasons
                      .map(
                        (reason) => DropdownMenuItem(
                          value: reason,
                          child: Text(
                            reason,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedPresetReason = val;
                      if (val != null) _reasonController.text = val;
                    });
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'Additional Details / Explanation',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _reasonController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Provide required explanation for support & customer...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Proposed alternative (optional)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Suggest a time that fits your service hours. The customer must confirm it.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLoading ? null : _chooseProposedDate,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          _proposedDate == null
                              ? 'Choose date'
                              : '${_proposedDate!.year}-'
                                    '${_proposedDate!.month.toString().padLeft(2, '0')}-'
                                    '${_proposedDate!.day.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                    if (_proposedDate != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Remove proposed time',
                        onPressed: _isLoading
                            ? null
                            : () => setState(() {
                                _proposedDate = null;
                                _proposedTime = null;
                              }),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ],
                ),
                if (_proposedDate != null)
                  DropdownButtonFormField<String>(
                    initialValue: _proposedTime,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Proposed time',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: _proposedTimeSlots
                        .map(
                          (time) =>
                              DropdownMenuItem(value: time, child: Text(time)),
                        )
                        .toList(),
                    onChanged: _isLoading
                        ? null
                        : (value) => setState(() => _proposedTime = value),
                  ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submitConflict,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Submit Conflict Report',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
