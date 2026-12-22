import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:material_ui/material_ui.dart' as modern;

import '../../model/technician_model.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../authentication/auth_wrapper.dart';

class TechnicianRegistrationScreen extends StatefulWidget {
  const TechnicianRegistrationScreen({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  State<TechnicianRegistrationScreen> createState() =>
      _TechnicianRegistrationScreenState();
}

class _TechnicianRegistrationScreenState
    extends State<TechnicianRegistrationScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();

  String _selectedTrade = 'Plumbing';
  String _selectedWorkType = 'Independent Contractor';
  String _selectedLocation = 'Kathmandu Valley';
  bool _agreedToTerms = false;

  // Validation States
  String? _fullNameError;
  String? _phoneError;
  String? _experienceError;
  String? _tradeError;
  String? _termsError;

  final List<String> _trades = ServiceIdHelper.canonicalTradeNames.keys.toList(
    growable: false,
  );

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
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentUserProfile();
  }

  Future<void> _loadCurrentUserProfile() async {
    final currentUser = (widget.auth ?? FirebaseAuth.instance).currentUser;
    if (currentUser != null) {
      final userProfile = await context.read<AuthViewModel>().getUserProfile(
        currentUser.uid,
      );
      if (userProfile != null && mounted) {
        setState(() {
          _fullNameController.text = userProfile.fullName;
          _phoneController.text = userProfile.phone;
        });
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _submitTechnicianOnboarding() async {
    setState(() {
      _fullNameError = null;
      _phoneError = null;
      _experienceError = null;
      _tradeError = null;
      _termsError = null;
    });

    if (_fullNameController.text.trim().isEmpty) {
      _fullNameError = 'Full legal name is required.';
    }

    if (_phoneController.text.trim().isEmpty) {
      _phoneError = 'Mobile phone number is required.';
    }

    final experienceYears = int.tryParse(_experienceController.text.trim());
    if (experienceYears == null || experienceYears < 0) {
      _experienceError = 'Enter your actual years of experience.';
    }

    final serviceId = ServiceIdHelper.fromName(_selectedTrade);
    if (!ServiceIdHelper.isValidServiceId(serviceId)) {
      _tradeError = 'Select a valid trade specialization.';
    }

    if (!_agreedToTerms) {
      _termsError = 'You must agree to Fixio Technician Terms.';
    }

    if (_fullNameError != null ||
        _phoneError != null ||
        _experienceError != null ||
        _tradeError != null ||
        _termsError != null) {
      setState(() {});
      return;
    }

    final currentUser = (widget.auth ?? FirebaseAuth.instance).currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session expired. Please log in again.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final technicianViewModel = Provider.of<TechnicianViewModel>(
      context,
      listen: false,
    );

    final newTechnician = Technician(
      id: currentUser.uid, // SAME Firebase UID
      name: _fullNameController.text.trim(),
      phone: _phoneController.text.trim(),
      serviceIds: [serviceId],
      workType: _selectedWorkType,
      location: _selectedLocation,
      experienceYears: experienceYears!,
      verificationStatus: 'pending',
      isAvailable: false,
      rating: 0.0,
      completedJobs: 0,
    );

    final success = await technicianViewModel.saveTechnicianProfile(
      newTechnician,
    );

    if (!mounted) return;

    if (success) {
      _showSuccessConfirmationDialog(currentUser.uid);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            technicianViewModel.errorMessage ??
                'Failed to save technician onboarding details.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _showSuccessConfirmationDialog(String uid) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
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
                'Onboarding Submitted!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your technician application for ${_fullNameController.text.trim()} has been saved.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  height: 1.3,
                ),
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
                    _buildSummaryRow('Trade', _selectedTrade),
                    const SizedBox(height: 6),
                    _buildSummaryRow(
                      'Status',
                      'Pending Verification',
                      isGreen: true,
                    ),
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (!context.mounted) return;

                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (context) => const AuthWrapper(),
                      ),
                      (route) => false,
                    );
                  },
                  child: const Text(
                    'Go to Dashboard',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isGreen = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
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
    final technicianViewModel = Provider.of<TechnicianViewModel>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Technician Onboarding',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Color(0x1F0066FF),
                    child: Icon(
                      Icons.engineering,
                      color: Color(0xFF0066FF),
                      size: 22,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Professional Profile Setup',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Provide your specialization details to receive service requests.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 1: Personal Details
            const Text(
              'PERSONAL INFORMATION',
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
                  _buildLabel('Full Name *'),
                  TextField(
                    controller: _fullNameController,
                    onChanged: (_) {
                      if (_fullNameError != null) {
                        setState(() => _fullNameError = null);
                      }
                    },
                    decoration: _buildInputDecoration(
                      'Full Name',
                      Icons.person_outline,
                      errorText: _fullNameError,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildLabel('Phone Number *'),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) {
                      if (_phoneError != null) {
                        setState(() => _phoneError = null);
                      }
                    },
                    decoration: _buildInputDecoration(
                      'Mobile Number',
                      Icons.phone_android_outlined,
                      errorText: _phoneError,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 2: Professional Specialization
            const Text(
              'TRADE & LOCATION',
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
                  _buildLabel('Primary Trade Specialization *'),
                  modern.Material(
                    child: DropdownSearch<String>(
                      items: (filter, loadProps) => _trades,
                      selectedItem: _selectedTrade,
                      onSelected: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedTrade = val;
                            _tradeError = null;
                          });
                        }
                      },
                      popupProps: const PopupProps.menu(showSearchBox: true),
                    ),
                  ),
                  if (_tradeError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _tradeError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buildLabel('Work Arrangement'),
                  _buildDropdownContainer(
                    value: _selectedWorkType,
                    items: _workTypes,
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedWorkType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildLabel('Operating Location'),
                  _buildDropdownContainer(
                    value: _selectedLocation,
                    items: _locations,
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedLocation = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildLabel('Years of Experience *'),
                  TextField(
                    controller: _experienceController,
                    keyboardType: TextInputType.number,
                    decoration: _buildInputDecoration(
                      'Enter your actual years of experience',
                      Icons.work_outline,
                      errorText: _experienceError,
                    ),
                    onChanged: (_) {
                      if (_experienceError != null) {
                        setState(() => _experienceError = null);
                      }
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Terms Agreement
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _termsError != null
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFE2E8F0),
                ),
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
                      'I agree to Fixio Technician Partner Terms and Safety Compliance Policies.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF475569),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_termsError != null) ...[
              const SizedBox(height: 6),
              Text(
                _termsError!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],

            const SizedBox(height: 28),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: technicianViewModel.isSavingProfile
                    ? null
                    : _submitTechnicianOnboarding,
                child: technicianViewModel.isSavingProfile
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            'Save & Complete Onboarding',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward,
                            color: Colors.white,
                            size: 18,
                          ),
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
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0F172A),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration(
    String hint,
    IconData icon, {
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      prefixIcon: Icon(icon, size: 18, color: const Color(0xFF64748B)),
      errorText: errorText,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
      ),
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
            return DropdownMenuItem(
              value: item,
              child: Text(item, style: const TextStyle(fontSize: 13)),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
