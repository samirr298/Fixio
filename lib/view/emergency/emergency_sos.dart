import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:galli_maps_package/galli_maps_package.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../constants/app_config.dart';
import '../../model/emergency_request_model.dart';
import '../../model/technician_directory_profile.dart';
import '../../repository/technician_repository.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';
import '../../utils/emergency_category_mapper.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../technician_profile/technician_profile_screen.dart';
import 'emergency_eta_estimate.dart';

typedef EmergencyLocationPicker = Future<GalliPickedLocation?> Function(
  BuildContext context,
  LatLng? initialCoordinates,
);

class EmergencySosScreen extends StatefulWidget {
  final LocationService? locationService;
  final EmergencyLocationPicker? locationPicker;

  const EmergencySosScreen({
    super.key,
    this.locationService,
    this.locationPicker,
  });

  @override
  State<EmergencySosScreen> createState() => _EmergencySosScreenState();
}

class _EmergencyStatusPill extends StatelessWidget {
  const _EmergencyStatusPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.fiber_manual_record, color: Colors.red, size: 10),
          SizedBox(width: 4),
          Flexible(
            child: Text(
              '24/7 Rapid Response',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NearbyTechniciansPanel extends StatelessWidget {
  const _NearbyTechniciansPanel({
    required this.technicians,
    required this.customerLatitude,
    required this.customerLongitude,
    required this.errorMessage,
  });

  final List<TechnicianDirectoryProfile> technicians;
  final double customerLatitude;
  final double customerLongitude;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    if (errorMessage != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(errorMessage!),
        ),
      );
    }
    if (technicians.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.person_search_outlined),
          title: Text('No eligible technicians nearby'),
          subtitle: Text(
            'No verified, available technician currently meets this service and coverage area.',
          ),
        ),
      );
    }

    final mapIsReady =
        AppConfig.galliMapsAccessToken.trim().isNotEmpty &&
        GalliMaps.isInitialized;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mapIsReady)
          FilledButton.icon(
            onPressed: () => GalliLocationView.open(
              context,
              useGalliBrand: false,
              locations: [
                GalliMapLocation(
                  latitude: customerLatitude,
                  longitude: customerLongitude,
                  name: 'Emergency location',
                ),
                for (final technician in technicians)
                  GalliMapLocation(
                    latitude: technician.latitude!,
                    longitude: technician.longitude!,
                    name: technician.name.isEmpty
                        ? 'Available technician'
                        : technician.name,
                    address: _serviceLabel(technician),
                  ),
              ],
            ),
            icon: const Icon(Icons.map_outlined),
            label: const Text('View eligible technicians on map'),
          )
        else
          const Card(
            child: ListTile(
              leading: Icon(Icons.map_outlined),
              title: Text('Map is not configured'),
              subtitle: Text(
                'Set GALLI_MAPS_ACCESS_TOKEN to display technician markers.',
              ),
            ),
          ),
        for (final technician in technicians)
          Card(
            child: ListTile(
              leading: const Icon(Icons.handyman_outlined),
              title: Text(
                technician.name.isEmpty
                    ? 'Available technician'
                    : technician.name,
              ),
              subtitle: Text(_serviceLabel(technician)),
              trailing: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TechnicianProfileScreen(technician: technician),
                  ),
                ),
                child: const Text('Profile'),
              ),
            ),
          ),
      ],
    );
  }

  String _serviceLabel(TechnicianDirectoryProfile technician) {
    if (technician.workType?.trim().isNotEmpty == true) {
      return technician.workType!;
    }
    return technician.serviceIds
        .map((service) => service.replaceAll('_', ' '))
        .join(', ');
  }
}

class _EmergencySosScreenState extends State<EmergencySosScreen> {
  int _selectedSituationIndex = 0; // 0 for Burst Pipe / Flooding by default
  final TextEditingController _audioNoteController = TextEditingController();
  bool _isSubmitting = false;
  bool _isSharingLocation = false;
  double? _sharedLatitude;
  double? _sharedLongitude;
  String? _sharedAddress;
  String? _locationError;
  bool _isLoadingNearbyTechnicians = false;
  bool _hasLoadedNearbyTechnicians = false;
  String? _nearbyTechniciansError;
  List<TechnicianDirectoryProfile> _nearbyTechnicians = const [];

  final List<Map<String, dynamic>> _situations = [
    {
      'title': 'Burst Pipe / Flooding',
      'subtitle': 'Plumbing shutdown & extraction',
      'icon': Icons.water_drop_outlined,
    },
    {
      'title': 'Gas Leak / Odor',
      'subtitle': 'Valve seal & safety audit',
      'icon': Icons.air,
    },
    {
      'title': 'Electrical Spark / Blackout',
      'subtitle': 'Main breaker & short fuse',
      'icon': Icons.flash_on,
    },
    {
      'title': 'Locked Out / Security',
      'subtitle': 'Rapid bypass & deadbolt fix',
      'icon': Icons.lock_clock_outlined,
    },
  ];

