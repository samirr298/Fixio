import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:glassmorphism/glassmorphism.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../model/user_model.dart';
import '../../services/location_service.dart';
import '../technician/manage_skills_services_screen.dart';
import '../technician/manage_working_hours_screen.dart';
import '../emergency/emergency_request_stream.dart';
import 'technician_booking_requests_screen.dart';
import 'set_service_coverage_screen.dart';
import 'set_service_pricing_screen.dart';
import 'technician_upcoming_jobs_screen.dart';
import '../profile/notification_centre_action.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../../widgets/common/slide_to_accept.dart';
import '../../widgets/common/pricing_breakdown_card.dart';
import 'earnings_summary_screen.dart';
import '../technician_profile/technician_profile_screen.dart';
import '../booking/customer_additional_charge_card.dart';
import 'request_additional_charge_dialog.dart';

class TechnicianDashboardScreen extends StatefulWidget {
  final UserModel user;

  const TechnicianDashboardScreen({super.key, required this.user});

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends State<TechnicianDashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    if (!widget.user.isTechnician) {
      return const Scaffold(
        body: Center(
          child: Text(
            'This dashboard is only available to technician accounts.',
          ),
        ),
      );
    }

    final List<Widget> technicianScreens = [
      TechnicianHomeTab(user: widget.user),
      TechnicianRequestsTab(technicianId: widget.user.uid),
      TechnicianUpcomingJobsScreen(technicianId: widget.user.uid),
      TechnicianEarningsTab(user: widget.user),
      TechnicianAccountProfileScreen(user: widget.user),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          NotificationCentreAction(userId: widget.user.uid),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => setState(() => _selectedIndex = 4),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: 4),
        ],
        title: const Text(
          'Fixio Pro',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: IndexedStack(index: _selectedIndex, children: technicianScreens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_active_outlined),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.work_outline),
            selectedIcon: Icon(Icons.work_rounded),
            label: 'Jobs',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Earnings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class TechnicianHomeTab extends StatelessWidget {
  final UserModel user;

  const TechnicianHomeTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0066FF), Color(0xFF0044BB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: GlassmorphicContainer(
              borderRadius: 20,
              blur: 10,
              border: 1,
              linearGradient: const LinearGradient(
                colors: [Color(0x33FFFFFF), Color(0x12FFFFFF)],
              ),
              borderGradient: const LinearGradient(
                colors: [Color(0x66FFFFFF), Color(0x22FFFFFF)],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, ${user.fullName}!',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Manage your availability and incoming service requests.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.05,
                    children: [
                      _DashboardShortcut(
                        title: 'Skills & services',
                        icon: Icons.handyman_outlined,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const ManageSkillsServicesScreen(),
                          ),
                        ),
                      ),
                      _DashboardShortcut(
                        title: 'Coverage area',
                        icon: Icons.radar_rounded,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SetServiceCoverageScreen(user: user),
                          ),
                        ),
                      ),
                      _DashboardShortcut(
                        title: 'Working hours',
                        icon: Icons.access_time_rounded,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const ManageWorkingHoursScreen(),
                          ),
                        ),
                      ),
                      _DashboardShortcut(
                        title: 'Service pricing',
                        icon: Icons.payments_outlined,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const SetServicePricingScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Quick Overview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.emergency_outlined),
              title: Text('Emergency assignments'),
              subtitle: Text(
                'View real assigned emergency jobs in the Requests tab.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardShortcut extends StatelessWidget {
  const _DashboardShortcut({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 19, color: const Color(0xFF0066FF)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class TechnicianRequestsTab extends StatelessWidget {
  final String technicianId;
  final LocationService? locationService;

  const TechnicianRequestsTab({
    super.key,
    required this.technicianId,
    this.locationService,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const Material(
            color: Colors.white,
            child: TabBar(
              tabs: [
                Tab(text: 'Service requests'),
                Tab(text: 'Emergency jobs'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                TechnicianBookingRequestsScreen(technicianId: technicianId),
                _AssignedEmergencyJobsList(
                  technicianId: technicianId,
                  locationService: locationService,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignedEmergencyJobsList extends StatelessWidget {
  const _AssignedEmergencyJobsList({
    required this.technicianId,
    this.locationService,
  });

  final String technicianId;
  final LocationService? locationService;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<EmergencyRequestModel>>(
      stream: context
          .read<EmergencyViewModel>()
          .watchTechnicianEmergencyRequests(technicianId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load assigned emergency jobs: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final requests =
            (snapshot.data ?? const <EmergencyRequestModel>[])
                .where(
                  (request) =>
                      request.assignedTechnicianId == technicianId &&
                      const {
                        'assigned',
                        'accepted',
                        'en_route',
                        'arrived',
                        'in_progress',
                      }.contains(request.status.toLowerCase()),
                )
                .toList()
              ..sort((left, right) {
                final leftTime = left.assignedAt ?? left.createdAt;
                final rightTime = right.assignedAt ?? right.createdAt;
                if (leftTime == null) return 1;
                if (rightTime == null) return -1;
                return rightTime.compareTo(leftTime);
              });
        if (requests.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No emergency jobs are currently assigned to you.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) => _EmergencyJobCard(
            key: ValueKey(requests[index].id),
            request: requests[index],
            locationService: locationService,
          ),
        );
      },
    );
  }
}

class _EmergencyJobCard extends StatefulWidget {
  final EmergencyRequestModel request;
  final LocationService? locationService;

  const _EmergencyJobCard({
    super.key,
    required this.request,
    this.locationService,
  });

  @override
  State<_EmergencyJobCard> createState() => _EmergencyJobCardState();
}

class _EmergencyJobCardState extends State<_EmergencyJobCard>
    with WidgetsBindingObserver {
  late final LocationService _locationService;
  late final EmergencyViewModel _emergencyViewModel;
  StreamSubscription<void>? _locationSubscription;
  bool _isUpdatingStatus = false;
  bool _isStartingLocation = false;
  bool _isSharingLocation = false;
  String? _locationMessage;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? LocationService();
    _emergencyViewModel = context.read<EmergencyViewModel>();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant _EmergencyJobCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isTerminal(widget.request.status) &&
        !_isTerminal(oldWidget.request.status)) {
      unawaited(_stopLocalLocationSharing());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_stopLocationSharing(showFeedback: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopLocationSharing(showFeedback: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final nextStatus = _nextStatus(request.status);
    final isTerminal = _isTerminal(request.status);
    final canShareLocation = const {
      'accepted',
      'en_route',
      'arrived',
    }.contains(request.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFFFFF5F5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFFECACA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.emergency_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      request.category.isEmpty
                          ? 'Emergency request'
                          : request.category,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Text(
                    'URGENT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            SelectableText('Request ID: ${request.id}'),
            const SizedBox(height: 6),
            Text(request.description),
            const SizedBox(height: 6),
            if (request.estimatedCostNpr != null)
              PricingBreakdownCard(
                snapshot: request.pricingSnapshot,
                fallbackNpr: request.estimatedCostNpr,
                title: 'Emergency price estimate',
              )
            else
              const Text(
                'No service estimate configured. Confirm pricing with the customer before extra work.',
                style: TextStyle(
                  color: Color(0xFF92400E),
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (request.address.trim().isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on_outlined),
                title: Text(request.address),
                subtitle: request.hasValidCoordinates
                    ? Text(
                        '${request.latitude.toStringAsFixed(5)}, '
                        '${request.longitude.toStringAsFixed(5)}',
                      )
                    : null,
              ),
            if (request.customerPhone.trim().isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.phone_outlined),
                title: const Text('Customer contact'),
                subtitle: SelectableText(request.customerPhone),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.assignment_outlined),
              title: Text('Status: ${emergencyStatusLabel(request.status)}'),
              subtitle: Text(
                'Assigned ${emergencyTimestampLabel(context, request.assignedAt)}',
              ),
            ),
            if (request.assignedTechnicianId != null)
              AdditionalChargeRequestsPanel(
                emergencyRequestId: request.id,
                baseAmountNpr: request.estimatedCostNpr,
                currentUserId: request.assignedTechnicianId!,
                isTechnician: true,
              ),
            if (_locationMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _locationMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (request.status.toLowerCase() == 'assigned')
                  OutlinedButton(
                    onPressed: _isUpdatingStatus
                        ? null
                        : () => _declineEmergency(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFDC2626)),
                    ),
                    child: const Text('Decline'),
                  ),
                if (nextStatus != null &&
                    request.status.toLowerCase() != 'assigned')
                  FilledButton(
                    onPressed: _isUpdatingStatus
                        ? null
                        : () => _advanceStatus(nextStatus),
                    child: _isUpdatingStatus
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_statusActionLabel(nextStatus)),
                  ),
                if (canShareLocation)
                  OutlinedButton.icon(
                    onPressed: _isStartingLocation
                        ? null
                        : _isSharingLocation
                        ? () => _stopLocationSharing()
                        : () => _startLocationSharing(),
                    icon: _isStartingLocation
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _isSharingLocation
                                ? Icons.location_disabled
                                : Icons.my_location,
                          ),
                    label: Text(
                      _isSharingLocation
                          ? 'Stop sharing location'
                          : 'Share live location',
                    ),
                  ),
                if (isTerminal)
                  const Chip(
                    avatar: Icon(Icons.check_circle_outline, size: 18),
                    label: Text('Finished'),
                  ),
              ],
            ),
            if (request.status.toLowerCase() == 'assigned')
              SlideToAccept(
                label: 'Slide to accept emergency',
                activeColor: const Color(0xFFB91C1C),
                onAccepted: () => _advanceStatus('accepted'),
              ),
            if (request.estimatedCostNpr != null &&
                request.estimatedCostNpr! > 0 &&
                const {
                  'assigned',
                  'accepted',
                  'en_route',
                  'arrived',
                  'in_progress',
                }.contains(request.status.toLowerCase()))
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isUpdatingStatus
                      ? null
                      : () => _requestEmergencyAdditionalCharge(request),
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('Request additional charges'),
                ),
              ),
            if (canShareLocation)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Location sharing is foreground-only and stops when the app is backgrounded.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<bool> _advanceStatus(String status) async {
    setState(() {
      _isUpdatingStatus = true;
      _locationMessage = null;
    });
    final viewModel = context.read<EmergencyViewModel>();
    final succeeded = await viewModel.updateEmergencyJobStatus(
      widget.request.id,
      status,
    );
    if (!mounted) return succeeded;
    setState(() => _isUpdatingStatus = false);
    _showMessage(
      succeeded
          ? 'Emergency status updated to ${emergencyStatusLabel(status)}.'
          : viewModel.errorMessage ?? 'Unable to update emergency status.',
    );
    return succeeded;
  }

  Future<void> _declineEmergency() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Decline emergency request?'),
        content: const Text(
          'The request will be offered to another available technician.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isUpdatingStatus = true;
      _locationMessage = null;
    });
    final succeeded = await _emergencyViewModel.declineEmergencyAssignment(
      widget.request.id,
    );
    if (!mounted) return;
    setState(() => _isUpdatingStatus = false);
    _showMessage(
      succeeded
          ? 'Emergency request declined and sent to the next available technician.'
          : _emergencyViewModel.errorMessage ??
                'Unable to decline this emergency request.',
    );
  }

  Future<void> _requestEmergencyAdditionalCharge(
    EmergencyRequestModel request,
  ) async {
    final technicianId = request.assignedTechnicianId;
    final originalAmount = request.estimatedCostNpr;
    if (technicianId == null || originalAmount == null || originalAmount <= 0) {
      _showMessage('A configured emergency estimate is required first.');
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    final submitted = await RequestAdditionalChargeDialog.show(
      context,
      emergencyRequestId: request.id,
      customerId: request.customerId,
      technicianId: technicianId,
      technicianName: user?.displayName?.trim().isNotEmpty == true
          ? user!.displayName!.trim()
          : 'Assigned technician',
      originalBookingAmount: originalAmount,
    );
    if (!mounted || submitted != true) return;
    _showMessage(
      'Additional charge request sent to the customer for approval.',
    );
  }

  Future<void> _startLocationSharing() async {
    if (_isStartingLocation || _isSharingLocation) return;
    setState(() {
      _isStartingLocation = true;
      _locationMessage = null;
    });
    try {
      final locationStream = await _locationService.getLocationStream();
      if (!mounted) return;
      DateTime? lastLocationWrite;
      _locationSubscription = locationStream
          .asyncMap((position) async {
            final capturedAt = DateTime.now();
            if (lastLocationWrite != null &&
                capturedAt.difference(lastLocationWrite!) <
                    const Duration(seconds: 15)) {
              return;
            }
            if (!LocationService.hasValidCoordinates(
              position.latitude,
              position.longitude,
            )) {
              throw StateError('The device returned an invalid GPS location.');
            }
            final updated = await _emergencyViewModel
                .updateEmergencyTechnicianLocation(
                  widget.request.id,
                  position.latitude,
                  position.longitude,
                );
            if (!updated) {
              throw StateError(
                _emergencyViewModel.errorMessage ??
                    'The backend did not confirm the location update.',
              );
            }
            lastLocationWrite = capturedAt;
          })
          .listen(
            (_) {},
            onError: (Object error, StackTrace stackTrace) {
              unawaited(_handleLocationStreamError(error));
            },
          );
      setState(() {
        _isSharingLocation = true;
        _isStartingLocation = false;
      });
      _showMessage('Live location sharing started.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isStartingLocation = false;
        _locationMessage = 'Unable to start live location sharing: $error';
      });
    }
  }

  Future<void> _handleLocationStreamError(Object error) async {
    if (mounted) {
      setState(() {
        _locationMessage = 'Live location sharing stopped: $error';
      });
    }
    await _stopLocationSharing(showFeedback: false);
  }

  Future<void> _stopLocalLocationSharing() async {
    final subscription = _locationSubscription;
    _locationSubscription = null;
    await subscription?.cancel();
    if (mounted) {
      setState(() {
        _isSharingLocation = false;
        _isStartingLocation = false;
      });
    }
  }

  Future<void> _stopLocationSharing({bool showFeedback = true}) async {
    final wasSharing = _isSharingLocation || _locationSubscription != null;
    await _stopLocalLocationSharing();
    if (!wasSharing) return;

    final succeeded = await _emergencyViewModel
        .stopEmergencyTechnicianLocationSharing(widget.request.id);
    if (!succeeded && mounted) {
      setState(() {
        _locationMessage =
            'Local GPS stopped, but the server could not confirm stopping. '
            'The last location expires automatically.';
      });
    }
    if (showFeedback && mounted) {
      _showMessage(
        succeeded
            ? 'Live location sharing stopped.'
            : 'Could not confirm stopping location sharing.',
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String? _nextStatus(String status) {
    switch (status) {
      case 'assigned':
        return 'accepted';
      case 'accepted':
        return 'en_route';
      case 'en_route':
        return 'arrived';
      case 'arrived':
        return 'completed';
      default:
        return null;
    }
  }

  String _statusActionLabel(String status) {
    switch (status) {
      case 'accepted':
        return 'Accept emergency';
      case 'en_route':
        return 'Start en route';
      case 'arrived':
        return 'Mark arrived';
      case 'completed':
        return 'Complete job';
      default:
        return 'Update status';
    }
  }

  bool _isTerminal(String status) =>
      status == 'completed' || status == 'cancelled';
}

class TechnicianEarningsTab extends StatelessWidget {
  final UserModel? user;

  const TechnicianEarningsTab({super.key, this.user});

  @override
  Widget build(BuildContext context) {
    return EarningsSummaryScreen(user: user);
  }
}
