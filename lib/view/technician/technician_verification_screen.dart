import 'package:flutter/material.dart';

class TechnicianVerificationScreen extends StatefulWidget {
  const TechnicianVerificationScreen({super.key});

  @override
  State<TechnicianVerificationScreen> createState() =>
      _TechnicianVerificationScreenState();
}

class _TechnicianVerificationScreenState
    extends State<TechnicianVerificationScreen> {
  final TextEditingController _fullNameController =
      TextEditingController(text: 'Navam Shrestha');
  final TextEditingController _idNumberController =
      TextEditingController(text: '27-01-78-04921');
  final TextEditingController _licenseController =
      TextEditingController(text: 'CTEVT Master Plumbing Cert #99210');
  final TextEditingController _phoneController =
      TextEditingController(text: '+977 9841122334');

  String _selectedIdType = 'Citizenship Card / National ID';
  int _yearsExperience = 8;
  bool _hasFrontIdUploaded = true;
  bool _hasBackIdUploaded = true;
  bool _agreedToBackgroundCheck = true;

  String? _idNumberError;
  String? _licenseError;
  String? _consentError;
  bool _simulateError = false;
  bool _isSubmitting = false;
  bool _isVerificationSubmitted = false;

  final List<String> _idTypes = [
    'Citizenship Card / National ID',
    'Driver\'s License',
    'Passport',
  ];

  @override
  void dispose() {
    _fullNameController.dispose();
    _idNumberController.dispose();
    _licenseController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submitVerification() {
    setState(() {
      _idNumberError = null;
      _licenseError = null;
      _consentError = null;
    });

    bool isValid = true;

    if (_idNumberController.text.trim().isEmpty) {
      setState(() {
        _idNumberError = 'Identity document number is required.';
      });
      isValid = false;
    }

    if (_licenseController.text.trim().isEmpty) {
      setState(() {
        _licenseError = 'Professional license or trade certificate is required.';
      });
      isValid = false;
    }

    if (!_agreedToBackgroundCheck) {
      setState(() {
        _consentError = 'You must consent to background & credential verification.';
      });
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
      _isSubmitting = true;
    });

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });

      if (_simulateError) {
        _showErrorDialog(
          'Verification Review Error',
          'Document image verification failed: Citizenship card front image is blurred. Please re-upload a clear photo to complete verification.',
        );
        return;
      }

      setState(() {
        _isVerificationSubmitted = true;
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
                  Icons.verified_outlined,
                  color: Color(0xFF16A34A),
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Verification Submitted!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Identity and professional credentials for Navam Shrestha have been submitted for priority review.',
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
                child: const Row(
                  children: [
                    Icon(Icons.shield_outlined, color: Color(0xFF0066FF), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tracking Ref: #VER-88290',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0066FF)),
                          ),
                          Text(
                            'Estimated Review: 2 to 4 hours',
                            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Done / View Status',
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
              child: const Text('Back'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0066FF),
              ),
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _hasFrontIdUploaded = true;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ID Document re-uploaded successfully.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Text('Re-upload Clear ID', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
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
          'Technician Verification',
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
                  'US-28 Verification',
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
                    child: const Icon(Icons.badge, color: Color(0xFF0066FF), size: 24),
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
                          'Independent Technician • Master Plumber',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isVerificationSubmitted
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isVerificationSubmitted ? Icons.hourglass_top : Icons.verified,
                          size: 12,
                          color: _isVerificationSubmitted ? const Color(0xFFD97706) : const Color(0xFF16A34A),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isVerificationSubmitted ? 'Under Review' : 'Authorized',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: _isVerificationSubmitted ? const Color(0xFFB45309) : const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'IDENTITY & LEGAL INFORMATION',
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
                  _buildTextFieldLabel('Full Legal Name'),
                  TextField(
                    controller: _fullNameController,
                    decoration: _buildInputDecoration('Full Name', Icons.person_outline),
                  ),
                  const SizedBox(height: 14),

                  _buildTextFieldLabel('Identity Document Type'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedIdType,
                        items: _idTypes.map((type) {
                          return DropdownMenuItem(value: type, child: Text(type, style: const TextStyle(fontSize: 13)));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedIdType = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  _buildTextFieldLabel('ID / Citizenship Number *'),
                  TextField(
                    controller: _idNumberController,
                    decoration: _buildInputDecoration('Enter ID number', Icons.credit_card_outlined, errorText: _idNumberError),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'DOCUMENT UPLOAD (FRONT & BACK)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildUploadCard(
                    title: 'ID Front Photo',
                    isUploaded: _hasFrontIdUploaded,
                    onTap: () {
                      setState(() => _hasFrontIdUploaded = !_hasFrontIdUploaded);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(_hasFrontIdUploaded ? 'ID Front photo attached.' : 'ID Front removed.')),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildUploadCard(
                    title: 'ID Back Photo',
                    isUploaded: _hasBackIdUploaded,
                    onTap: () {
                      setState(() => _hasBackIdUploaded = !_hasBackIdUploaded);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(_hasBackIdUploaded ? 'ID Back photo attached.' : 'ID Back removed.')),
                      );
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            const Text(
              'PROFESSIONAL & TRADE CREDENTIALS',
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
                  _buildTextFieldLabel('Trade Certificate / License # *'),
                  TextField(
                    controller: _licenseController,
                    decoration: _buildInputDecoration('Enter certificate number', Icons.workspace_premium_outlined, errorText: _licenseError),
                  ),
                  const SizedBox(height: 14),

                  _buildTextFieldLabel('Years of Hands-on Experience'),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (_yearsExperience > 1) setState(() => _yearsExperience--);
                        },
                        icon: const Icon(Icons.remove_circle_outline, color: Color(0xFF0066FF)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$_yearsExperience Years',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0066FF)),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _yearsExperience++),
                        icon: const Icon(Icons.add_circle_outline, color: Color(0xFF0066FF)),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _consentError != null ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _agreedToBackgroundCheck,
                    activeColor: const Color(0xFF0066FF),
                    onChanged: (val) {
                      setState(() {
                        _agreedToBackgroundCheck = val ?? false;
                        _consentError = null;
                      });
                    },
                  ),
                  const Expanded(
                    child: Text(
                      'I authorize Fixio to perform background check & verify my plumbing trade credentials for safety compliance.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF475569), height: 1.3),
                    ),
                  ),
                ],
              ),
            ),

            if (_consentError != null) ...[
              const SizedBox(height: 6),
              Text(_consentError!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11, fontWeight: FontWeight.bold)),
            ],

            const SizedBox(height: 20),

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
                          'Simulate Review Failure (Criteria 5)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                        ),
                        Text(
                          'Test error handling when ID document verification fails',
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

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: _isSubmitting ? null : _submitVerification,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Submit Verification Details',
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

  Widget _buildTextFieldLabel(String label) {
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

  Widget _buildUploadCard({required String title, required bool isUploaded, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUploaded ? const Color(0xFFEFF6FF) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isUploaded ? const Color(0xFF0066FF) : const Color(0xFFCBD5E1), width: isUploaded ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Icon(isUploaded ? Icons.task_alt : Icons.cloud_upload_outlined, color: isUploaded ? const Color(0xFF0066FF) : const Color(0xFF64748B), size: 28),
            const SizedBox(height: 6),
            Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isUploaded ? const Color(0xFF0066FF) : const Color(0xFF0F172A))),
            const SizedBox(height: 2),
            Text(isUploaded ? 'Attached ✔' : 'Tap to Upload', style: TextStyle(fontSize: 10, color: isUploaded ? const Color(0xFF16A34A) : const Color(0xFF94A3B8))),
          ],
        ),
      ),
    );
  }
}