  @override
  void dispose() {
    _audioNoteController.dispose();
    super.dispose();
  }

  Future<void> _shareEmergencyLocation() async {
    if (_isSharingLocation || _isSubmitting) return;

    setState(() {
      _isSharingLocation = true;
      _sharedLatitude = null;
      _sharedLongitude = null;
      _locationError = null;
    });

    try {
      final position = await (widget.locationService ?? LocationService())
          .getCurrentLocation();
      if (!mounted) return;

      if (!LocationService.hasValidCoordinates(
        position.latitude,
        position.longitude,
      )) {
        throw StateError('Your device did not provide a valid location.');
      }

      setState(() {
        _sharedLatitude = position.latitude;
        _sharedLongitude = position.longitude;
        _sharedAddress =
            'GPS Lat: ${position.latitude.toStringAsFixed(5)}, '
            'Lng: ${position.longitude.toStringAsFixed(5)}';
        _hasLoadedNearbyTechnicians = false;
        _nearbyTechnicians = const [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = e.toString().replaceFirst(
          RegExp(r'^(Exception|Bad state):\s*'),
          '',
        );
      });
    } finally {
      if (mounted) setState(() => _isSharingLocation = false);
    }
  }

  Future<void> _chooseEmergencyLocation() async {
    if (_isSharingLocation || _isSubmitting) return;
    setState(() {
      _isSharingLocation = true;
      _locationError = null;
    });

    try {
      var initialCoordinates =
          _sharedLatitude != null && _sharedLongitude != null
          ? LatLng(_sharedLatitude!, _sharedLongitude!)
          : null;
      if (initialCoordinates == null) {
        try {
          final position = await (widget.locationService ?? LocationService())
              .getCurrentLocation();
          if (LocationService.hasValidCoordinates(
            position.latitude,
            position.longitude,
          )) {
            initialCoordinates = LatLng(position.latitude, position.longitude);
          }
        } catch (error) {
          if (mounted) {
            setState(() {
              _locationError = error.toString().replaceFirst(
                RegExp(r'^(Exception|Bad state):\s*'),
                '',
              );
            });
          }
        }
      }

      if (!mounted) return;
      final picked = widget.locationPicker != null
          ? await widget.locationPicker!(context, initialCoordinates)
          : await GalliLocationPicker.pickLocation(
              context,
              initialCoordinates: initialCoordinates,
              useGalliBrand: false,
            );
      if (!mounted || picked == null) return;
      if (!LocationService.hasValidCoordinates(
        picked.latitude,
        picked.longitude,
      )) {
        throw StateError('The map returned an invalid location.');
      }

      final address = [picked.address?.trim(), picked.name?.trim()]
          .whereType<String>()
          .firstWhere(
            (value) => value.isNotEmpty,
            orElse: () =>
                'GPS Lat: ${picked.latitude.toStringAsFixed(5)}, '
                'Lng: ${picked.longitude.toStringAsFixed(5)}',
          );
      if (mounted) setState(() => _isSharingLocation = false);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm emergency location'),
          content: Text(
            '$address\n\n'
            '${picked.latitude.toStringAsFixed(5)}, '
            '${picked.longitude.toStringAsFixed(5)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep current location'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Use this location'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() {
        _sharedLatitude = picked.latitude;
        _sharedLongitude = picked.longitude;
        _sharedAddress = address;
        _hasLoadedNearbyTechnicians = false;
        _nearbyTechnicians = const [];
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.toString().replaceFirst(
          RegExp(r'^(Exception|Bad state):\s*'),
          '',
        );
      });
    } finally {
      if (mounted) setState(() => _isSharingLocation = false);
    }
  }

  Future<void> _loadNearbyTechnicians() async {
    final latitude = _sharedLatitude;
    final longitude = _sharedLongitude;
    final serviceId = EmergencyCategoryMapper.mapCategoryToServiceId(
      _situations[_selectedSituationIndex]['title'] as String,
    );
    if (latitude == null || longitude == null) return;
    if (serviceId == null) {
      setState(() {
        _hasLoadedNearbyTechnicians = true;
        _nearbyTechnicians = const [];
        _nearbyTechniciansError =
            'Nearby search is not available for this emergency category.';
      });
      return;
    }

    setState(() {
      _isLoadingNearbyTechnicians = true;
      _nearbyTechniciansError = null;
    });
    try {
      final page = await context
          .read<TechnicianRepository>()
          .discoverTechnicians(
            serviceId: serviceId,
            latitude: latitude,
            longitude: longitude,
          );
      if (!mounted) return;
      setState(() {
        _nearbyTechnicians = page.technicians
            .where(
              (technician) =>
                  technician.latitude != null &&
                  technician.longitude != null &&
                  LocationService.hasValidCoordinates(
                    technician.latitude!,
                    technician.longitude!,
                  ),
            )
            .toList(growable: false);
        _hasLoadedNearbyTechnicians = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _nearbyTechniciansError = 'Unable to load nearby technicians. Check your connection and try again.';
      });
      debugPrint('LOAD NEARBY EMERGENCY TECHNICIANS ERROR: $error');
    } finally {
      if (mounted) setState(() => _isLoadingNearbyTechnicians = false);
    }
  }

