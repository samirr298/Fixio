import 'package:flutter/material.dart';

class TechnicianRegistrationScreen extends StatefulWidget {
  const TechnicianRegistrationScreen({super.key});

  @override
  State<TechnicianRegistrationScreen> createState() =>
      _TechnicianRegistrationScreenState();
}

class _TechnicianRegistrationScreenState
    extends State<TechnicianRegistrationScreen> {
  // Pre-filled onboarding data for Navam Shrestha
  final TextEditingController _fullNameController =
      TextEditingController(text: 'Navam Shrestha');
  final TextEditingController _emailController =
      TextEditingController(text: 'navam.shrestha@fixio.app');
  final TextEditingController _phoneController =
      TextEditingController(text: '9841122334');
  final TextEditingController _passwordController =
      TextEditingController(text: 'NavamPass#2026');
  final TextEditingController _confirmPasswordController =
      TextEditingController(text: 'NavamPass#2026');

  String _selectedTrade = 'Plumbing & Drainage';
  String _selectedWorkType = 'Independent Contractor';
  String _selectedLocation = 'Kathmandu Valley';
  String _experienceLevel = 'Master Specialist (8+ yrs)';
  bool _obscurePassword = true;
  bool _agreedToTerms = true;

  // Validation & Error Handling (Acceptance Criteria 3 & 5)
  String? _fullNameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _termsError;
  bool _simulateError = false; // Toggle for Acceptance Criteria 5 testing
  bool _isLoading = false;
  bool _isRegistered = false;

  final List<String> _trades = [
    'Plumbing & Drainage',
    'Electrical Services',
    'HVAC / AC Maintenance',
    'Carpentry & Roofing',
    'Appliance Installation & Repair',
    'Painting & Sanitization',
  ];

  final List<String> _workTypes = [
    'Independent Contractor',
    'Licensed Agency Specialist',
    'Apprentice / Helper',
  ];

  final List<String> _locations = [
    'Kathmandu Valley',
    'Lalitpur',
    'Bhaktapur',
    'Pokhara',
    'Chitwan',
  ];

  final List<String> _experienceLevels = [
    'Entry (0-2 yrs)',
    'Intermediate (3-5 yrs)',
    'Master Specialist (8+ yrs)',
  ];

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleTechnicianRegistration() {
    setState(() {
      _fullNameError = null;
      _emailError = null;
      _phoneError = null;
      _passwordError = null;
      _termsError = null;
    });

    bool isValid = true;

    // Validation (Acceptance Criteria 3)
    if (_fullNameController.text.trim().isEmpty) {
      setState(() => _fullNameError = 'Full legal name is required.');
      isValid = false;
    }

    if (_emailController.text.trim().isEmpty || !_emailController.text.contains('@')) {
      setState(() => _emailError = 'Please enter a valid email address.');
      isValid = false;
    }

    if (_phoneController.text.trim().isEmpty || _phoneController.text.trim().length < 9) {
      setState(() => _phoneError = 'Please enter a valid mobile number.');
      isValid = false;
    }

    if (_passwordController.text.length < 6) {
      setState(() => _passwordError = 'Password must be at least 6 characters.');
      isValid = false;
    } else if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _passwordError = 'Passwords do not match.');
      isValid = false;
    }

    if (!_agreedToTerms) {
      setState(() => _termsError = 'You must agree to Fixio Technician Partner Terms.');
      isValid = false;
    }

    if (!isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please correct the highlighted errors before submitting.'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });

      // Simulation Error Test (Acceptance Criteria 5)
      if (_simulateError) {
        _showErrorDialog(
          'Onboarding Registration Failed',
          'The email address (${_emailController.text.trim()}) is already registered as an active provider. Please sign in or use a different email to register.',
        );
        return;
      }

      // Record Saved & Confirmation (Acceptance Criteria 4)
      setState(() {
        _isRegistered = true;
      });

      _showSuccessConfirmation();
    });
  }

  void _showSuccessConfirmation() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.engineering_rounded,
                  color: Color(0xFF16A34A),
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Technician Registered!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Welcome aboard, Navam Shrestha! Your technician provider account has been created.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.3),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('App ID', '#TECH-77102'),
                    const SizedBox(height: 6),
                    _buildSummaryRow('Trade', _selectedTrade),
                    const SizedBox(height: 6),
                    _buildSummaryRow('Status', 'Pending Verification', isGreen: true),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Proceed to Verification',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Change Details'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0066FF),
              ),
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _emailController.text = 'navam.plumber@fixio.app';
                });
                _handleTechnicianRegistration();
              },
              child: const Text('Try New Email', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isGreen = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isGreen ? const Color(0xFF16A34A) : const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        title: const Text(
          'Register as Technician',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text(
                  'US-27 Onboarding',
                  style: TextStyle(
                    color: Color(0xFF0066FF),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Authorized Technician Onboarding Header (Acceptance Criteria 1)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0x1F0066FF),
                    child: const Icon(Icons.engineering, color: Color(0xFF0066FF), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Navam Shrestha',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const Text(
                          'Independent Service Provider Onboarding',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isRegistered ? const Color(0xFFDCFCE7) : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isRegistered ? Icons.check_circle : Icons.app_registration,
                          size: 12,
                          color: _isRegistered ? const Color(0xFF16A34A) : const Color(0xFF0066FF),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isRegistered ? 'Registered' : 'Step 1 of 3',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: _isRegistered ? const Color(0xFF15803D) : const Color(0xFF0066FF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 1: Personal Credentials (Acceptance Criteria 2)
            const Text(
              'PERSONAL CREDENTIALS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Full Legal Name *'),
                  TextField(
                    controller: _fullNameController,
                    decoration: _buildInputDecoration('Full Name', Icons.person_outline, errorText: _fullNameError),
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Email Address *'),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _buildInputDecoration('Email Address', Icons.email_outlined, errorText: _emailError),
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Mobile Number *'),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: const Text('+977', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _buildInputDecoration('Mobile Number', Icons.phone_android_outlined, errorText: _phoneError),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 2: Professional Specialization & Location (Acceptance Criteria 2)
            const Text(
              'TRADE SPECIALIZATION & SERVICE AREA',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Primary Trade Discipline *'),
                  _buildDropdownContainer(
                    value: _selectedTrade,
                    items: _trades,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedTrade = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Work Arrangement Type'),
                  _buildDropdownContainer(
                    value: _selectedWorkType,
                    items: _workTypes,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedWorkType = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Primary Service Location / Area'),
                  _buildDropdownContainer(
                    value: _selectedLocation,
                    items: _locations,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedLocation = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Experience Level'),
                  _buildDropdownContainer(
                    value: _experienceLevel,
                    items: _experienceLevels,
                    onChanged: (val) {
                      if (val != null) setState(() => _experienceLevel = val);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 3: Account Security (Acceptance Criteria 2)
            const Text(
              'ACCOUNT SECURITY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Password *'),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      hintText: 'Password',
                      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_outline, size: 18, color: Color(0xFF64748B)),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: const Color(0xFF64748B), size: 18),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      errorText: _passwordError,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    ),
                  ),
                  const SizedBox(height: 14),

                  _buildLabel('Confirm Password *'),
                  TextField(
                    controller: _confirmPasswordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      hintText: 'Confirm Password',
                      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      prefixIcon: const Icon(Icons.lock_outline, size: 18, color: Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Provider Terms Agreement Checkbox (Acceptance Criteria 3)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _termsError != null ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _agreedToTerms,
                    activeColor: const Color(0xFF0066FF),
                    onChanged: (val) {
                      setState(() {
                        _agreedToTerms = val ?? false;
                        _termsError = null;
                      });
                    },
                  ),
                  const Expanded(
                    child: Text(
                      'I agree to Fixio Technician Partner Terms, Safety Protocol, and Commission Policy.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF475569), height: 1.3),
                    ),
                  ),
                ],
              ),
            ),

            if (_termsError != null) ...[
              const SizedBox(height: 6),
              Text(_termsError!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11, fontWeight: FontWeight.bold)),
            ],

            const SizedBox(height: 20),

            // SIMULATION SWITCH FOR ACCEPTANCE CRITERIA 5
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bug_report_outlined, color: Color(0xFFD97706), size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Simulate Registration Failure (Criteria 5)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                        ),
                        Text(
                          'Test error handling when email registration fails',
                          style: TextStyle(fontSize: 10, color: Color(0xFFD97706)),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _simulateError,
                    activeTrackColor: const Color(0xFFFDE68A),
                    onChanged: (val) => setState(() => _simulateError = val),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: _isLoading ? null : _handleTechnicianRegistration,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Register as Technician',
                            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward, color: Colors.white, size: 18),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
    );
  }

  InputDecoration _buildInputDecoration(String hint, IconData icon, {String? errorText}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      prefixIcon: Icon(icon, size: 18, color: const Color(0xFF64748B)),
      errorText: errorText,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5)),
    );
  }

  Widget _buildDropdownContainer({
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: value,
          items: items.map((item) {
            return DropdownMenuItem(value: item, child: Text(item, style: const TextStyle(fontSize: 13)));
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
