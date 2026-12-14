import 'package:flutter/material.dart';
import '../booking/booking_history_screen.dart';
import '../emergency/contact_emergency_technician_screen.dart';
import '../dashboard/dashboard_screen.dart';

class RateEmergencyServiceScreen extends StatefulWidget {
  final bool isAuthorised;
  final String orderId;
  final String technicianName;
  final String serviceTitle;

  const RateEmergencyServiceScreen({
    super.key,
    this.isAuthorised = true,
    this.orderId = 'FX-EMG-9402',
    this.technicianName = 'Navam Shrestha',
    this.serviceTitle = 'Emergency Pipe Leak Repair & Water Extraction',
  });

  @override
  State<RateEmergencyServiceScreen> createState() =>
      _RateEmergencyServiceScreenState();
}

class _RateEmergencyServiceScreenState
    extends State<RateEmergencyServiceScreen> {
  late bool _isAuthorised;

  // Rating State
  int _selectedStars = 0;
  final List<String> _selectedCompliments = [];
  final TextEditingController _reviewController = TextEditingController();
  int _selectedTip = 0; // 0, 5, 10, 15, 20
  bool _hasPhotoAttached = false;

  // Screen States
  bool _isLoading = false;
  bool _simulateErrorMode = false; // Toggle to test Criterion 5

  // Validation Error Message
  String? _ratingError;
  String? _generalError;

  // Saved Rating Record
  Map<String, dynamic>? _savedRatingRecord;

  // Compliment Options
  final List<Map<String, dynamic>> _complimentOptions = [
    {'label': '⚡ Rapid Arrival (< 15 mins)', 'key': 'rapid_arrival'},
    {'label': '🔧 Expert Fix', 'key': 'expert_fix'},
    {'label': '💬 Great Communication', 'key': 'communication'},
    {'label': '🧼 Clean Work Area', 'key': 'clean_work'},
    {'label': '💰 Transparent Pricing', 'key': 'pricing'},
    {'label': '🛡️ Professional & Courteous', 'key': 'professional'},
  ];

  @override
  void initState() {
    super.initState();
    _isAuthorised = widget.isAuthorised;
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  // Verbal Star Descriptor
  String get _starDescriptor {
    switch (_selectedStars) {
      case 1:
        return '1 Star • Poor Service';
      case 2:
        return '2 Stars • Fair Service';
      case 3:
        return '3 Stars • Good Service';
      case 4:
        return '4 Stars • Very Good Service';
      case 5:
        return '5 Stars • Outstanding Emergency Service!';
      default:
        return 'Tap stars to rate your repair experience';
    }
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
          'Please authorize your emergency customer account to submit rating & feedback for this service.',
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
                  content: Text('Account Authorized as Emergency Customer!'),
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
  bool _validateInput() {
    setState(() {
      _ratingError = null;
      _generalError = null;
    });

    if (_selectedStars == 0) {
      setState(() {
        _ratingError = 'Please select a star rating between 1 and 5 stars.';
      });
      return false;
    }

    return true;
  }

  // Handle Submit Rating (Criterion 2, 4, 5)
  void _handleSubmitRating() async {
    // Check Authorization (Criterion 1)
    if (!_isAuthorised) {
      _showUnauthorizedDialog();
      return;
    }

    // Validate Required Inputs (Criterion 3)
    if (!_validateInput()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(milliseconds: 1200));

    if (!mounted) return;

    // Simulate Error Mode Failure (Criterion 5)
    if (_simulateErrorMode) {
      setState(() {
        _isLoading = false;
        _generalError =
            'Unable to submit rating due to network timeout. Please check your connection and retry.';
      });
      return;
    }

    final ratingId =
        'FX-RATING-${(1000 + (DateTime.now().millisecondsSinceEpoch % 9000))}';

    // Save Record (Criterion 4)
    setState(() {
      _isLoading = false;
      _savedRatingRecord = {
        'ratingId': ratingId,
        'orderId': widget.orderId,
        'technician': widget.technicianName,
        'stars': _selectedStars,
        'compliments': List<String>.from(_selectedCompliments),
        'reviewText': _reviewController.text.trim(),
        'tipAmount': _selectedTip,
        'submittedAt': DateTime.now().toIso8601String(),
      };
    });

    // Show Success Confirmation Sheet (Criterion 4)
    _showRatingSuccessConfirmationModal();
  }

  // Success Confirmation Sheet (Criterion 4)
  void _showRatingSuccessConfirmationModal() {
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
                'Thank You for Your Feedback!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Rating Record Saved • ID: ${_savedRatingRecord!['ratingId']}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0066FF),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Technician Rated',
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
                    const Divider(height: 20, color: Color(0xFFE2E8F0)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Star Score Given',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded,
                                color: Color(0xFFEAB308), size: 18),
                            const SizedBox(width: 4),
                            Text(
                              '$_selectedStars / 5 Stars',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (_selectedCompliments.isNotEmpty) ...[
                      const Divider(height: 20, color: Color(0xFFE2E8F0)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Compliments Shared',
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          ),
                          Text(
                            '${_selectedCompliments.length} tags selected',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0066FF),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_selectedTip > 0) ...[
                      const Divider(height: 20, color: Color(0xFFE2E8F0)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Technician Tip Sent',
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          ),
                          Text(
                            '\$$_selectedTip.00',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF16A34A),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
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
                            builder: (context) => const BookingHistoryScreen(),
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
                        'Booking History',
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
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ContactEmergencyTechnicianScreen(),
                          ),
                          (route) => false,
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
                        'Back to Dashboard',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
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
              'Rate Emergency Service',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              '${widget.orderId} • Completed Repair',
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
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF86EFAC)),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_rounded,
                    color: Color(0xFF16A34A), size: 12),
                SizedBox(width: 4),
                Text(
                  'COMPLETED',
                  style: TextStyle(
                    color: Color(0xFF16A34A),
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
            // 1. Authorization Banner (Criterion 1)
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
                              ? 'Your session is verified. Feedback helps maintain Fixio quality standards.'
                              : 'Tap to authorize your account to submit feedback.',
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
                            _handleSubmitRating();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retry Submission'),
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
                                content: Text('Connecting to Customer Support...'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.support_agent_rounded, size: 16),
                          label: const Text('Support'),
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

            // 3. Service & Technician Summary Card (Criterion 2)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFEFF6FF),
                      border: Border.all(color: const Color(0xFFBFDBFE), width: 1.5),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Color(0xFF0066FF),
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              widget.technicianName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded,
                                color: Color(0xFF0066FF), size: 16),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.serviceTitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        const Row(
                          children: [
                            Icon(Icons.bolt_rounded,
                                color: Color(0xFF16A34A), size: 14),
                            SizedBox(width: 2),
                            Text(
                              'Response Time: 14 Mins',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 4. Interactive 5-Star Rating Control (Criterion 2 & 3)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _ratingError != null
                      ? const Color(0xFFDC2626)
                      : const Color(0xFFE2E8F0),
                  width: _ratingError != null ? 1.5 : 1.0,
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'Overall Service Rating',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _starDescriptor,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _selectedStars > 0
                          ? const Color(0xFF0066FF)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5 Star Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starIndex = index + 1;
                      final isFilled = starIndex <= _selectedStars;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedStars = starIndex;
                            _ratingError = null;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Icon(
                            isFilled
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: isFilled
                                ? const Color(0xFFEAB308)
                                : const Color(0xFFCBD5E1),
                            size: 40,
                          ),
                        ),
                      );
                    }),
                  ),

                  if (_ratingError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _ratingError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // 5. Compliment Tags / Aspect Selector (Criterion 2)
            const Text(
              'What Went Well? (Optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _complimentOptions.map((item) {
                final label = item['label'] as String;
                final isSelected = _selectedCompliments.contains(label);

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedCompliments.remove(label);
                      } else {
                        _selectedCompliments.add(label);
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEFF6FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF0066FF)
                            : const Color(0xFFCBD5E1),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? const Color(0xFF0066FF)
                            : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // 6. Written Review Details (Criterion 2)
            const Text(
              'Write Review Details (Optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reviewController,
              maxLines: 3,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText:
                    'Share details of your emergency repair experience (e.g. Technician arrived within 12 mins and fixed the pipe burst efficiently).',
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

            const SizedBox(height: 16),

            // Photo Attachment Option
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
                            ? 'Repair Photo Attached (repaired_pipe.jpg)'
                            : 'Attach Photo of Completed Repair (Optional)',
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

            // 7. Technician Tip Option (Criterion 2)
            const Text(
              'Add Tip for Technician (Optional)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [0, 5, 10, 15, 20].map((amount) {
                final isSelected = _selectedTip == amount;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedTip = amount;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF0066FF)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF0066FF)
                              : const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: Text(
                        amount == 0 ? 'No Tip' : '\$$amount',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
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
                    'Simulate Submission Failure Error',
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

            // 8. Submit Feedback Button (Criterion 2 & 4)
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleSubmitRating,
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
                            'Submitting Feedback...',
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
                          Icon(Icons.star_half_rounded,
                              size: 20, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Submit Emergency Review',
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