  // Create the customer SOS request (US-14).
  Future<void> _handleSubmitSOS() async {
    if (_isSubmitting) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in as a customer to submit emergency SOS.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final description = _audioNoteController.text.trim();
    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Describe the emergency before submitting.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_selectedSituationIndex < 0 ||
        _selectedSituationIndex >= _situations.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select an emergency category.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final latitude = _sharedLatitude;
    final longitude = _sharedLongitude;
    if (latitude == null ||
        longitude == null ||
        !LocationService.hasValidCoordinates(latitude, longitude)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Share a valid emergency location before submitting.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final selectedCategory =
        _situations[_selectedSituationIndex]['title'] as String;
    setState(() => _isSubmitting = true);

    try {
      // Fetch required customer profile fields.
      final userProfile = await FirestoreService().getUserData(
        uid: currentUser.uid,
      );

      if (!mounted) return;
      if (userProfile == null ||
          userProfile.fullName.trim().isEmpty ||
          userProfile.phone.trim().isEmpty) {
        throw StateError(
          'Add your name and phone number to your customer profile before submitting an SOS.',
        );
      }

      final emergencyViewModel = Provider.of<EmergencyViewModel>(
        context,
        listen: false,
      );
      final quote = await emergencyViewModel.quoteEmergencyPrice(
        category: selectedCategory,
        latitude: latitude,
        longitude: longitude,
      );
      if (!mounted) return;

      final quoteError = emergencyViewModel.errorMessage;
      final minimumPaisa = quote?['minimumPaisa'];
      final maximumPaisa = quote?['maximumPaisa'];
      final pricingQuoteId = quote?['quoteId'] is String
          ? quote!['quoteId'] as String
          : null;
      final hasEstimate =
          quote?['status'] == 'available' &&
          minimumPaisa is num &&
          maximumPaisa is num &&
          pricingQuoteId != null &&
          pricingQuoteId.isNotEmpty;
      final estimateText = hasEstimate
          ? minimumPaisa == maximumPaisa
                ? 'Estimated service price: NPR ${(minimumPaisa / 100).toStringAsFixed(2)}'
                : 'Estimated service price: NPR ${(minimumPaisa / 100).toStringAsFixed(2)} - ${(maximumPaisa / 100).toStringAsFixed(2)}'
          : quoteError != null
          ? 'Could not load the price estimate: $quoteError. You can still submit the SOS and review the assigned technician’s estimate when one is found.'
          : quote?['status'] == 'no_eligible_technician'
          ? 'No eligible technician is available for an estimate right now. You can still submit the SOS and review the assigned technician’s estimate when one is found.'
          : 'A price estimate is unavailable right now. You can still submit the SOS and review the assigned technician’s estimate when one is found.';
      final componentData = quote?['componentBreakdown'];
      final components = componentData is List
          ? componentData.whereType<Map>().toList(growable: false)
          : const <Map>[];
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Review emergency estimate'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(estimateText),
                  if (hasEstimate && components.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (final component in components)
                      if (component['label'] is String &&
                          component['minimumPaisa'] is num &&
                          component['maximumPaisa'] is num)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(component['label'] as String),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'NPR ${((component['minimumPaisa'] as num) / 100).toStringAsFixed(2)}'
                                '${component['minimumPaisa'] == component['maximumPaisa'] ? '' : ' - ${((component['maximumPaisa'] as num) / 100).toStringAsFixed(2)}'}',
                              ),
                            ],
                          ),
                        ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Travel uses approximate straight-line distance. The estimate may change if technician availability or job details change. Any additional charges require your approval.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Submit SOS'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      // Create the customer-owned emergency request (US-14).
      final requestId = FirebaseFirestore.instance
          .collection('emergency_requests')
          .doc()
          .id;

      final emergencyRequest = EmergencyRequestModel(
        id: requestId,
        customerId: currentUser.uid,
        customerName: userProfile.fullName.trim(),
        customerPhone: userProfile.phone.trim(),
        category: selectedCategory,
        description: description,
        latitude: latitude,
        longitude: longitude,
        address:
            _sharedAddress ??
            'GPS Lat: ${latitude.toStringAsFixed(5)}, '
                'Lng: ${longitude.toStringAsFixed(5)}',
        status: 'pending',
        pricingQuoteId: hasEstimate ? pricingQuoteId : null,
      );

      final savedId = await emergencyViewModel.createEmergencyRequest(
        emergencyRequest,
      );

      if (!mounted) return;

      if (savedId != null) {
        final dispatchError = emergencyViewModel.errorMessage;
        if (dispatchError != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(dispatchError),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EmergencyEtaEstimateScreen(requestId: savedId),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Emergency SOS request submitted.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );

        // Continue with the same request ID through the emergency updates.
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                EmergencyEtaEstimateScreen(requestId: savedId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              emergencyViewModel.errorMessage ??
                  'Failed to submit SOS request.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to submit SOS: ${e.toString().replaceAll("Exception: ", "")}',
          ),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Emergency SOS',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              'Screen 16 • Priority Triage',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Select Urgent Situation Header
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: const [
                Text(
                  'Select Urgent Situation',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                _EmergencyStatusPill(),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Tap closest emergency to route the right licensed technician.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 14),

            // Grid of 4 situations
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final tileHeight = (170 * textScale).clamp(150.0, 240.0);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: constraints.maxWidth < 360 ? 300 : 220,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: tileHeight,
                  ),
                  itemCount: _situations.length,
                  itemBuilder: (context, index) {
                    final isSelected = _selectedSituationIndex == index;
                    final situation = _situations[index];
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedSituationIndex = index;
                          _hasLoadedNearbyTechnicians = false;
                          _nearbyTechnicians = const [];
                          _nearbyTechniciansError = null;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? Colors.blue
                                : Colors.grey.shade200,
                            width: isSelected ? 2 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    situation['icon'],
                                    color: Colors.blue,
                                    size: 22,
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check_circle,
                                    color: Colors.blue,
                                    size: 20,
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  situation['title'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  situation['subtitle'],
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 20),

            // Current GPS Pinpoint Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 254),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.near_me_outlined,
                              color: Colors.blue,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'CURRENT GPS PINPOINT',
                                style: TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _isSharingLocation || _isSubmitting
                            ? null
                            : _shareEmergencyLocation,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(50, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: _isSharingLocation
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location, size: 15),
                        label: Text(
                          _sharedLatitude == null ? 'Share location' : 'Update',
                        ),
                      ),
                      TextButton.icon(
                        onPressed:
                            _isSharingLocation ||
                                _isSubmitting ||
                                (widget.locationPicker == null &&
                                    AppConfig.galliMapsAccessToken
                                        .trim()
                                        .isEmpty)
                            ? null
                            : _chooseEmergencyLocation,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(50, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.map_outlined, size: 15),
                        label: const Text('Choose on map'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _sharedLatitude == null
                              ? Icons.location_searching
                              : Icons.location_on,
                          color: Colors.blue,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _sharedLatitude == null ||
                                      _sharedLongitude == null
                                  ? 'Location not shared'
                                  : '${_sharedLatitude!.toStringAsFixed(5)}, ${_sharedLongitude!.toStringAsFixed(5)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _sharedLatitude == null
                                  ? 'Share your current location to include it in your SOS request.'
                                  : 'Location is ready to include with your SOS request.',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                            if (_sharedAddress != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _sharedAddress!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            if (_locationError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _locationError!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_sharedLatitude != null && _sharedLongitude != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isLoadingNearbyTechnicians
                    ? null
                    : _loadNearbyTechnicians,
                icon: _isLoadingNearbyTechnicians
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.people_alt_outlined),
                label: const Text('Find nearby eligible technicians'),
              ),
              if (_hasLoadedNearbyTechnicians ||
                  _nearbyTechniciansError != null)
                _NearbyTechniciansPanel(
                  technicians: _nearbyTechnicians,
                  customerLatitude: _sharedLatitude!,
                  customerLongitude: _sharedLongitude!,
                  errorMessage: _nearbyTechniciansError,
                ),
            ],
            const SizedBox(height: 16),

            // Required emergency details
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: const [
                      Text(
                        'Emergency details *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '5-sec memo',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _audioNoteController,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            hintText: 'Describe what happened and any hazards',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                            ),
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.mic,
                          color: Colors.blue,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Assurance Info Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.15)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified, color: Colors.blue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Your SOS will be saved as a pending request.',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Submitting this request does not assign a technician or confirm an arrival time.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isSubmitting || _isSharingLocation
                      ? null
                      : _handleSubmitSOS,
                  icon: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.bolt, size: 20),
                  label: Text(
                    _isSubmitting ? 'Submitting SOS...' : 'Submit SOS Request',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Need immediate life-safety assistance?  ',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  GestureDetector(
                    onTap: () {},
                    child: const Text(
                      'Call 112 / Emergency Services',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
