import 'package:flutter/material.dart';
import '../emergency/emergency_location.dart';
import '../emergency/emergency_sos.dart';

class ChooseEmergencyCategoryScreen extends StatefulWidget {
  final bool isAuthorised;

  const ChooseEmergencyCategoryScreen({
    super.key,
    this.isAuthorised = true,
  });

  @override
  State<ChooseEmergencyCategoryScreen> createState() =>
      _ChooseEmergencyCategoryScreenState();
}

class _ChooseEmergencyCategoryScreenState
    extends State<ChooseEmergencyCategoryScreen> {
  // Authorization State
  late bool _isAuthorised;

  // Form State
  int? _selectedCategoryIndex;
  String _selectedSeverity = 'High'; // Low, Moderate, High, Critical (SOS)
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController(
    text: '128 Baneshwor Height, Kathmandu (Current Location)',
  );

  bool _hasPhotoAttached = false;
  bool _isLoading = false;
  bool _simulateErrorMode = false; // Toggle to test Criterion 5

  // Field Validation Error Strings
  String? _categoryError;
  String? _descriptionError;
  String? _locationError;
  String? _generalError;

  // Categories Data
  final List<Map<String, dynamic>> _emergencyCategories = [
    {
      'id': 'plumbing',
      'title': 'Plumbing & Flooding',
      'subtitle': 'Burst pipe, major leak, water shutoff',
      'icon': Icons.water_drop_outlined,
      'eta': '< 15 Mins',
      'specialty': 'Certified Master Plumber',
      'color': const Color(0xFF0066FF),
    },
    {
      'id': 'electrical',
      'title': 'Electrical & Power Outage',
      'subtitle': 'Sparking outlet, breaker failure, blackout',
      'icon': Icons.flash_on_outlined,
      'eta': '< 20 Mins',
      'specialty': 'Licensed High-Voltage Electrician',
      'color': const Color(0xFFEAB308),
    },
    {
      'id': 'gas',
      'title': 'Gas Leak & Safety',
      'subtitle': 'Gas odor, pipe seal risk, ventilation hazard',
      'icon': Icons.air_rounded,
      'eta': '< 10 Mins (Urgent)',
      'specialty': 'Hazmat Certified Gas Specialist',
      'color': const Color(0xFFDC2626),
    },
    {
      'id': 'locksmith',
      'title': 'Lockout & Security',
      'subtitle': 'Broken deadbolt, door lock out, security breach',
      'icon': Icons.lock_clock_outlined,
      'eta': '< 15 Mins',
      'specialty': 'Emergency Mobile Locksmith',
      'color': const Color(0xFF7C3AED),
    },
    {
      'id': 'hvac',
      'title': 'Heating & AC Emergency',
      'subtitle': 'Boiler failure, extreme freeze/heat risk',
      'icon': Icons.ac_unit_rounded,
      'eta': '< 25 Mins',
      'specialty': 'HVAC Emergency Technician',
      'color': const Color(0xFF0284C7),
    },
    {
      'id': 'structural',
      'title': 'Roof & Structural Damage',
      'subtitle': 'Ceiling collapse risk, storm damage, leak',
      'icon': Icons.home_repair_service_outlined,
      'eta': '< 30 Mins',
      'specialty': 'Structural Repair Specialist',
      'color': const Color(0xFFD97706),
    },
  ];

  @override
  void initState() {
    super.initState();
    _isAuthorised = widget.isAuthorised;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  // Clear Validation Errors
  void _clearErrors() {
    setState(() {
      _categoryError = null;
      _descriptionError = null;
      _locationError = null;
      _generalError = null;
    });
  }

  // Validate Required Fields (Acceptance Criterion 3)
  bool _validateInputs() {
    _clearErrors();
    bool isValid = true;

    if (_selectedCategoryIndex == null) {
      setState(() {
        _categoryError = 'Please select an emergency category to proceed.';
      });
      isValid = false;
    }

    final descriptionText = _descriptionController.text.trim();
    if (descriptionText.isEmpty) {
      setState(() {
        _descriptionError =
            'Please describe your emergency problem clearly.';
      });
      isValid = false;
    } else if (descriptionText.length < 10) {
      setState(() {
        _descriptionError =
            'Description must be at least 10 characters long to assist technicians.';
      });
      isValid = false;
    }

    if (_locationController.text.trim().isEmpty) {
      setState(() {
        _locationError = 'Please enter your current emergency location.';
      });
      isValid = false;
    }

    return isValid;
  }

  // Handle Form Submission
  void _handleSendEmergencyRequest() async {
    // Check Authorization (Acceptance Criterion 1)
    if (!_isAuthorised) {
      _showUnauthorizedDialog();
      return;
    }

    // Validate Form (Acceptance Criterion 3)
    if (!_validateInputs()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _generalError = null;
    });

    // Simulate Network Dispatch Delay
    await Future.delayed(const Duration(milliseconds: 1400));

    if (!mounted) return;

    // Simulate Failed Action / Error handling (Acceptance Criterion 5)
    if (_simulateErrorMode) {
      setState(() {
        _isLoading = false;
        _generalError =
            'Unable to dispatch technician: All nearby technicians are currently assigned to critical calls. Please retry or call our 24/7 hotline directly.';
      });
      return;
    }

    setState(() {
      _isLoading = false;
    });

    final selectedCategory = _emergencyCategories[_selectedCategoryIndex!];
    final requestId =
        'FX-EMG-${(1000 + (DateTime.now().millisecondsSinceEpoch % 9000))}';

    // Show Success Result (Acceptance Criterion 4)
    _showSuccessConfirmationModal(selectedCategory, requestId);
  }

  // Confirmation Modal (Acceptance Criterion 4)
  void _showSuccessConfirmationModal(
    Map<String, dynamic> category,
    String requestId,
  ) {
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
                  color: Color(0xFFDCFCE7),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16A34A),
                  size: 40,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Emergency Request Sent!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Ticket ID: $requestId • Saved to History',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0066FF),
                ),
              ),

              const SizedBox(height: 16),

              // Details Summary Container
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
                      'Category',
                      category['title'],
                      icon: category['icon'],
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow(
                      'Technician Specialty',
                      category['specialty'],
                    ),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Response Time', category['eta']),
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Urgency Level', _selectedSeverity),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const EmergencySosScreen(),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Priority Triage',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontWeight: FontWeight.w600,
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
                            builder: (context) =>
                                const EmergencyLocationScreen(),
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

  Widget _buildSummaryRow(String label, String value, {IconData? icon}) {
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
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: const Color(0xFF0066FF)),
              const SizedBox(width: 6),
            ],
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Dialog for Unauthorized Users (Acceptance Criterion 1)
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
          'You must be logged in as an authorized emergency customer to send dispatch requests to technicians.',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),

      // AppBar Header
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Choose Emergency Category',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              'Select category & send to technician',
              style: TextStyle(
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
                Icon(Icons.fiber_manual_record, color: Color(0xFFDC2626), size: 10),
                SizedBox(width: 4),
                Text(
                  '24/7 DISPATCH',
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
            // 1. Authorization Status Banner (Acceptance Criterion 1)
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
                              : 'Unauthorised User Account',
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
                              ? 'Your session is active & verified for priority dispatch.'
                              : 'Tap to authorize your account before sending dispatch.',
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

            const SizedBox(height: 20),

            // 2. Error Banner if Action Cannot Be Completed (Acceptance Criterion 5)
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
                            _handleSendEmergencyRequest();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retry Dispatch'),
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
                                  'Dialing 24/7 Emergency Hotline (1-800-FIXIO-SOS)...',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.phone_in_talk_rounded, size: 16),
                          label: const Text('Call Hotline'),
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
              const SizedBox(height: 20),
            ],

            // Section 1: Choose Emergency Category (Acceptance Criterion 2)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Select Emergency Category',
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

            if (_categoryError != null) ...[
              const SizedBox(height: 6),
              Text(
                _categoryError!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Emergency Categories List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _emergencyCategories.length,
              itemBuilder: (context, index) {
                final cat = _emergencyCategories[index];
                final isSelected = _selectedCategoryIndex == index;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedCategoryIndex = index;
                      _categoryError = null;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEFF6FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF0066FF)
                            : const Color(0xFFE2E8F0),
                        width: isSelected ? 2.0 : 1.0,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0066FF).withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Row(
                      children: [
                        // Icon Container
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: (cat['color'] as Color).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            cat['icon'] as IconData,
                            color: cat['color'] as Color,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Title & Subtitle
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cat['title'],
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? const Color(0xFF0066FF)
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                cat['subtitle'],
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.build_outlined,
                                    size: 13,
                                    color: cat['color'] as Color,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      cat['specialty'],
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: cat['color'] as Color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // ETA Pill / Checkmark
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                cat['eta'],
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: isSelected
                                  ? const Color(0xFF0066FF)
                                  : const Color(0xFF94A3B8),
                              size: 20,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 20),

            // Section 2: Severity / Urgency Level
            const Text(
              'Urgency Level',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: ['Low', 'Moderate', 'High', 'Critical (SOS)'].map((level) {
                final isSelected = _selectedSeverity == level;
                Color activeColor;
                if (level == 'Critical (SOS)') {
                  activeColor = const Color(0xFFDC2626);
                } else if (level == 'High') {
                  activeColor = const Color(0xFFEA580C);
                } else {
                  activeColor = const Color(0xFF0066FF);
                }

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedSeverity = level;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? activeColor : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? activeColor : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: Text(
                        level,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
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

            // Section 3: Emergency Problem Details (Acceptance Criterion 2 & 3)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Problem Details & Notes',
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
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              onChanged: (_) {
                if (_descriptionError != null) {
                  setState(() {
                    _descriptionError = null;
                  });
                }
              },
              decoration: InputDecoration(
                hintText:
                    'e.g. Major pipe burst under kitchen sink, water spreading fast to living room floor.',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _descriptionError != null
                        ? const Color(0xFFDC2626)
                        : const Color(0xFFCBD5E1),
                    width: _descriptionError != null ? 1.5 : 1.0,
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
            if (_descriptionError != null) ...[
              const SizedBox(height: 6),
              Text(
                _descriptionError!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Section 4: Emergency Location Address Input
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Emergency Dispatch Location',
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
            const SizedBox(height: 8),
            TextField(
              controller: _locationController,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              onChanged: (_) {
                if (_locationError != null) {
                  setState(() {
                    _locationError = null;
                  });
                }
              },
              decoration: InputDecoration(
                prefixIcon: const Icon(
                  Icons.location_on_outlined,
                  color: Color(0xFF0066FF),
                  size: 20,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.my_location_rounded,
                      color: Color(0xFF0066FF), size: 20),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Updated to precise GPS coordinates.'),
                      ),
                    );
                  },
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _locationError != null
                        ? const Color(0xFFDC2626)
                        : const Color(0xFFCBD5E1),
                    width: _locationError != null ? 1.5 : 1.0,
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
            if (_locationError != null) ...[
              const SizedBox(height: 6),
              Text(
                _locationError!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Section 5: Attachment Control
            GestureDetector(
              onTap: () {
                setState(() {
                  _hasPhotoAttached = !_hasPhotoAttached;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _hasPhotoAttached
                        ? const Color(0xFF0066FF)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _hasPhotoAttached
                          ? Icons.check_circle_outlined
                          : Icons.camera_alt_outlined,
                      color: const Color(0xFF0066FF),
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _hasPhotoAttached
                            ? 'Photo Attached (emergency_photo.jpg)'
                            : 'Attach Photo / Video of Issue (Optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _hasPhotoAttached
                              ? const Color(0xFF0066FF)
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Icon(
                      _hasPhotoAttached
                          ? Icons.delete_outline_rounded
                          : Icons.add_a_photo_outlined,
                      color: const Color(0xFF64748B),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Demonstration / Simulation Controls Card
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
                    'Simulate Dispatch Failure Error',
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

            // Submit Button: Send Problem to Technician (Acceptance Criterion 2)
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSendEmergencyRequest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0x990066FF),
                  elevation: 2,
                  shadowColor: const Color(0x660066FF),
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
                            'Dispatching to Technician...',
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
                          Icon(Icons.send_rounded, size: 20, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Send Problem to Technician',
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
