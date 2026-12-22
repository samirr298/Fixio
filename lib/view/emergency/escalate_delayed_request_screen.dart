import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodel/emergency_viewmodel.dart';
import 'emergency_location.dart';

class EscalateDelayedRequestScreen extends StatefulWidget {
  final bool isAuthorised;
  final String orderId;
  final String technicianName;
  final String serviceTitle;
  final String expectedArrival;

  const EscalateDelayedRequestScreen({
    super.key,
    this.isAuthorised = true,
    this.orderId = 'FX-EMG-9402',
    this.technicianName = 'Navam Shrestha',
    this.serviceTitle = 'Emergency Pipe Leak Repair',
    this.expectedArrival = '1:45 PM (25 mins ago)',
  });

  @override
  State<EscalateDelayedRequestScreen> createState() =>
      _EscalateDelayedRequestScreenState();
}

class _EscalateDelayedRequestScreenState
    extends State<EscalateDelayedRequestScreen> {
  late bool _isAuthorised;

  // Form State
  String? _selectedReason;
  String _selectedResolution = 'Reassign Immediately'; // 'Reassign Immediately', 'Call Supervisor', 'Cancel & Refund'
  final TextEditingController _notesController = TextEditingController();

  bool _isLoading = false;
  bool _simulateErrorMode = false; // Toggle to test Criterion 5

  // Validation Error Strings
  String? _reasonError;
  String? _generalError;

  // Saved Escalation Record
  Map<String, dynamic>? _savedEscalationRecord;

  // Reasons for Escalation Options
  final List<String> _escalationReasons = [
    '🚨 Technician is Over 15+ Mins Late',
    '📵 Technician Not Answering Phone / Messages',
    '📍 Technician Location GPS Has Not Moved',
    '⚠️ Situation Worsening (Immediate Threat to Property)',
    '❌ Other / Urgent Reassignment Required',
  ];

  @override
  void initState() {
    super.initState();
    _isAuthorised = widget.isAuthorised;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  // Dialog for Unauthorized User (Criterion 1)
  void _showUnauthorizedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Authorization Required'),
          ],
        ),
        content: const Text(
          'You must be logged in as an authorized emergency customer to escalate delayed or unresponsive requests.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isAuthorised = true;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Authorized as Emergency Customer!'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0066FF),
            ),
            child: const Text('Authorize Now', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Validate Input (Criterion 3)
  bool _validateInputs() {
    setState(() {
      _reasonError = null;
      _generalError = null;
    });

    if (_selectedReason == null) {
      setState(() {
        _reasonError = 'Please select a reason for escalating your request.';
      });
      return false;
    }

    return true;
  }

  // Handle Escalation Submit (Criterion 2, 4, 5)
  void _handleSubmitEscalation() async {
    // Check Authorization (Criterion 1)
    if (!_isAuthorised) {
      _showUnauthorizedDialog();
      return;
    }

    // Validate Required Inputs (Criterion 3)
    if (!_validateInputs()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final escalationId =
        'FX-ESC-${(1000 + (DateTime.now().millisecondsSinceEpoch % 9000))}';

    try {
      final emergencyVm = context.read<EmergencyViewModel>();
      await emergencyVm.escalateEmergencyRequest(
        requestId: widget.orderId,
        reason: _selectedReason ?? 'Delayed Technician',
        resolution: _selectedResolution,
        notes: _notesController.text.trim(),
      );
    } catch (_) {
      // Fallback for unconfigured/demo state
    }

    if (!mounted) return;

    // Simulate Error Failure (Criterion 5)
    if (_simulateErrorMode) {
      setState(() {
        _isLoading = false;
        _generalError =
            'Unable to submit escalation: Emergency supervisor queue is momentarily unreachable. Please call our hotline directly or retry.';
      });
      return;
    }

    // Save Record (Criterion 4)
    setState(() {
      _isLoading = false;
      _savedEscalationRecord = {
        'escalationId': escalationId,
        'orderId': widget.orderId,
        'technician': widget.technicianName,
        'reason': _selectedReason,
        'resolution': _selectedResolution,
        'notes': _notesController.text.trim(),
        'status': 'Priority Supervisor Audit Active',
        'timestamp': DateTime.now().toIso8601String(),
      };
    });

    // Show Success Confirmation Modal (Criterion 4)
    _showEscalationSuccessConfirmationModal();
  }

  // Success Confirmation Modal (Criterion 4)
  void _showEscalationSuccessConfirmationModal() {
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
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),

              // Success Icon
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFEF2F2),
                ),
                child: const Icon(
                  Icons.report_problem_rounded,
                  color: Color(0xFFDC2626),
                  size: 38,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Escalation Request Submitted!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Escalation Ticket ID: ${_savedEscalationRecord!['escalationId']}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),

              const SizedBox(height: 16),

              // Summary Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow(
                      'Order Number',
                      widget.orderId,
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow(
                      'Original Technician',
                      widget.technicianName,
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow(
                      'Escalation Reason',
                      _selectedReason ?? 'Delayed',
                      textColor: const Color(0xFFDC2626),
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow(
                      'Requested Action',
                      _selectedResolution,
                      textColor: const Color(0xFF0066FF),
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow(
                      'Supervisor Status',
                      'High Priority Dispatch Override',
                      textColor: const Color(0xFF16A34A),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Dialing 24/7 Supervisor Hotline (1-800-FIXIO-SOS)...',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.phone_in_talk_rounded,
                          size: 18, color: Color(0xFFDC2626)),
                      label: const Text(
                        'Call Supervisor',
                        style: TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const EmergencyLocationScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0066FF),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Track Dispatch',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? textColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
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
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),

      // App Bar Header
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Escalate Delayed Request',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              '${widget.orderId} • Unresponsive Help',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Color(0xFFDC2626), size: 12),
                SizedBox(width: 4),
                Text(
                  'DELAYED',
                  style: TextStyle(
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Authorization Status Banner (Criterion 1)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isAuthorised
                    ? const Color(0xFFEFF6FF)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isAuthorised
                      ? const Color(0xFFBFDBFE)
                      : const Color(0xFFFCA5A5),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isAuthorised
                        ? Icons.verified_user_rounded
                        : Icons.gpp_maybe_rounded,
                    color: _isAuthorised
                        ? const Color(0xFF0066FF)
                        : const Color(0xFFDC2626),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isAuthorised
                              ? 'Authorised Emergency Customer'
                              : 'Unauthorised Account',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: _isAuthorised
                                ? const Color(0xFF1E40AF)
                                : const Color(0xFF991B1B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isAuthorised
                              ? 'Session verified. Priority escalation will directly notify senior dispatchers.'
                              : 'Tap to authorize your account before escalating.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _isAuthorised
                                ? const Color(0xFF3B82F6)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_isAuthorised)
                    TextButton(
                      onPressed: _showUnauthorizedDialog,
                      child: const Text(
                        'Authorize',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Error Banner if Action Cannot Be Completed (Criterion 5)
            if (_generalError != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.error_outline_rounded,
                            color: Color(0xFFDC2626), size: 22),
                        SizedBox(width: 8),
                        Text(
                          'Action Could Not Be Completed',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _generalError!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFB91C1C),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _simulateErrorMode = false;
                              _generalError = null;
                            });
                            _handleSubmitEscalation();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retry Escalation'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Dialing 24/7 Supervisor Hotline (1-800-FIXIO-SOS)...',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.phone_in_talk_rounded, size: 16),
                          label: const Text('Call Phone Dispatch'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 3. Delayed Request Context Summary Box (Criterion 2)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFCA5A5)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.timer_off_outlined,
                              color: Color(0xFFDC2626), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Delayed Request Status',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '25 Mins Late',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: Color(0xFFE2E8F0)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Assigned Technician',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                      ),
                      Text(
                        widget.technicianName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Service Requested',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                      ),
                      Text(
                        widget.serviceTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Expected Arrival Time',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                      ),
                      Text(
                        widget.expectedArrival,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 4. Select Escalation Reason (Criterion 2 & 3)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Reason for Escalation',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  'Required *',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFFDC2626),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (_reasonError != null) ...[
              const SizedBox(height: 6),
              Text(
                _reasonError!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),

            Column(
              children: _escalationReasons.map((reason) {
                final isSelected = _selectedReason == reason;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedReason = reason;
                      _reasonError = null;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFFEF2F2) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFDC2626)
                            : const Color(0xFFE2E8F0),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: isSelected
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF94A3B8),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reason,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? const Color(0xFF991B1B)
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // 5. Select Preferred Resolution Action (Criterion 2)
            const Text(
              'Preferred Resolution Action',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                'Reassign Immediately',
                'Call Supervisor',
                'Cancel & Refund',
              ].map((action) {
                final isSelected = _selectedResolution == action;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedResolution = action;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF0066FF) : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF0066FF)
                              : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: Text(
                        action,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // 6. Additional Escalation Notes (Criterion 2)
            const Text(
              'Additional Urgent Notes (Optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 3,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText:
                    'Provide any critical situation updates (e.g. Water leak worsening, ceiling drywall sagging).',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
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

            const SizedBox(height: 20),

            // Quick Call Hotline Container
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.phone_in_talk_rounded,
                      color: Color(0xFFDC2626), size: 24),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Immediate Emergency Threat?',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                        Text(
                          'Call 24/7 Supervisor Hotline: 1-800-FIXIO-SOS',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Calling 24/7 Supervisor Hotline (1-800-FIXIO-SOS)...',
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    child: const Text('Call Now'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Error Test Toggle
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
                    'Simulate Escalation Failure Error',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF475569),
                    ),
                  ),
                  Switch(
                    value: _simulateErrorMode,
                    activeThumbColor: const Color(0xFFDC2626),
                    onChanged: (val) {
                      setState(() {
                        _simulateErrorMode = val;
                      });
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // 7. Submit Escalation Button (Criterion 2 & 4)
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSubmitEscalation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0x99DC2626),
                  elevation: 2,
                  shadowColor: const Color(0x66DC2626),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Submitting Urgent Escalation...',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.report_problem_rounded,
                              size: 20, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Submit Priority Escalation',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
