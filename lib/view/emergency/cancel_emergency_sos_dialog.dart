import 'package:flutter/material.dart';

import '../../model/emergency_progress_model.dart';

class CancelEmergencySosDialog extends StatefulWidget {
  final EmergencyProgressModel request;
  final Function(EmergencyProgressModel cancelledRequest) onCancelled;

  const CancelEmergencySosDialog({
    super.key,
    required this.request,
    required this.onCancelled,
  });

  static Future<void> show(
    BuildContext context, {
    required EmergencyProgressModel request,
    required Function(EmergencyProgressModel) onCancelled,
  }) {
    return showDialog(
      context: context,
      builder: (context) => CancelEmergencySosDialog(
        request: request,
        onCancelled: onCancelled,
      ),
    );
  }

  @override
  State<CancelEmergencySosDialog> createState() =>
      _CancelEmergencySosDialogState();
}

class _CancelEmergencySosDialogState
    extends State<CancelEmergencySosDialog> {
  String? _selectedReason;
  String? _errorMessage;
  bool _isCancelling = false;

  final List<String> _reasons = [
    'Issue Self-Resolved / Shutoff Valve Closed',
    'Emergency Pro No Longer Needed',
    'Accidental SOS Request',
    'Other Emergency Arrangement Made',
  ];

  void _confirmCancel() {
    setState(() {
      _errorMessage = null;
    });

    // Validation (Acceptance Criteria 3)
    if (_selectedReason == null || _selectedReason!.isEmpty) {
      setState(() {
        _errorMessage = 'Please select a reason to cancel the emergency dispatch.';
      });
      return;
    }

    setState(() {
      _isCancelling = true;
    });

    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() {
        _isCancelling = false;
      });

      // Save Record Update (Acceptance Criteria 4)
      final cancelled = widget.request.copyWith(
        isCancelled: true,
        lastUpdated: DateTime.now(),
      );

      widget.onCancelled(cancelled);
      Navigator.pop(context); // Close dialog

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Emergency SOS #${widget.request.requestId} cancelled. Dispatch halted.'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 28),
          SizedBox(width: 8),
          Text(
            'Cancel Emergency SOS?',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Specialist ${widget.request.specialistName} is currently en-route (${widget.request.etaMinutes} mins away). Select a reason to halt dispatch:',
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.3),
            ),
            const SizedBox(height: 14),

            Column(
              children: _reasons.map((reason) {
                final isSelected = _selectedReason == reason;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedReason = reason;
                      _errorMessage = null;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: isSelected ? const Color(0xFFEF4444) : const Color(0xFF94A3B8),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            reason,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? const Color(0xFF991B1B) : const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            // Inline Error Message (Acceptance Criteria 3)
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep Emergency Active', style: TextStyle(color: Color(0xFF64748B))),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _isCancelling ? null : _confirmCancel,
          child: _isCancelling
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text('Confirm Cancel', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
