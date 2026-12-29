import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../model/user_model.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';

class SetServiceCoverageScreen extends StatefulWidget {
  final UserModel? user;
  final bool isAuthorised;

  const SetServiceCoverageScreen({
    super.key,
    this.user,
    this.isAuthorised = true,
  });

  @override
  State<SetServiceCoverageScreen> createState() =>
      _SetServiceCoverageScreenState();
}

class _SetServiceCoverageScreenState extends State<SetServiceCoverageScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _latController = TextEditingController();
  final TextEditingController _lngController = TextEditingController();

  double _serviceRadiusKm = 10.0;
  bool _hasConfiguredServiceRadius = false;
  bool _isGettingGps = false;
  String? _validationError;
  String? _successMessage;

  // Preset Locations for quick selection
  final List<Map<String, dynamic>> _presetLocations = [
    {'name': 'Kathmandu Valley', 'lat': 27.7172, 'lng': 85.3240},
    {'name': 'Patan / Lalitpur', 'lat': 27.6674, 'lng': 85.3226},
    {'name': 'Bhaktapur City', 'lat': 27.6710, 'lng': 85.4298},
    {'name': 'Pokhara Central', 'lat': 28.2096, 'lng': 83.9856},
    {'name': 'Chitwan / Bharatpur', 'lat': 27.6833, 'lng': 84.4333},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadExistingCoverage();
    });
  }

  @override
  void dispose() {
    _locationController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  // Get current authenticated UID safely
  String? get _currentUid {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser != null && authUser.uid.isNotEmpty) {
      return authUser.uid;
    }
    if (widget.user != null && widget.user!.uid.isNotEmpty) {
      return widget.user!.uid;
    }
    final authVm = context.read<AuthViewModel>();
    return authVm.currentUser?.uid;
  }

  // Retrieve existing coverage from Firestore via ViewModel
  Future<void> _loadExistingCoverage() async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      _setFormValues(location: '', lat: null, lng: null, radius: null);
      return;
    }

    final techVm = context.read<TechnicianViewModel>();
    await techVm.loadTechnicianProfile(uid);

    final profile = techVm.currentTechnicianProfile;
    if (profile != null) {
      _setFormValues(
        location: profile.location,
        lat: profile.hasValidCoordinates ? profile.latitude : null,
        lng: profile.hasValidCoordinates ? profile.longitude : null,
        radius: profile.hasValidServiceRadius ? profile.serviceRadiusKm : null,
      );
    } else {
      _setFormValues(location: '', lat: null, lng: null, radius: null);
    }
  }

  void _setFormValues({
    required String location,
    required double? lat,
    required double? lng,
    required double? radius,
  }) {
    if (!mounted) return;
    setState(() {
      _locationController.text = location;
      _latController.text = lat?.toStringAsFixed(4) ?? '';
      _lngController.text = lng?.toStringAsFixed(4) ?? '';
      _hasConfiguredServiceRadius = radius != null;
      _serviceRadiusKm = radius?.clamp(1.0, 100.0) ?? 10.0;
    });
  }

  // Acquire current device GPS location using Geolocator
  Future<void> _getCurrentGpsLocation() async {
    setState(() {
      _isGettingGps = true;
      _validationError = null;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception(
          'Location services are disabled on your device. Please enable GPS.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permission was denied.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Location permissions are permanently denied. Please enable location permissions in app settings.',
        );
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      setState(() {
        _latController.text = position.latitude.toStringAsFixed(4);
        _lngController.text = position.longitude.toStringAsFixed(4);
        _validationError = null;
        if (_locationController.text.trim().isEmpty ||
            _locationController.text == 'Kathmandu Valley') {
          _locationController.text =
              'Current GPS Location (${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)})';
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Acquired device GPS location successfully!'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validationError = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGettingGps = false;
        });
      }
    }
  }

  // Validate fields before save
  bool _validateForm() {
    setState(() {
      _validationError = null;
      _successMessage = null;
    });

    final locationText = _locationController.text.trim();
    if (locationText.isEmpty) {
      setState(() {
        _validationError = 'Please enter your primary service base location.';
      });
      return false;
    }

    final latVal = double.tryParse(_latController.text.trim());
    if (latVal == null || !latVal.isFinite || latVal < -90.0 || latVal > 90.0) {
      setState(() {
        _validationError =
            'Latitude must be a valid coordinate between -90 and +90 degrees.';
      });
      return false;
    }

    final lngVal = double.tryParse(_lngController.text.trim());
    if (lngVal == null ||
        !lngVal.isFinite ||
        lngVal < -180.0 ||
        lngVal > 180.0) {
      setState(() {
        _validationError = 'Longitude must be a valid coordinate between -180 and +180 degrees.';
      });
      return false;
    }

    if (!_hasConfiguredServiceRadius ||
        !_serviceRadiusKm.isFinite ||
        _serviceRadiusKm < 1.0 ||
        _serviceRadiusKm > 100.0) {
      setState(() {
        _validationError =
            'Choose a service coverage radius between 1 km and 100 km.';
      });
      return false;
    }

    return true;
  }

  // Save Service Coverage to Firestore via ViewModel
  Future<void> _handleSaveCoverage() async {
    if (!_validateForm()) return;

    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      setState(() {
        _validationError = 'Unauthenticated session. Please log in as a technician to update coverage.';
      });
      return;
    }

    final lat = double.parse(_latController.text.trim());
    final lng = double.parse(_lngController.text.trim());
    final location = _locationController.text.trim();

    final techVm = context.read<TechnicianViewModel>();
    final success = await techVm.updateServiceCoverage(
      uid: uid,
      latitude: lat,
      longitude: lng,
      location: location,
      serviceRadiusKm: _serviceRadiusKm,
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _successMessage =
            'Service coverage updated successfully in Firestore! You will now receive job requests within ${_serviceRadiusKm.toStringAsFixed(1)} km of $location.';
      });

      _showSuccessDialog();
    } else {
      setState(() {
        _validationError =
            techVm.errorMessage ??
            'Failed to update service coverage. Please try again.';
      });
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF16A34A),
              size: 28,
            ),
            SizedBox(width: 10),
            Text('Coverage Saved'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your service coverage settings have been confirmed and saved to your professional profile.',
              style: TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  _dialogDetailRow('Base Hub', _locationController.text.trim()),
                  const Divider(height: 16),
                  _dialogDetailRow(
                    'Coordinates',
                    '${_latController.text.trim()}, ${_lngController.text.trim()}',
                  ),
                  const Divider(height: 16),
                  _dialogDetailRow(
                    'Travel Radius',
                    '${_serviceRadiusKm.toStringAsFixed(1)} km',
                    textColor: const Color(0xFF0066FF),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _dialogDetailRow(String label, String value, {Color? textColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: textColor ?? const Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TechnicianViewModel>(
      builder: (context, techVm, _) {
        final isSaving = techVm.isSavingProfile;

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF0F172A),
              ),
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
            ),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set Service Coverage',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  'Manage travel radius and service hub',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
              ],
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 16),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.radar_rounded,
                      color: Color(0xFF0066FF),
                      size: 12,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'PRO COVERAGE',
                      style: TextStyle(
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
          body: techVm.isLoading
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text(
                        'Retrieving technician coverage from Firestore...',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Validation or Error Banner
                        if (_validationError != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFCA5A5),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Color(0xFFDC2626),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _validationError!,
                                    style: const TextStyle(
                                      color: Color(0xFFB91C1C),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Success Feedback Banner
                        if (_successMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF86EFAC),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline_rounded,
                                  color: Color(0xFF16A34A),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _successMessage!,
                                    style: const TextStyle(
                                      color: Color(0xFF15803D),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Section 1: Travel Radius Slider & Visual Indicator
                        Container(
                          padding: const EdgeInsets.all(18),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Coverage Radius',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFBFDBFE),
                                      ),
                                    ),
                                    child: Text(
                                      '${_serviceRadiusKm.toStringAsFixed(1)} km',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0066FF),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Job requests within this radius will be assigned to your queue.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Interactive Slider
                              SliderTheme(
                                data: SliderThemeData(
                                  activeTrackColor: const Color(0xFF0066FF),
                                  inactiveTrackColor: const Color(0xFFE2E8F0),
                                  thumbColor: const Color(0xFF0066FF),
                                  overlayColor: const Color(0xFF0066FF)
                                      .withValues(alpha: 0.1),
                                  valueIndicatorShape:
                                      const PaddleSliderValueIndicatorShape(),
                                  valueIndicatorColor: const Color(0xFF0066FF),
                                ),
                                child: Slider(
                                  value: _serviceRadiusKm,
                                  min: 1.0,
                                  max: 100.0,
                                  divisions: 99,
                                  label:
                                      '${_serviceRadiusKm.toStringAsFixed(0)} km',
                                  onChanged: (val) {
                                    setState(() {
                                      _serviceRadiusKm = val;
                                      _hasConfiguredServiceRadius = true;
                                      _validationError = null;
                                    });
                                  },
                                ),
                              ),

                              // Preset Chips
                              Row(
                                children: [5.0, 10.0, 25.0, 50.0].map((radius) {
                                  final isSelected =
                                      (_serviceRadiusKm - radius).abs() < 0.5;

                                  return Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _serviceRadiusKm = radius;
                                          _hasConfiguredServiceRadius = true;
                                          _validationError = null;
                                        });
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 6),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFF0066FF)
                                              : const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          '${radius.toInt()} km',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: isSelected
                                                ? Colors.white
                                                : const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Section 2: Primary Location Address Input
                        const Text(
                          'Primary Service Base Location',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _locationController,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF0F172A),
                          ),
                          onChanged: (_) {
                            if (_validationError != null) {
                              setState(() => _validationError = null);
                            }
                          },
                          decoration: InputDecoration(
                            hintText: 'e.g. 124 Durbar Marg, Kathmandu',
                            prefixIcon: const Icon(
                              Icons.location_on_outlined,
                              color: Color(0xFF0066FF),
                              size: 20,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.all(14),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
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

                        const SizedBox(height: 14),

                        // GPS Location Button & Presets
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isGettingGps
                                    ? null
                                    : _getCurrentGpsLocation,
                                icon: _isGettingGps
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.my_location_rounded,
                                        size: 16,
                                      ),
                                label: Text(
                                  _isGettingGps
                                      ? 'Getting GPS...'
                                      : 'Use Device GPS',
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0066FF),
                                  side: const BorderSide(
                                    color: Color(0xFFBFDBFE),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // Preset Cities Selector Chips
                        const Text(
                          'Quick Preset Base Cities:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _presetLocations.map((preset) {
                            return GestureDetector(
                              onTap: () {
                                _setFormValues(
                                  location: preset['name'],
                                  lat: preset['lat'],
                                  lng: preset['lng'],
                                  radius: _hasConfiguredServiceRadius
                                      ? _serviceRadiusKm
                                      : null,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Text(
                                  preset['name'],
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 20),

                        // Section 3: Latitude & Longitude Coordinates
                        const Text(
                          'Coordinates (Latitude & Longitude)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _latController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF0F172A),
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Latitude',
                                  hintText: '27.7172',
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.all(12),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF0066FF),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _lngController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF0F172A),
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Longitude',
                                  hintText: '85.3240',
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.all(12),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF0066FF),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // Section 4: Google Maps Notice & Fallback Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                color: Color(0xFF0066FF),
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Google Maps Setup Notice: Native interactive map tiles require configuring a Google Cloud API Key & location permissions. The fallback controls above (GPS auto-locate, city presets, and manual coordinates) are fully functional and persist directly to your Firestore technicians/{uid} document.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF1E40AF),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Save Coverage Button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: isSaving ? null : _handleSaveCoverage,
                            icon: isSaving
                                ? const SizedBox.shrink()
                                : const Icon(
                                    Icons.save_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                            label: isSaving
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
                                        'Saving Coverage to Firestore...',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'Save Service Coverage Settings',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.2,
                                      color: Colors.white,
                                    ),
                                  ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0066FF),
                              disabledBackgroundColor: const Color(0x990066FF),
                              elevation: 2,
                              shadowColor: const Color(0x660066FF),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
