import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/service_model.dart';
import '../../model/technician_model.dart';
import '../../repository/service_repository.dart';
import '../../utils/service_catalogue.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/technician_viewmodel.dart';

class SetServicePricingScreen extends StatefulWidget {
  const SetServicePricingScreen({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  State<SetServicePricingScreen> createState() =>
      _SetServicePricingScreenState();
}

class _SetServicePricingScreenState extends State<SetServicePricingScreen> {
  late final FirebaseAuth _auth = widget.auth ?? FirebaseAuth.instance;
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _hourlyRateController = TextEditingController();
  final TextEditingController _calloutFeeController = TextEditingController();
  final Map<String, TextEditingController> _serviceRateControllers = {};

  List<Service> _activeServices = const [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _technicianId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadPricingAndProfile();
    });
  }

  @override
  void dispose() {
    _hourlyRateController.dispose();
    _calloutFeeController.dispose();
    for (var controller in _serviceRateControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPricingAndProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Sign in as a technician to manage service pricing.';
      });
      return;
    }

    final technicianViewModel = context.read<TechnicianViewModel>();
    try {
      final servicesFuture = context.read<ServiceRepository>().getServices();
      await technicianViewModel.loadTechnicianProfile(uid);
      final services = await servicesFuture;
      final profile = technicianViewModel.currentTechnicianProfile;

      if (profile == null) {
        throw StateError(
          technicianViewModel.errorMessage ??
              'Your technician profile could not be found.',
        );
      }

      final activeServices = ServiceCatalogue.activeCanonicalServices(services);
      final techServiceIds = ServiceIdHelper.canonicalizeTradeIds(
        profile.serviceIds,
      ).toSet();

      final matchingServices = activeServices
          .where((service) => techServiceIds.contains(service.canonicalId))
          .toList(growable: false);

      // Populate text controllers
      _hourlyRateController.text = profile.hourlyRate > 0
          ? profile.hourlyRate.toStringAsFixed(0)
          : '';
      _calloutFeeController.text = profile.calloutFee > 0
          ? profile.calloutFee.toStringAsFixed(0)
          : '';

      for (var controller in _serviceRateControllers.values) {
        controller.dispose();
      }
      _serviceRateControllers.clear();

      for (var service in matchingServices) {
        final existingRate = profile.serviceRates[service.canonicalId];
        _serviceRateControllers[service.canonicalId] = TextEditingController(
          text: (existingRate != null && existingRate > 0)
              ? existingRate.toStringAsFixed(0)
              : '',
        );
      }

      if (!mounted) return;
      setState(() {
        _technicianId = uid;
        _activeServices = matchingServices;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load service pricing: $error';
      });
    }
  }

  Future<void> _savePricing() async {
    final uid = _technicianId;
    if (uid == null) return;

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please correct the validation errors in pricing.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final hourlyRate =
        double.tryParse(_hourlyRateController.text.trim()) ?? 0.0;
    final calloutFee =
        double.tryParse(_calloutFeeController.text.trim()) ?? 0.0;

    final Map<String, double> serviceRates = {};
    for (var entry in _serviceRateControllers.entries) {
      final textVal = entry.value.text.trim();
      if (textVal.isNotEmpty) {
        final parsed = double.tryParse(textVal);
        if (parsed != null && parsed >= 0) {
          serviceRates[entry.key] = parsed;
        }
      }
    }

    final technicianViewModel = context.read<TechnicianViewModel>();
    final saved = await technicianViewModel.saveServicePricing(
      uid: uid,
      hourlyRate: hourlyRate,
      calloutFee: calloutFee,
      serviceRates: serviceRates,
    );

    if (!mounted) return;

    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            technicianViewModel.errorMessage ??
                'Unable to save service pricing.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Service pricing successfully updated.'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF16A34A),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final technicianViewModel = context.watch<TechnicianViewModel>();
    final profile = technicianViewModel.currentTechnicianProfile;
    final isSaving = technicianViewModel.isSavingPricing;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () {
            if (Navigator.canPop(context)) Navigator.pop(context);
          },
        ),
        title: const Text(
          'Set service pricing',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _buildBody(profile, isSaving),
    );
  }

  Widget _buildBody(Technician? profile, bool isSaving) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFDC2626),
                size: 40,
              ),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _loadPricingAndProfile,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _errorMessage ?? 'Your technician profile could not be found.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return SafeArea(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Technician Header Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0x1F0066FF),
                    child: Icon(
                      Icons.payments_rounded,
                      color: Color(0xFF0066FF),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Configure rates & service pricing for customer estimates.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Base Pricing Section Header
            const Text(
              'BASE RATES & FEES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),

            // Standard Hourly Rate Field
            TextFormField(
              controller: _hourlyRateController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Standard Hourly Rate (NPR)',
                hintText: 'Enter labour rate',
                prefixIcon: const Icon(Icons.access_time_outlined),
                suffixText: 'NPR / hr',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) return null;
                final parsed = double.tryParse(val.trim());
                if (parsed == null || parsed < 0) {
                  return 'Please enter a valid non-negative hourly rate.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Base Callout Fee Field
            TextFormField(
              controller: _calloutFeeController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Base Callout / Diagnostic Fee (NPR)',
                hintText: 'e.g. 300',
                prefixIcon: const Icon(Icons.pin_drop_outlined),
                suffixText: 'NPR',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) return null;
                final parsed = double.tryParse(val.trim());
                if (parsed == null || parsed < 0) {
                  return 'Please enter a valid non-negative callout fee.';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Per-Service Pricing Section
            const Text(
              'CUSTOM PER-SERVICE RATES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Set specific base rates for the services you provide. '
              'Leave blank to use your standard hourly rate.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),

            if (_activeServices.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Text(
                  'No active services selected in your profile. '
                  'Add skills first in Manage Skills & Services.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              )
            else
              Column(
                children: [
                  for (var service in _activeServices) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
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
                              const Icon(
                                Icons.build_outlined,
                                size: 18,
                                color: Color(0xFF0066FF),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  service.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ID: ${service.canonicalId}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller:
                                _serviceRateControllers[service.canonicalId],
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Rate for ${service.title}',
                              hintText: 'e.g. 600',
                              suffixText: 'NPR',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty)
                                return null;
                              final parsed = double.tryParse(val.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Rate must be a positive number.';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 20),

            // Save Button
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: isSaving ? null : _savePricing,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Save Pricing Records',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
