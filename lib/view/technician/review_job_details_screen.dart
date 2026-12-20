import 'package:flutter/material.dart';

class ReviewJobDetailsScreen extends StatefulWidget {
  final Map<String, dynamic>? jobData;

  const ReviewJobDetailsScreen({
    super.key,
    this.jobData,
  });

  @override
  State<ReviewJobDetailsScreen> createState() => _ReviewJobDetailsScreenState();
}

class _ReviewJobDetailsScreenState extends State<ReviewJobDetailsScreen> {
  // AC1: Authorization state
  final bool _isAuthorizedTechnician = true;

  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _acceptedJobRecord;

  // Selected or passed job details
  late Map<String, dynamic> _job;

  @override
  void initState() {
    super.initState();
    _job = widget.jobData ?? {
      'jobId': 'JOB-9402',
      'title': 'Emergency Kitchen Pipe Burst',
      'category': 'Plumbing Repair',
      'skillMatchPercent': 98,
      'isEmergency': true,
      'customerName': 'Suman Adhikari',
      'customerPhone': '+977 9841234567',
      'customerRating': 4.9,
      'address': '124 Durbar Marg, Apt 4B, Kathmandu',
      'accessCode': 'Ring bell 4B at main entrance. Gate code #4092.',
      'distanceKm': 1.8,
      'payoutRate': 'Rs. 1,250',
      'payoutType': 'Estimated Total (1.5 hrs)',
      'timeAgo': '3 mins ago',
      'problemNote':
          'Main water supply pipe under the kitchen sink burst unexpectedly. Water is flooding the kitchen floor quickly. Main shut-off valve behind wall is stiff and difficult to turn.',
      'damagePhotos': [
        'Sink_pipe_burst.jpg',
        'Kitchen_floor_water.jpg',
      ],
      'status': 'PENDING',
    };
  }

