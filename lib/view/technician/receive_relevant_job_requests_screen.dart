import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../model/technician_model.dart';
import '../../repository/booking_repository.dart';
import '../../viewmodel/technician_viewmodel.dart';

class ReceiveRelevantJobRequestsScreen extends StatefulWidget {
  const ReceiveRelevantJobRequestsScreen({super.key});

  @override
  State<ReceiveRelevantJobRequestsScreen> createState() =>
      _ReceiveRelevantJobRequestsScreenState();
}

class _ReceiveRelevantJobRequestsScreenState
    extends State<ReceiveRelevantJobRequestsScreen> {
  // AC1: Authorization & Duty State
  final bool _isAuthorizedTechnician = true;
  bool _isOnline = true;
  double _serviceRadiusKm = 10.0; // 1 km to 25 km

  // Filter & Matching Controls
  String _selectedWorkType = 'All Requests'; // 'All Requests', 'Emergency SOS', 'Scheduled'
  final Set<String> _selectedSkills = {
    'Plumbing Repair',
    'Pipe Leak Expert',
    'Water Heater',
  };

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  // AC2: Available Skill Disciplines for Matching
  final List<String> _availableSkillDisciplines = [
    'Plumbing Repair',
    'Pipe Leak Expert',
    'Water Heater',
    'Drain Cleaning',
    'Electrical Wiring',
    'Circuit Breaker',
  ];

  // AC2 & AC4: Dummy Incoming Job Requests Feed matching skills
  final List<Map<String, dynamic>> _jobRequestsFeed = [
    {
      'jobId': 'JOB-9402',
      'title': 'Emergency Kitchen Pipe Burst',
      'category': 'Plumbing Repair',
      'skillMatchPercent': 98,
      'isEmergency': true,
      'customerName': 'Suman Adhikari',
      'address': '124 Durbar Marg, Apt 4B, Kathmandu',
      'distanceKm': 1.8,
      'payoutRate': '\$45.00 / hr',
      'estimatedHours': '1.5 - 2 hrs',
      'timeAgo': '2 mins ago',
      'problemNote':
          'Main pipe under sink burst. Water flowing rapidly. Needs immediate shutdown & extraction.',
      'status': 'PENDING',
    },
    {
      'jobId': 'JOB-9408',
      'title': 'Water Heater Thermostat Replacement',
      'category': 'Water Heater',
      'skillMatchPercent': 94,
      'isEmergency': false,
      'customerName': 'Aastha Sharma',
      'address': '78 Lazimpat Road, Kathmandu',
      'distanceKm': 4.2,
      'payoutRate': '\$60.00 Flat',
      'estimatedHours': '1 hr',
      'timeAgo': '8 mins ago',
      'problemNote':
          'Solar water heater backup element not heating up. Replacement part ready.',
      'status': 'PENDING',
    },
    {
      'jobId': 'JOB-9415',
      'title': 'Bathroom Drain Clog Clearing',
      'category': 'Drain Cleaning',
      'skillMatchPercent': 91,
      'isEmergency': true,
      'customerName': 'Pradeep Giri',
      'address': '45 Jhamsikhel, Lalitpur',
      'distanceKm': 6.5,
      'payoutRate': '\$40.00 / hr',
      'estimatedHours': '1 hr',
      'timeAgo': '15 mins ago',
      'problemNote':
          'Main shower drain backed up. High-pressure snake required.',
      'status': 'PENDING',
    },
  ];

  void _acceptJobRequest(Map<String, dynamic> job) async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });

    // AC1: Authorization Check
    if (!_isAuthorizedTechnician) {
      _showError(
          'Unauthorized session. Only verified technicians can accept job requests.');
      return;
    }

    // AC3: Validation Check (Technician must be online to accept jobs)
    if (!_isOnline) {
      _showError(
          'You are currently Offline. Switch your duty status to Online to accept job requests.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(milliseconds: 1200));

    if (!mounted) return;

    // AC5: Simulated Edge-Case Error Handling (e.g. Job claimed by another tech)
    if (job['jobId'] == 'JOB-9415') {
      setState(() {
        _isLoading = false;
      });
      _showJobClaimedErrorDialog(job);
      return;
    }

    // AC4: Successful Record Save & Status Confirmation
    setState(() {
      _isLoading = false;
      job['status'] = 'ACCEPTED';
      _successMessage =
          'Job #${job['jobId']} Accepted! Customer contact details unlocked.';
    });

    _showAcceptanceConfirmationDialog(job);
  }

  void _declineJobRequest(Map<String, dynamic> job) {
    setState(() {
      _jobRequestsFeed.removeWhere((item) => item['jobId'] == job['jobId']);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Job #${job['jobId']} declined and removed from feed.'),
        backgroundColor: const Color(0xFF475569),
      ),
    );
  }

  void _showError(String msg) {
    setState(() {
      _errorMessage = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookingRepo = Provider.of<BookingRepository?>(context, listen: false);
    final techVm = Provider.of<TechnicianViewModel?>(context, listen: false);

    final activeTechnician = techVm?.currentTechnicianProfile ??
        Technician(
          id: 'navam_shrestha_uid',
          name: 'Navam Shrestha',
          phone: '+977 9841234567',
          serviceIds: _selectedSkills.toList(),
          isAvailable: _isOnline,
          serviceRadiusKm: _serviceRadiusKm,
          experienceYears: 5,
        );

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
              'Relevant Job Requests',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Skill & Radius Matching',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          // Refresh Button
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0066FF)),
            onPressed: () {
              setState(() {
                _errorMessage = null;
                _successMessage = null;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Refreshing matching job requests...')),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // AC1: Authorization & Duty Switch Header Card
            _buildDutyAuthorizationCard(),

            const SizedBox(height: 16),

            // Messages Feedback Banners (AC3, AC4, AC5)
            if (_errorMessage != null) _buildErrorBanner(),
            if (_successMessage != null) _buildSuccessBanner(),

            // AC2: Skill & Radius Matching Controls Card
            _buildMatchingPreferencesCard(),

            const SizedBox(height: 20),

            // Stream Builder for Real-Time Firestore Pending Jobs (US-32 Integration)
            if (bookingRepo != null && techVm != null)
              StreamBuilder<List<BookingModel>>(
                stream: techVm.watchRelevantJobRequests(
                  technician: activeTechnician,
                  bookingRepository: bookingRepo,
                  filterRadiusKm: _serviceRadiusKm,
                  selectedSkillFilter: _selectedSkills,
                  workTypeFilter: _selectedWorkType,
                ),
                builder: (context, snapshot) {
                  final realBookings = snapshot.data ?? [];
                  final List<Map<String, dynamic>> combinedJobs = [
                    ...realBookings.map((b) => {
                          'jobId': b.id,
                          'title': b.serviceTitle,
                          'category': b.category,
                          'skillMatchPercent': 98,
                          'isEmergency': b.isEmergency,
                          'customerName': b.customerName,
                          'address': b.address,
                          'distanceKm': TechnicianViewModel.calculateDistanceInKm(
                            activeTechnician.latitude,
                            activeTechnician.longitude,
                            b.latitude,
                            b.longitude,
                          ).roundToDouble(),
                          'payoutRate': b.payoutRate,
                          'estimatedHours': '1 - 2 hrs',
                          'timeAgo': 'Just now',
                          'problemNote': b.description,
                          'status': b.status.toUpperCase(),
                        }),
                    ..._jobRequestsFeed.where((job) {
                      if (job['distanceKm'] > _serviceRadiusKm) return false;
                      if (_selectedWorkType == 'Emergency SOS' && !job['isEmergency']) return false;
                      if (_selectedWorkType == 'Scheduled' && job['isEmergency']) return false;
                      if (_selectedSkills.isNotEmpty && !_selectedSkills.contains(job['category'])) {
                        return false;
                      }
                      return true;
                    }),
                  ];

                  return _buildFeedContent(combinedJobs);
                },
              )
            else
              _buildFeedContent(
                _jobRequestsFeed.where((job) {
                  if (job['distanceKm'] > _serviceRadiusKm) return false;
                  if (_selectedWorkType == 'Emergency SOS' && !job['isEmergency']) return false;
                  if (_selectedWorkType == 'Scheduled' && job['isEmergency']) return false;
                  if (_selectedSkills.isNotEmpty && !_selectedSkills.contains(job['category'])) {
                    return false;
                  }
                  return true;
                }).toList(),
              ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedContent(List<Map<String, dynamic>> jobs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // AC2: Relevant Job Requests Feed Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.work_history_outlined,
                    color: Color(0xFF0066FF), size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Matching Requests',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${jobs.length} Available',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0066FF),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              '< ${_serviceRadiusKm.toStringAsFixed(0)} km away',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // AC2 & AC4: Job Request Feed Items
        if (!_isOnline)
          _buildOfflineFeedMessage()
        else if (jobs.isEmpty)
          _buildEmptyJobsFeedView()
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: jobs.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return _buildJobCard(jobs[index]);
            },
          ),
      ],
    );
  }

  // Widget 1: Authorization & Duty Toggle Card (AC1)
  Widget _buildDutyAuthorizationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isOnline ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _isOnline
                  ? const Color(0xFF16A34A).withValues(alpha: 0.1)
                  : const Color(0xFF64748B).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isOnline ? Icons.power_settings_new : Icons.power_off,
              color: _isOnline ? const Color(0xFF16A34A) : const Color(0xFF64748B),
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Text(
                      'Verified Technician',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.verified, color: Color(0xFF0066FF), size: 16),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _isOnline
                      ? 'Duty Status: ONLINE • Receiving live requests'
                      : 'Duty Status: OFFLINE • Toggle switch to receive jobs',
                  style: TextStyle(
                    fontSize: 12,
                    color: _isOnline
                        ? const Color(0xFF15803D)
                        : const Color(0xFF64748B),
                    fontWeight: _isOnline ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isOnline,
            activeTrackColor: const Color(0xFF16A34A),
            onChanged: (val) {
              setState(() {
                _isOnline = val;
                if (!val) {
                  _errorMessage = null;
                }
              });
            },
          ),
        ],
      ),
    );
  }

  // Widget 2: Skill & Radius Preferences Card (AC2 & AC3)
  Widget _buildMatchingPreferencesCard() {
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Job Matching Criteria',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                '${_selectedSkills.length} Skills Active',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0066FF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Maximum Service Radius Slider
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Max Service Radius:',
                style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
              ),
              Text(
                '${_serviceRadiusKm.toStringAsFixed(0)} km',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF0066FF),
              inactiveTrackColor: const Color(0xFFE2E8F0),
              thumbColor: const Color(0xFF0066FF),
              overlayColor: const Color(0x290066FF),
            ),
            child: Slider(
              value: _serviceRadiusKm,
              min: 1.0,
              max: 25.0,
              divisions: 24,
              label: '${_serviceRadiusKm.toStringAsFixed(0)} km',
              onChanged: (val) {
                setState(() {
                  _serviceRadiusKm = val;
                });
              },
            ),
          ),

          const SizedBox(height: 8),

          // Active Skills Filter Chips
          const Text(
            'Matched Skill Disciplines:',
            style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _availableSkillDisciplines.map((skill) {
              final isSelected = _selectedSkills.contains(skill);
              return FilterChip(
                label: Text(skill),
                selected: isSelected,
                selectedColor: const Color(0xFFEFF6FF),
                checkmarkColor: const Color(0xFF0066FF),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? const Color(0xFF0066FF) : const Color(0xFF475569),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                side: BorderSide(
                  color: isSelected ? const Color(0xFF0066FF) : const Color(0xFFCBD5E1),
                ),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedSkills.add(skill);
                    } else {
                      _selectedSkills.remove(skill);
                    }
                  });
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 12),

          // Work Type Segmented Controls
          Row(
            children: ['All Requests', 'Emergency SOS', 'Scheduled'].map((type) {
              final isSelected = _selectedWorkType == type;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _selectedWorkType = type;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      backgroundColor:
                          isSelected ? const Color(0xFF0066FF) : Colors.white,
                      foregroundColor:
                          isSelected ? Colors.white : const Color(0xFF475569),
                      side: BorderSide(
                        color: isSelected
                            ? const Color(0xFF0066FF)
                            : const Color(0xFFCBD5E1),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      type,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // Widget 3: Individual Job Request Card (AC2 & AC4)
  Widget _buildJobCard(Map<String, dynamic> job) {
    final isAccepted = job['status'] == 'ACCEPTED';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAccepted
              ? const Color(0xFFBBF7D0)
              : job['isEmergency']
                  ? const Color(0xFFFCA5A5)
                  : const Color(0xFFE2E8F0),
          width: job['isEmergency'] ? 1.5 : 1,
        ),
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
          // Card Top Row: Badges & Payout Rate
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (job['isEmergency'])
                Container(
                  margin: const EdgeInsets.only(right: 6),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${job['skillMatchPercent']}% MATCH',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                job['payoutRate'],
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0066FF),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Title & Time
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  job['title'],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Text(
                job['timeAgo'],
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Customer & Distance Info
          Row(
            children: [
              const Icon(Icons.person_outline, size: 14, color: Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                job['customerName'],
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.navigation_outlined, size: 14, color: Color(0xFF0066FF)),
              const SizedBox(width: 4),
              Text(
                '${job['distanceKm']} km away',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0066FF),
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.schedule, size: 14, color: Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                job['estimatedHours'],
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Problem Note Box
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Text(
              job['problemNote'],
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
            ),
          ),

          const SizedBox(height: 14),

          // Action Buttons: Accept / Decline (AC4)
          if (isAccepted)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 18),
                  SizedBox(width: 6),
                  Text(
                    'JOB ACCEPTED • EN ROUTE TO LOCATION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _declineJobRequest(job),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : () => _acceptJobRequest(job),
                    icon: const Icon(Icons.bolt, size: 18),
                    label: const Text('Accept Job Request'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0066FF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // Offline Feed View
  Widget _buildOfflineFeedMessage() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Icon(Icons.power_settings_new_rounded,
              size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          const Text(
            'You are Currently Offline',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Turn your duty status switch to ONLINE at the top to start receiving relevant job dispatches.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  // Empty Feed View
  Widget _buildEmptyJobsFeedView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: const [
          Icon(Icons.search_off_rounded, size: 40, color: Color(0xFF94A3B8)),
          SizedBox(height: 12),
          Text(
            'No Matching Job Requests Nearby',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Try expanding your service radius or enabling more skill disciplines above.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  // Error Banner Widget (AC3 / AC5)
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

  // Success Banner Widget (AC4)
  Widget _buildSuccessBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Color(0xFF16A34A), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _successMessage!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF14532D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // AC4: Acceptance Confirmation Dialog
  void _showAcceptanceConfirmationDialog(Map<String, dynamic> job) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 26),
            SizedBox(width: 8),
            Text('Job Dispatch Accepted!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You have been assigned to Job #${job['jobId']} (${job['title']}).',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildDialogDetailRow('Customer Name:', job['customerName']),
            _buildDialogDetailRow('Destination Address:', job['address']),
            _buildDialogDetailRow('Distance:', '${job['distanceKm']} km away'),
            _buildDialogDetailRow('Payout Rate:', job['payoutRate']),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Starting GPS navigation to ${job['address']}...'),
                ),
              );
            },
            icon: const Icon(Icons.navigation, size: 16),
            label: const Text('Start Navigation'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0066FF),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // AC5: Error Dialog (Job Claimed by another tech)
  void _showJobClaimedErrorDialog(Map<String, dynamic> job) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 26),
            SizedBox(width: 8),
            Text('Job Already Claimed'),
          ],
        ),
        content: Text(
          'Job #${job['jobId']} (${job['title']}) was claimed by another nearby technician just a moment ago.',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _jobRequestsFeed.removeWhere((item) => item['jobId'] == job['jobId']);
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0066FF),
              foregroundColor: Colors.white,
            ),
            child: const Text('Refresh Feed'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
