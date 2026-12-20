import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/service_model.dart';
import '../../model/technician_model.dart';
import '../../repository/service_repository.dart';
import '../../utils/service_catalogue.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/technician_viewmodel.dart';

class ManageSkillsServicesScreen extends StatefulWidget {
  const ManageSkillsServicesScreen({super.key, this.auth});

  final FirebaseAuth? auth;

  @override
  State<ManageSkillsServicesScreen> createState() =>
      _ManageSkillsServicesScreenState();
}

class _ManageSkillsServicesScreenState
    extends State<ManageSkillsServicesScreen> {
  late final FirebaseAuth _auth = widget.auth ?? FirebaseAuth.instance;
  List<Service> _services = const [];
  final Set<String> _selectedServiceIds = {};
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  String? _technicianId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadServicesAndProfile();
    });
  }

  Future<void> _loadServicesAndProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Sign in as a technician to manage services.';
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
      final activeServiceIds = activeServices
          .map((service) => service.canonicalId)
          .toSet();
      final savedServiceIds = ServiceIdHelper.canonicalizeTradeIds(
        profile.serviceIds,
      ).where(activeServiceIds.contains);

      if (!mounted) return;
      setState(() {
        _technicianId = uid;
        _services = activeServices;
        _selectedServiceIds
          ..clear()
          ..addAll(savedServiceIds);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load services: $error';
      });
    }
  }

  Future<void> _saveServices() async {
    final uid = _technicianId;
    if (uid == null || _selectedServiceIds.isEmpty || _isSaving) return;

    setState(() => _isSaving = true);
    final technicianViewModel = context.read<TechnicianViewModel>();
    final selectedIds = _services
        .map((service) => service.canonicalId)
        .where(_selectedServiceIds.contains)
        .toList(growable: false);
    final saved = await technicianViewModel.saveTechnicianServiceIds(
      uid: uid,
      serviceIds: selectedIds,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            technicianViewModel.errorMessage ?? 'Unable to save services.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Technician services updated.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context
        .watch<TechnicianViewModel>()
        .currentTechnicianProfile;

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
          'Manage Skills & Services',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _buildBody(profile),
    );
  }

  Widget _buildBody(Technician? profile) {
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
                onPressed: _loadServicesAndProfile,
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
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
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
                    Icons.engineering_rounded,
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
                        profile.verificationSummary,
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
          const Text(
            'ACTIVE CATALOGUE SERVICES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF64748B),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Select the services you provide. Only active canonical services '
            'from the Fixio catalogue are available here.',
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Saving replaces your current service skills with this selection.',
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          if (_services.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'There are no active canonical services in the catalogue.',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            )
          else
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var index = 0; index < _services.length; index++) ...[
                    if (index > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    CheckboxListTile(
                      value: _selectedServiceIds.contains(
                        _services[index].canonicalId,
                      ),
                      onChanged: _isSaving
                          ? null
                          : (selected) {
                              setState(() {
                                final serviceId = _services[index].canonicalId;
                                if (selected == true) {
                                  _selectedServiceIds.add(serviceId);
                                } else {
                                  _selectedServiceIds.remove(serviceId);
                                }
                              });
                            },
                      title: Text(_services[index].title),
                      subtitle: Text(
                        'Service ID: ${_services[index].canonicalId}',
                      ),
                      activeColor: const Color(0xFF0066FF),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _isSaving || _selectedServiceIds.isEmpty
                  ? null
                  : _saveServices,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0066FF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Save Services',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
