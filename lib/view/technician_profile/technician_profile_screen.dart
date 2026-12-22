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
    return Consumer<TechnicianViewModel>(
      builder: (context, technicianViewModel, _) {
        final technician = technicianViewModel.currentTechnicianProfile;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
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
                          widget.user.fullName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.user.email,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.user.phone,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (technicianViewModel.isLoading)
                    const Center(child: CircularProgressIndicator())
                  else if (technicianViewModel.errorMessage != null)
                    Text(technicianViewModel.errorMessage!)
                  else if (technician == null)
                    const Text('Professional technician profile unavailable.')
                  else ...[
                    _profileTile(
                      'Work type',
                      technician.workType.trim().isEmpty
                          ? 'Work type unavailable'
                          : technician.workType,
                    ),
                    if (technician.hasLocationData)
                      _profileTile('Location', technician.location),
                    _profileTile('Experience', technician.experienceSummary),
                    _profileTile(
                      'Verification',
                      technician.verificationSummary,
                    ),
                    _profileTile(
                      'Availability',
                      technician.availabilitySummary,
                    ),
                    _profileTile(
                      'Services',
                      technician.serviceIds.isEmpty
                          ? 'Services unavailable'
                          : technician.serviceIds.join(', '),
                    ),
                    if (technician.hasValidServiceRadius)
                      _profileTile(
                        'Service coverage',
                        '${technician.serviceRadiusKm.toStringAsFixed(1)} km',
                      ),
                  ],
                  const SizedBox(height: 24),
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

  Widget _profileTile(String label, String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class TechnicianProfileScreen extends StatefulWidget {
  const TechnicianProfileScreen({super.key, required this.technician});

  final TechnicianDirectoryProfile technician;

  @override
  State<TechnicianProfileScreen> createState() =>
      _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState extends State<TechnicianProfileScreen> {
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
          const Text(
            'Rates and written reviews are not available in the technician profile data.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 24),
          if (_bookingServiceName != null)
            FilledButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CreateBookingScreen(
                    initialServiceName: _bookingServiceName,
                  ),
                ),
              ),
              child: const Text('Book a service'),
            ),
        ],
      ),
    );
  }

  Widget _buildFavouriteButton() {
    final customerId = FirebaseAuth.instance.currentUser?.uid;
    if (customerId == null) {
      return const IconButton(
        onPressed: null,
        icon: Icon(Icons.favorite_border),
        tooltip: 'Log in to save technicians',
      );
    }

    final favouriteViewModel = context.read<FavouriteViewModel>();
    return StreamBuilder<List<String>>(
      stream: favouriteViewModel.watchFavouriteIds(customerId),
      builder: (context, snapshot) {
        final isFavourite =
            snapshot.data?.contains(widget.technician.technicianId) ?? false;
        return IconButton(
          onPressed: snapshot.hasError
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
    required this.bookingId,
  });

  final String technicianId;
  final String bookingId;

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
