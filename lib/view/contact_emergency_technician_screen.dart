import 'package:flutter/material.dart';

class ContactEmergencyTechnicianScreen extends StatefulWidget {
  const ContactEmergencyTechnicianScreen({super.key});

  @override
  State<ContactEmergencyTechnicianScreen> createState() =>
      _ContactEmergencyTechnicianScreenState();
}

class _ContactEmergencyTechnicianScreenState
    extends State<ContactEmergencyTechnicianScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _addressController = TextEditingController(
    text: '124 Durbar Marg, Apt 4B, Kathmandu',
  );
  final _accessNotesController = TextEditingController(
    text: 'Ring bell 4B at main entrance. Gate code: #4092',
  );
  final _phoneController = TextEditingController(text: '9841234567');
  final _problemDetailsController = TextEditingController();

  // State Variables
  String _selectedEmergencyCategory = 'Plumbing Burst';
  String _selectedCountryCode = '+977';
  final bool _isAuthorized = true;
  bool _isLoading = false;
  bool _attachmentAdded = false;
  String? _errorMessage;
  Map<String, dynamic>? _dispatchResult; // AC4: Saved dispatch record

  final List<Map<String, dynamic>> _categories = [
    {
      'name': 'Plumbing Burst',
      'icon': Icons.water_drop_rounded,
      'color': Color(0xFF0066FF),
    },
    {
      'name': 'Electrical Hazard',
      'icon': Icons.bolt_rounded,
      'color': Color(0xFFFF9500),
    },
    {
      'name': 'Gas Odor/Leak',
      'icon': Icons.local_fire_department_rounded,
      'color': Color(0xFFFF3B30),
    },
    {
      'name': 'Lockout/Security',
      'icon': Icons.lock_rounded,
      'color': Color(0xFF34C759),
    },
  ];

  final List<String> _countryCodes = ['+977', '+1', '+44', '+91'];

  @override
  void dispose() {
    _addressController.dispose();
    _accessNotesController.dispose();
    _phoneController.dispose();
    _problemDetailsController.dispose();
    super.dispose();
  }

  void _submitEmergencyRequest() async {
    // Reset error message
    setState(() {
      _errorMessage = null;
    });

    // AC1: Authorization Check
    if (!_isAuthorized) {
      setState(() {
        _errorMessage =
            'Unauthorized user session. Please log in with a verified Fixio customer account.';
      });
      return;
    }

    // AC3: Input Validation
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _errorMessage =
            'Please fill in all required fields marked in red correctly.';
      });
      return;
    }

    if (_problemDetailsController.text.trim().length < 10) {
      setState(() {
        _errorMessage =
            'Problem details must be at least 10 characters long to clarify the emergency.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    // AC4: Successful Record & Status Creation
    setState(() {
      _isLoading = false;
      _dispatchResult = {
        'dispatchId': 'FX-EMG-${(1000 + (DateTime.now().millisecondsSinceEpoch % 9000))}',
        'category': _selectedEmergencyCategory,
        'technicianName': 'Ramesh Thapa',
        'technicianRating': 4.9,
        'technicianPhone': '+977 9801122334',
        'etaMinutes': 14,
        'address': _addressController.text.trim(),
        'accessNotes': _accessNotesController.text.trim(),
        'contactPhone': '$_selectedCountryCode ${_phoneController.text.trim()}',
        'problemDetails': _problemDetailsController.text.trim(),
        'timestamp': DateTime.now(),
        'status': 'PRO EN ROUTE',
      };
    });
  }

  void _resetForm() {
    setState(() {
      _dispatchResult = null;
      _errorMessage = null;
      _problemDetailsController.clear();
      _attachmentAdded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Emergency Dispatch',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Rapid Technician Contact',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Row(
              children: const [
                Icon(Icons.fiber_manual_record, color: Color(0xFFDC2626), size: 10),
                SizedBox(width: 4),
                Text(
                  '24/7 Live Triage',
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
      body: _dispatchResult != null
          ? _buildSuccessConfirmationView()
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // AC1: Authorization & Status Card
                    _buildAuthorizationStatusCard(),

                    const SizedBox(height: 20),

                    // AC5: Error Banner (If any)
                    if (_errorMessage != null) _buildErrorBanner(),

                    // AC2: Section 1 - Emergency Category
                    _buildSectionHeader(
                      title: '1. Select Emergency Type',
                      subtitle: 'Choose closest match to route specialized pro',
                      icon: Icons.grid_view_rounded,
                    ),
                    const SizedBox(height: 12),
                    _buildCategoryGrid(),

                    const SizedBox(height: 24),

                    // AC2: Section 2 - Problem Clarification
                    _buildSectionHeader(
                      title: '2. Problem Details',
                      subtitle: 'Clarify what is damaged or broken',
                      icon: Icons.report_problem_outlined,
                    ),
                    const SizedBox(height: 12),
                    _buildProblemInputFields(),

                    const SizedBox(height: 24),

                    // AC2: Section 3 - Access & Contact Info
                    _buildSectionHeader(
                      title: '3. Location & Access Details',
                      subtitle: 'Help technician reach your location quickly',
                      icon: Icons.location_on_outlined,
                    ),
                    const SizedBox(height: 12),
                    _buildAccessDetailsFields(),

                    const SizedBox(height: 24),

                    // AC3 & AC4: Dispatch Action Button
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submitEmergencyRequest,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          disabledBackgroundColor: const Color(0xFFFCA5A5),
                        ),
                        child: _isLoading
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text(
                                    'Dispatching Nearby Technician...',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.bolt, size: 22),
                                  SizedBox(width: 8),
                                  Text(
                                    'Contact & Dispatch Technician',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  // Widget 1: Authorization Card (AC1)
  Widget _buildAuthorizationStatusCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isAuthorized ? const Color(0xFFF0F9FF) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isAuthorized ? const Color(0xFFBAE6FD) : const Color(0xFFFECACA),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _isAuthorized
                  ? const Color(0xFF0066FF).withValues(alpha: 0.1)
                  : const Color(0xFFDC2626).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isAuthorized ? Icons.verified_user : Icons.lock_outline,
              color: _isAuthorized ? const Color(0xFF0066FF) : const Color(0xFFDC2626),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isAuthorized
                      ? 'Authorized Emergency Access'
                      : 'Authorization Required',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _isAuthorized
                        ? const Color(0xFF0369A1)
                        : const Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isAuthorized
                      ? 'Customer account #FX-9022 is verified for 24/7 priority dispatch.'
                      : 'You must be logged in as an authorized customer to request emergency pros.',
                  style: TextStyle(
                    fontSize: 12,
                    color: _isAuthorized
                        ? const Color(0xFF0284C7)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Widget 2: Error Banner (AC5)
  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Action Could Not Be Completed',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _errorMessage!,
                  style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Calling Fixio 24/7 Emergency Hotline 1-800-FIXIO...'),
                          ),
                        );
                      },
                      child: const Text(
                        'Call Hotline (1-800-FIXIO)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Widget 3: Section Headers
  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF0066FF)),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ],
    );
  }

  // Widget 4: Category Grid (AC2)
  Widget _buildCategoryGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.2,
      ),
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final cat = _categories[index];
        final isSelected = _selectedEmergencyCategory == cat['name'];
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedEmergencyCategory = cat['name'];
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFEFF6FF) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? const Color(0xFF0066FF) : const Color(0xFFE2E8F0),
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(cat['icon'] as IconData, color: cat['color'] as Color, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    cat['name'] as String,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? const Color(0xFF0066FF) : const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Widget 5: Problem Details Input (AC2 & AC3)
  Widget _buildProblemInputFields() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Describe the Emergency *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _problemDetailsController,
            maxLines: 3,
            style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              hintText:
                  'e.g. Main pipe burst under kitchen sink. Water flooding floor quickly. Shut-off valve stuck.',
              hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFDC2626)),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please describe the problem details.';
              }
              if (value.trim().length < 10) {
                return 'Description must be at least 10 characters long.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Damage Media Upload Simulation
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _attachmentAdded = !_attachmentAdded;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        _attachmentAdded
                            ? 'Damage photo attached (damage_photo_01.jpg).'
                            : 'Attachment removed.',
                      ),
                    ),
                  );
                },
                icon: Icon(
                  _attachmentAdded ? Icons.check_circle : Icons.camera_alt_outlined,
                  color: _attachmentAdded ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                  size: 18,
                ),
                label: Text(
                  _attachmentAdded ? 'Photo Attached' : 'Attach Photo/Video',
                  style: TextStyle(
                    color: _attachmentAdded ? const Color(0xFF16A34A) : const Color(0xFF475569),
                    fontSize: 13,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: BorderSide(
                    color: _attachmentAdded ? const Color(0xFF16A34A) : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (_attachmentAdded)
                const Text(
                  '1 file (1.4 MB)',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget 6: Access & Location Details (AC2 & AC3)
  Widget _buildAccessDetailsFields() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Emergency Address
          const Text(
            'Emergency Address *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _addressController,
            style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.location_on, color: Color(0xFF64748B), size: 18),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Emergency address is required.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Access Notes & Building Code
          const Text(
            'Gate / Entry Code & Access Notes *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _accessNotesController,
            style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.key_outlined, color: Color(0xFF64748B), size: 18),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please provide access details for the emergency technician.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Callback Phone Number
          const Text(
            'Direct Callback Phone Number *',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCountryCode,
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedCountryCode = val);
                      }
                    },
                    items: _countryCodes
                        .map((code) => DropdownMenuItem(
                              value: code,
                              child: Text(
                                code,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                          const BorderSide(color: Color(0xFF0066FF), width: 1.5),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().length < 7) {
                      return 'Enter a valid phone number.';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget 7: AC4 - Success Confirmation View
  Widget _buildSuccessConfirmationView() {
    final dispatch = _dispatchResult!;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Success Card Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFF16A34A),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Colors.white, size: 28),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Emergency Technician Dispatched!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF14532D),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dispatch Record Created • ID: ${dispatch['dispatchId']}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // En-Route Technician Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFF0066FF).withValues(alpha: 0.1),
                      child: const Icon(Icons.person, color: Color(0xFF0066FF), size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                dispatch['technicianName'],
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.verified, color: Color(0xFF0066FF), size: 16),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Emergency ${dispatch['category']} Specialist',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.star, color: Colors.amber, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                '${dispatch['technicianRating']} (142 reviews)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'ETA',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                          Text(
                            '~${dispatch['etaMinutes']} MINS',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1D4ED8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 16),

                // Record Summary Info
                _buildSummaryRow(
                  icon: Icons.location_on_outlined,
                  label: 'Destination',
                  value: dispatch['address'],
                ),
                const SizedBox(height: 10),
                _buildSummaryRow(
                  icon: Icons.key_outlined,
                  label: 'Access Code',
                  value: dispatch['accessNotes'],
                ),
                const SizedBox(height: 10),
                _buildSummaryRow(
                  icon: Icons.phone_outlined,
                  label: 'Callback Phone',
                  value: dispatch['contactPhone'],
                ),

                const SizedBox(height: 16),

                // Direct Contact Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Calling technician ${dispatch['technicianName']} (${dispatch['technicianPhone']})...',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.call, size: 18),
                        label: const Text('Call Pro Now'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Opening live location tracking map...'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.navigation_outlined, size: 18),
                        label: const Text('Live Track'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0066FF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          side: const BorderSide(color: Color(0xFF0066FF)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Done / New Emergency Request
          OutlinedButton(
            onPressed: _resetForm,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            child: const Text(
              'Submit Another Request',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        SizedBox(
          width: 95,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}
