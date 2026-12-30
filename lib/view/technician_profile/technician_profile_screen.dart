import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../model/technician_directory_profile.dart';
import '../../model/user_model.dart';
import '../../repository/technician_repository.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/favourite_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../booking/booking_screen.dart';
import '../profile/notification_centre_screen.dart';
import '../technician/earnings_summary_screen.dart';
import '../technician/manage_skills_services_screen.dart';
import '../technician/manage_working_hours_screen.dart';
import '../technician/set_service_coverage_screen.dart';
import '../technician/technician_reviews_screen.dart';
import '../technician/technician_work_history_screen.dart';
import '../technician/technician_verification_screen.dart';
import '../../widgets/technician/technician_availability_card.dart';

class TechnicianAccountProfileScreen extends StatefulWidget {
  final UserModel user;

  const TechnicianAccountProfileScreen({super.key, required this.user});

  @override
  State<TechnicianAccountProfileScreen> createState() =>
      _TechnicianAccountProfileScreenState();
}

class _TechnicianAccountProfileScreenState
    extends State<TechnicianAccountProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TechnicianViewModel>().loadTechnicianProfile(
        widget.user.uid,
      );
    });
  }

  Future<void> _logout() async {
    await context.read<AuthViewModel>().logoutUser();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.user.isTechnician) {
      return const Scaffold(
        body: Center(
          child: Text('This profile is only available to technician accounts.'),
        ),
      );
    }

    return Consumer<TechnicianViewModel>(
      builder: (context, technicianViewModel, _) {
        final technician = technicianViewModel.currentTechnicianProfile;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: _accountAvatar(),
                          title: Text(
                            widget.user.fullName.isEmpty
                                ? 'Name unavailable'
                                : widget.user.fullName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              widget.user.phone.isEmpty
                                  ? 'Phone unavailable'
                                  : widget.user.phone,
                              widget.user.email.isEmpty
                                  ? 'Email unavailable'
                                  : widget.user.email,
                            ].join('\n'),
                          ),
                          isThreeLine: true,
                        ),
                        if (technicianViewModel.isLoading)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: LinearProgressIndicator(),
                          )
                        else if (technicianViewModel.errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: Colors.red,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    technicianViewModel.errorMessage!,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Retry',
                                  onPressed: () => technicianViewModel
                                      .loadTechnicianProfile(widget.user.uid),
                                  icon: const Icon(Icons.refresh),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading(title: 'PROFESSIONAL PROFILE'),
                  const SizedBox(height: 8),
                  if (technician == null &&
                      !technicianViewModel.isLoading &&
                      technicianViewModel.errorMessage == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Professional details are not available yet.',
                        ),
                      ),
                    )
                  else if (technician != null) ...[
                    _profileTile(
                      'Verification',
                      technician.verificationSummary,
                      Icons.verified_user_outlined,
                    ),
                    _profileTile(
                      'Services',
                      technician.serviceIds.isEmpty
                          ? 'Services unavailable'
                          : technician.serviceIds
                                .map(
                                  (id) =>
                                      ServiceIdHelper.canonicalTradeNames[id] ??
                                      id,
                                )
                                .join(', '),
                      Icons.handyman_outlined,
                    ),
                    _profileTile(
                      'Experience',
                      technician.experienceSummary,
                      Icons.workspace_premium_outlined,
                    ),
                    _profileTile(
                      'Service coverage',
                      technician.hasValidServiceRadius
                          ? '${technician.serviceRadiusKm.toStringAsFixed(1)} km'
                          : 'Coverage not configured',
                      Icons.radar_rounded,
                    ),
                    if (technician.hasLocationData)
                      _profileTile(
                        'Service area',
                        technician.location,
                        Icons.location_on_outlined,
                      ),
                    _profileTile(
                      'Completed jobs',
                      technician.completedJobsSummary,
                      Icons.task_alt_outlined,
                    ),
                  ],
                  const SizedBox(height: 20),
                  const _SectionHeading(title: 'AVAILABILITY'),
                  const SizedBox(height: 8),
                  TechnicianAvailabilityCard(technicianId: widget.user.uid),
                  const SizedBox(height: 20),
                  const _SectionHeading(title: 'WORK & SERVICES'),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        _actionTile(
                          context,
                          icon: Icons.handyman_outlined,
                          title: 'Manage skills and services',
                          subtitle: 'Choose the work you accept',
                          onTap: () => _push(
                            context,
                            const ManageSkillsServicesScreen(),
                          ),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.access_time_rounded,
                          title: 'Working hours',
                          subtitle: 'Set your service schedule',
                          onTap: () =>
                              _push(context, const ManageWorkingHoursScreen()),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.location_on_outlined,
                          title: 'Service coverage',
                          subtitle: 'Set your service area and radius',
                          onTap: () => _push(
                            context,
                            SetServiceCoverageScreen(user: widget.user),
                          ),
                          last: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading(title: 'ACCOUNT'),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        _actionTile(
                          context,
                          icon: Icons.verified_user_outlined,
                          title: 'Verification status',
                          subtitle:
                              technician?.verificationSummary ??
                              'Status unavailable',
                          onTap: () => _push(
                            context,
                            TechnicianVerificationScreen(
                              technicianId: widget.user.uid,
                            ),
                          ),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.history_rounded,
                          title: 'Work history',
                          subtitle: 'Review completed and cancelled jobs',
                          onTap: () => _push(
                            context,
                            TechnicianWorkHistoryScreen(
                              technicianId: widget.user.uid,
                            ),
                          ),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Earnings',
                          subtitle: 'View recorded earnings',
                          onTap: () => _push(
                            context,
                            EarningsSummaryScreen(user: widget.user),
                          ),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.rate_review_outlined,
                          title: 'Customer reviews',
                          subtitle: 'View customer reviews and respond',
                          onTap: () => _push(
                            context,
                            const TechnicianReviewsScreen(),
                          ),
                        ),
                        _actionTile(
                          context,
                          icon: Icons.notifications_none_rounded,
                          title: 'Notifications',
                          subtitle: 'Review Fixio notifications',
                          onTap: () =>
                              _push(context, const NotificationCentreScreen()),
                          last: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading(title: 'HELP & SUPPORT'),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.support_agent_outlined),
                      title: const Text('Help center'),
                      subtitle: const Text(
                        'Support contact details are not available in the app.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Help center'),
                          content: const Text(
                            'Support contact details are not available in the app.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _logout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Log Out'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _accountAvatar() {
    final photoUrl = FirebaseAuth.instance.currentUser?.photoURL;
    return CircleAvatar(
      radius: 28,
      backgroundImage: photoUrl == null || photoUrl.isEmpty
          ? null
          : NetworkImage(photoUrl),
      child: photoUrl == null || photoUrl.isEmpty
          ? Text(
              widget.user.fullName.trim().isEmpty
                  ? '?'
                  : widget.user.fullName.trim()[0].toUpperCase(),
            )
          : null,
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  Widget _actionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool last = false,
  }) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
        if (!last) const Divider(height: 1, indent: 72, endIndent: 16),
      ],
    );
  }

  Widget _profileTile(String label, String value, IconData icon) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(value),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: Theme.of(context).textTheme.labelLarge?.copyWith(
      color: const Color(0xFF64748B),
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    ),
  );
}

