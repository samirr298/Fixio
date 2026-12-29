import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodel/emergency_viewmodel.dart';

class RateEmergencyServiceScreen extends StatefulWidget {
  final String orderId;
  final String technicianId;
  final String technicianName;
  final String serviceTitle;
  final bool readOnly;

  const RateEmergencyServiceScreen({
    super.key,
    required this.orderId,
    required this.technicianId,
    required this.technicianName,
    required this.serviceTitle,
    this.readOnly = false,
  });

  @override
  State<RateEmergencyServiceScreen> createState() =>
      _RateEmergencyServiceScreenState();
}

class _RateEmergencyServiceScreenState
    extends State<RateEmergencyServiceScreen> {
  // Rating State
  int _selectedStars = 0;
  final List<String> _selectedCompliments = [];
  final TextEditingController _reviewController = TextEditingController();

  // Screen States
  bool _isLoading = false;
  bool _isLoadingSavedReview = true;
  Map<String, dynamic>? _existingReview;
  String? _savedReviewLoadError;

  // Validation Error Message
  String? _ratingError;
  String? _generalError;

  // Saved Rating Record
  Map<String, dynamic>? _savedRatingRecord;

  @override
  void initState() {
    super.initState();
    _isLoadingSavedReview = widget.readOnly;
    if (widget.readOnly) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadSavedReview());
    }
  }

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
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedReview() async {
    try {
      final review = await context
          .read<EmergencyViewModel>()
          .getEmergencyReview(widget.orderId);
      if (!mounted) return;
      setState(() {
        _existingReview = review;
        _savedReviewLoadError = null;
        _isLoadingSavedReview = false;
      });
    } catch (error) {
      debugPrint('LOAD EMERGENCY REVIEW ERROR: $error');
      if (!mounted) return;
      setState(() {
        _savedReviewLoadError = 'Unable to load your saved review. Check your connection and retry.';
        _isLoadingSavedReview = false;
      });
    }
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
  Future<void> _handleSubmitRating() async {
    if (_isLoading || widget.readOnly || _existingReview != null) return;
    // Validate Required Inputs (Criterion 3)
    if (!_validateInput()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final emergencyVm = context.read<EmergencyViewModel>();
    final submitted = await emergencyVm.submitEmergencyRating(
      requestId: widget.orderId,
      technicianId: widget.technicianId,
      stars: _selectedStars,
      compliments: List<String>.from(_selectedCompliments),
      reviewText: _reviewController.text.trim(),
      tipAmount: 0,
    );
    if (!mounted) return;

    if (!submitted) {
      setState(() {
        _isLoading = false;
        _generalError =
            emergencyVm.errorMessage ?? 'Unable to submit this review.';
      });
      return;
    }

    setState(() {
      _isLoading = false;
      _savedRatingRecord = {
        'orderId': widget.orderId,
        'technician': widget.technicianName,
        'stars': _selectedStars,
        'compliments': List<String>.from(_selectedCompliments),
        'reviewText': _reviewController.text.trim(),
        'submittedAt': DateTime.now().toIso8601String(),
      };
      _existingReview = {
        'stars': _selectedStars,
        'compliments': List<String>.from(_selectedCompliments),
        'reviewText': _reviewController.text.trim(),
        'moderationStatus': 'pending',
      };
    });

    await _showRatingSuccessConfirmationModal();
  }

  Future<void> _showRatingSuccessConfirmationModal() async {
    final destination = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF16A34A),
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                'Review submitted',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Your ${_savedRatingRecord!['stars']}-star review is saved and awaiting moderation.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      Navigator.of(sheetContext).pop('completed_request'),
                  icon: const Icon(Icons.assignment_turned_in_outlined),
                  label: const Text('Back to completed request'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(sheetContext).pop('home'),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text('Go to home'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || destination == null) return;
    if (destination == 'home') {
      _goToHome();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Widget _buildSavedReview(BuildContext context) {
    final review = _existingReview!;
    final stars = review['stars'] is int ? review['stars'] as int : null;
    final compliments = review['compliments'] is List
        ? (review['compliments'] as List).whereType<String>().toList()
        : const <String>[];
    final reviewText = review['reviewText'] is String
        ? (review['reviewText'] as String).trim()
        : '';
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.rate_review_outlined,
                  size: 32,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Your submitted review',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (stars != null)
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, color: Color(0xFFEAB308)),
                      const SizedBox(width: 6),
                      Text(
                        '$stars out of 5',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                if (compliments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('What went well', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: compliments
                        .map((item) => Chip(label: Text(item)))
                        .toList(growable: false),
                  ),
                ],
                if (reviewText.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Your feedback', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(reviewText, style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 14),
                Text(
                  _moderationLabel(review['moderationStatus']),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to completed request'),
        ),
        OutlinedButton.icon(
          onPressed: _goToHome,
          icon: const Icon(Icons.home_outlined),
          label: const Text('Go to home'),
        ),
      ],
    );
  }

  Widget _buildReviewLoadFailure(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error, size: 40),
            const SizedBox(height: 12),
            Text(
              _savedReviewLoadError ?? 'Saved review details are unavailable.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () {
                setState(() {
                  _isLoadingSavedReview = true;
                  _savedReviewLoadError = null;
                });
                _loadSavedReview();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Back to completed request'),
            ),
          ],
        ),
      ),
    );
  }

  String _moderationLabel(dynamic status) => switch (status) {
    'pending' => 'Private while awaiting moderation.',
    'approved' => 'Approved review.',
    'rejected' => 'This review was not approved for publication.',
    _ => 'Review status unavailable.',
  };

  void _goToHome() {
    Navigator.of(context).popUntil((route) => route.isFirst);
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
            Text(
              widget.readOnly ? 'Your review' : 'Rate emergency service',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              '${widget.orderId} • Completed Repair',
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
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
                Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16A34A),
                  size: 12,
                ),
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
      body: _isLoadingSavedReview
          ? const Center(child: CircularProgressIndicator())
          : _savedReviewLoadError != null
          ? _buildReviewLoadFailure(context)
          : _existingReview != null
          ? _buildSavedReview(context)
          : widget.readOnly
          ? _buildReviewLoadFailure(context)
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Reviews stay private until an administrator reviews them.
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          color: Color(0xFF0066FF),
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Review moderation',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Color(0xFF1E40AF),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Your review is private while it awaits moderation and cannot be edited after submission.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF3B82F6),
                                ),
                              ),
                            ],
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
                              Icon(
                                Icons.error_outline_rounded,
                                color: Color(0xFFDC2626),
                                size: 22,
                              ),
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
                                    _generalError = null;
                                  });
                                  _handleSubmitRating();
                                },
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 16,
                                ),
                                label: const Text('Retry Submission'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFDC2626),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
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
                            border: Border.all(
                              color: const Color(0xFFBFDBFE),
                              width: 1.5,
                            ),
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
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: Color(0xFF0066FF),
                                    size: 16,
                                  ),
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
                                  Icon(
                                    Icons.bolt_rounded,
                                    color: Color(0xFF16A34A),
                                    size: 14,
                                  ),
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6.0,
                                ),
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
                            horizontal: 12,
                            vertical: 8,
                          ),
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
                    maxLength: 1000,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Share details of your emergency repair experience (e.g. Technician arrived within 12 mins and fixed the pipe burst efficiently).',
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 13,
                      ),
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
                                Icon(
                                  Icons.star_half_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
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