  void _handleAcceptJob() async {
    setState(() {
      _errorMessage = null;
    });

    // AC1: Authorization Check
    if (!_isAuthorizedTechnician) {
      setState(() {
        _errorMessage =
            'Unauthorized user session. Only verified technicians can accept job dispatches.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(milliseconds: 1400));

    if (!mounted) return;

    // AC4: Successful Record Update & Confirmation
    setState(() {
      _isLoading = false;
      _job['status'] = 'ACCEPTED';
      _acceptedJobRecord = {
        'dispatchId': _job['jobId'],
        'acceptedAt': DateTime.now(),
        'status': 'EN ROUTE TO LOCATION',
      };
    });
  }

  void _handleDeclineJob() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Job ${_job['jobId']} declined and skipped.'),
        backgroundColor: const Color(0xFF475569),
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isAccepted = _job['status'] == 'ACCEPTED';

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
              'Review Job Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Technician Review & Decision',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified, color: Color(0xFF0066FF), size: 14),
                const SizedBox(width: 4),
                Text(
                  '${_job['skillMatchPercent']}% Match',
                  style: const TextStyle(
                    color: Color(0xFF0066FF),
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
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // AC1: Technician Authorization Banner
            _buildAuthorizationCard(),

            const SizedBox(height: 16),

            // AC5: Error Banner (If any)
            if (_errorMessage != null) _buildErrorBanner(),

            // AC4: Acceptance Confirmation Card (If accepted)
            if (isAccepted) ...[
              _buildAcceptanceConfirmationCard(),
              const SizedBox(height: 20),
            ],

            // AC2: Section 1 - Header Overview Card
            _buildJobHeaderCard(),

            const SizedBox(height: 20),

            // AC2: Section 2 - Customer Info Card
            _buildSectionHeader('Customer Details', Icons.person_outline),
            const SizedBox(height: 10),
            _buildCustomerDetailsCard(),

            const SizedBox(height: 20),

            // AC2: Section 3 - Problem Description & Photos
            _buildSectionHeader('Problem Description & Photos', Icons.report_problem_outlined),
            const SizedBox(height: 10),
            _buildProblemDescriptionCard(),

            const SizedBox(height: 20),

            // AC2: Section 4 - Location & Access Info
            _buildSectionHeader('Job Location & Access Code', Icons.location_on_outlined),
            const SizedBox(height: 10),
            _buildLocationAccessCard(),

            const SizedBox(height: 20),

            // AC2: Section 5 - Payout & Financial Breakdown
            _buildSectionHeader('Estimated Payout Breakdown', Icons.payments_outlined),
            const SizedBox(height: 10),
            _buildPayoutBreakdownCard(),

            const SizedBox(height: 24),

            // AC2 & AC4: Bottom Decision Action Buttons
            if (!isAccepted)
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        onPressed: _handleDeclineJob,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF64748B),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Decline / Skip',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _handleAcceptJob,
                        icon: _isLoading
                            ? const SizedBox.shrink()
                            : const Icon(Icons.bolt, size: 20),
                        label: _isLoading
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Accepting...',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Accept Job Request',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0066FF),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          disabledBackgroundColor: const Color(0xFF93C5FD),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // Widget 1: Authorization Status Card (AC1)
  Widget _buildAuthorizationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isAuthorizedTechnician ? const Color(0xFFF0F9FF) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isAuthorizedTechnician ? const Color(0xFFBAE6FD) : const Color(0xFFFECACA),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_user, color: Color(0xFF0066FF), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isAuthorizedTechnician
                  ? 'Navam Shrestha • Verified Independent Technician'
                  : 'Authorization Required',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0369A1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget 2: Section Header Helper
  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF0066FF)),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  // Widget 3: Job Header Overview Card (AC2)
  Widget _buildJobHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _job['isEmergency'] ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
          width: _job['isEmergency'] ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (_job['isEmergency'])
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.bolt, color: Color(0xFFDC2626), size: 12),
                      SizedBox(width: 2),
                      Text(
                        'EMERGENCY SOS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _job['category'],
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                _job['timeAgo'],
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            _job['title'],
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Job ID: ${_job['jobId']}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  // Widget 4: Customer Details Card (AC2)
  Widget _buildCustomerDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF0066FF).withValues(alpha: 0.1),
            child: const Icon(Icons.person, color: Color(0xFF0066FF), size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _job['customerName'],
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, color: Color(0xFF0066FF), size: 14),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${_job['customerRating']} Rating • Customer Account',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.phone, color: Color(0xFF16A34A)),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Calling customer ${_job['customerName']} (${_job['customerPhone']})...'),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // Widget 5: Problem Description & Media (AC2)
  Widget _buildProblemDescriptionCard() {
    final List<String> photos = List<String>.from(_job['damagePhotos'] ?? []);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _job['problemNote'],
            style: const TextStyle(fontSize: 14, color: Color(0xFF334155), height: 1.4),
          ),
          const SizedBox(height: 14),
          if (photos.isNotEmpty) ...[
            const Text(
              'Attached Damage Photos:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: photos.map((photo) {
                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.image, size: 16, color: Color(0xFF0066FF)),
                      const SizedBox(width: 6),
                      Text(
                        photo,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // Widget 6: Location & Access Details Card (AC2)
  Widget _buildLocationAccessCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFFDC2626), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _job['address'],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_job['distanceKm']} km away',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.key_outlined, color: Color(0xFF64748B), size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Access Code & Instructions:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _job['accessCode'],
                      style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget 7: Payout & Financial Breakdown Card (AC2)
  Widget _buildPayoutBreakdownCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Technician Payout Rate:',
                style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
              ),
              Text(
                _job['payoutRate'],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0066FF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Payout Type:',
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
              Text(
                _job['payoutType'],
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                'Payment Method:',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              Text(
                'Cash on Completion / In-App',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Widget 8: Acceptance Confirmation Card (AC4)
  Widget _buildAcceptanceConfirmationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        children: [
          Row(
            children: const [
              Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 24),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Job Dispatch Accepted!',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF14532D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'You are assigned to this job. Customer contact and full navigation have been unlocked.',
            style: TextStyle(fontSize: 13, color: Color(0xFF15803D)),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Starting turn-by-turn navigation to ${_job['address']}...'),
                  ),
                );
              },
              icon: const Icon(Icons.navigation, size: 18),
              label: const Text('Start GPS Navigation'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Error Banner Widget (AC5)
  Widget _buildErrorBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
            ),
          ),
        ],
      ),
    );
  }
}