class TechnicianProfileScreen extends StatefulWidget {
  const TechnicianProfileScreen({super.key, required this.technician});

  final TechnicianDirectoryProfile technician;

  @override
  State<TechnicianProfileScreen> createState() =>
      _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState extends State<TechnicianProfileScreen> {
  late final Future<UserModel?> _accountFuture;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _accountFuture = uid == null
        ? Future<UserModel?>.value()
        : context.read<AuthViewModel>().getUserProfile(uid);
  }

  String? get _bookingServiceName {
    for (final serviceId in widget.technician.serviceIds) {
      final name = ServiceIdHelper.canonicalTradeNames[serviceId];
      if (name != null) return name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final technician = widget.technician;
    final experienceYears = technician.experienceYears;
    final workType = technician.workType;
    final services = technician.serviceIds
        .map((id) => ServiceIdHelper.canonicalTradeNames[id] ?? id)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Technician Profile'),
        actions: [_buildFavouriteButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(
            radius: 42,
            child: Text(
              technician.name.isEmpty
                  ? '?'
                  : technician.name.substring(0, 1).toUpperCase(),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            technician.name.isEmpty ? 'Name unavailable' : technician.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Center(child: Chip(label: Text(technician.verificationSummary))),
          const SizedBox(height: 20),
          _ProfileDetail(
            label: 'Services',
            value: services.isEmpty ? 'Not provided' : services.join(', '),
          ),
          _ProfileDetail(
            label: 'Experience',
            value: experienceYears != null
                ? '$experienceYears years'
                : 'Experience unavailable',
          ),
          _ProfileDetail(
            label: 'Availability',
            value: technician.availabilitySummary,
          ),
          _ProfileDetail(
            label: 'Completed jobs',
            value: technician.completedJobsSummary,
          ),
          _ProfileDetail(label: 'Rating', value: technician.ratingSummary),
          if (workType?.trim().isNotEmpty == true)
            _ProfileDetail(label: 'Work arrangement', value: workType!),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TechnicianReviewsScreen()),
            ),
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('View customer reviews and responses'),
          ),
          const SizedBox(height: 24),
          if (_bookingServiceName != null)
            FutureBuilder<UserModel?>(
              future: _accountFuture,
              builder: (context, accountSnapshot) {
                if (!accountSnapshot.hasData ||
                    accountSnapshot.data?.isCustomer != true) {
                  return const SizedBox.shrink();
                }
                return FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateBookingScreen(
                        initialServiceName: _bookingServiceName,
                      ),
                    ),
                  ),
                  child: const Text('Book a service'),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildFavouriteButton() {
    final customerId = FirebaseAuth.instance.currentUser?.uid;
    if (customerId == null) return const SizedBox.shrink();
    return FutureBuilder<UserModel?>(
      future: _accountFuture,
      builder: (context, snapshot) {
        if (snapshot.data?.isCustomer != true) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<List<String>>(
          stream: context.read<FavouriteViewModel>().watchFavouriteIds(
            customerId,
          ),
          builder: (context, favouriteSnapshot) {
            final isFavourite =
                favouriteSnapshot.data?.contains(
                  widget.technician.technicianId,
                ) ??
                false;
            return IconButton(
              onPressed: favouriteSnapshot.hasError
                  ? null
                  : () => _toggleFavourite(customerId, isFavourite),
              tooltip: isFavourite ? 'Remove favourite' : 'Save favourite',
              icon: Icon(
                isFavourite ? Icons.favorite : Icons.favorite_border,
                color: isFavourite ? Colors.red : null,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _toggleFavourite(String customerId, bool isFavourite) async {
    final favouriteViewModel = context.read<FavouriteViewModel>();
    final success = await favouriteViewModel.toggleFavourite(
      customerId,
      widget.technician,
      isFavourite,
    );
    if (!mounted || success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          favouriteViewModel.errorMessage ?? 'Unable to update favourite.',
        ),
      ),
    );
  }
}

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value),
  );
}

class AssignedTechnicianProfileScreen extends StatefulWidget {
  const AssignedTechnicianProfileScreen({
    super.key,
    required this.technicianId,
    this.bookingId,
    this.emergencyRequestId,
  }) : assert((bookingId == null) != (emergencyRequestId == null));

  final String technicianId;
  final String? bookingId;
  final String? emergencyRequestId;

  @override
  State<AssignedTechnicianProfileScreen> createState() =>
      _AssignedTechnicianProfileScreenState();
}

class _AssignedTechnicianProfileScreenState
    extends State<AssignedTechnicianProfileScreen> {
  late Future<AssignedTechnicianProfile> _profileFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profileFuture = context
        .read<TechnicianRepository>()
        .getAssignedTechnicianProfile(
          technicianId: widget.technicianId,
          bookingId: widget.bookingId,
          emergencyRequestId: widget.emergencyRequestId,
        );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Technician Profile'),
      actions: [
        FutureBuilder<AssignedTechnicianProfile>(
          future: _profileFuture,
          builder: (context, snapshot) {
            final profile = snapshot.data;
            final customerId = FirebaseAuth.instance.currentUser?.uid;
            if (profile == null || customerId == null) {
              return const SizedBox.shrink();
            }
            final directoryProfile = _directoryProfile(profile);
            return StreamBuilder<List<String>>(
              stream: context.read<FavouriteViewModel>().watchFavouriteIds(
                customerId,
              ),
              builder: (context, favouriteSnapshot) {
                final isFavourite =
                    favouriteSnapshot.data?.contains(widget.technicianId) ??
                    false;
                return IconButton(
                  tooltip: isFavourite
                      ? 'Remove saved technician'
                      : 'Save technician',
                  onPressed: favouriteSnapshot.hasError
                      ? null
                      : () => _toggleFavourite(
                          customerId,
                          directoryProfile,
                          isFavourite,
                        ),
                  icon: Icon(
                    isFavourite ? Icons.favorite : Icons.favorite_border,
                    color: isFavourite ? Colors.red : null,
                  ),
                );
              },
            );
          },
        ),
      ],
    ),
    body: FutureBuilder<AssignedTechnicianProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_off_outlined, size: 44),
                  const SizedBox(height: 12),
                  const Text(
                    'Technician details are unavailable for this booking.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      _profileFuture = context
                          .read<TechnicianRepository>()
                          .getAssignedTechnicianProfile(
                            technicianId: widget.technicianId,
                            bookingId: widget.bookingId,
                            emergencyRequestId: widget.emergencyRequestId,
                          );
                    }),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }

        final profile = snapshot.data!;
        final serviceNames = profile.serviceIds
            .map((id) => ServiceIdHelper.canonicalTradeNames[id] ?? id)
            .join(', ');
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            CircleAvatar(
              radius: 42,
              child: Text(
                profile.name.isEmpty
                    ? '?'
                    : profile.name.substring(0, 1).toUpperCase(),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              profile.name.isEmpty ? 'Technician' : profile.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Center(
              child: Chip(
                label: Text(
                  profile.isVerified
                      ? 'Verified technician'
                      : 'Verification unavailable',
                ),
              ),
            ),
            const SizedBox(height: 20),
            _ProfileDetail(
              label: 'Services',
              value: serviceNames.isEmpty ? 'Not provided' : serviceNames,
            ),
            _ProfileDetail(
              label: 'Experience',
              value: profile.experienceYears == null
                  ? 'Not provided'
                  : '${profile.experienceYears} years',
            ),
            _ProfileDetail(
              label: 'Rating',
              value: profile.rating == null
                  ? 'Not available'
                  : '${profile.rating!.toStringAsFixed(1)}'
                        '${profile.reviewCount == null ? '' : ' (${profile.reviewCount} reviews)'}',
            ),
            _ProfileDetail(
              label: 'Completed jobs',
              value: profile.completedJobs?.toString() ?? 'Not provided',
            ),
            if (profile.workType?.trim().isNotEmpty == true)
              _ProfileDetail(
                label: 'Work arrangement',
                value: profile.workType!,
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: profile.phone == null || profile.phone!.trim().isEmpty
                  ? null
                  : () => _callTechnician(profile.phone!),
              icon: const Icon(Icons.call_outlined),
              label: Text(
                profile.phone == null || profile.phone!.trim().isEmpty
                    ? 'Phone number unavailable'
                    : 'Call technician',
              ),
            ),
          ],
        );
      },
    ),
  );

  TechnicianDirectoryProfile _directoryProfile(
    AssignedTechnicianProfile profile,
  ) => TechnicianDirectoryProfile(
    technicianId: profile.technicianId,
    name: profile.name,
    serviceIds: profile.serviceIds,
    workType: profile.workType,
    verificationStatus: profile.verificationStatus,
    isAvailable: profile.isAvailable,
    rating: profile.rating,
    reviewCount: profile.reviewCount,
    experienceYears: profile.experienceYears,
    completedJobs: profile.completedJobs,
    distanceKm: null,
  );

  Future<void> _toggleFavourite(
    String customerId,
    TechnicianDirectoryProfile profile,
    bool isFavourite,
  ) async {
    final viewModel = context.read<FavouriteViewModel>();
    final success = await viewModel.toggleFavourite(
      customerId,
      profile,
      isFavourite,
    );
    if (!mounted || success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(viewModel.errorMessage ?? 'Unable to save technician.'),
      ),
    );
  }

  Future<void> _callTechnician(String phone) async {
    final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the phone dialer.')),
      );
    }
  }
}
