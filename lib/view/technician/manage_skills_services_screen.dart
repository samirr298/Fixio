import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/service_id_helper.dart';
import '../../viewmodel/technician_viewmodel.dart';

class ServiceItem {
  final String title;
  final String duration;
  final double priceNpr;

  ServiceItem({
    required this.title,
    required this.duration,
    required this.priceNpr,
  });
}

class ManageSkillsServicesScreen extends StatefulWidget {
  const ManageSkillsServicesScreen({super.key});

  @override
  State<ManageSkillsServicesScreen> createState() =>
      _ManageSkillsServicesScreenState();
}

class _ManageSkillsServicesScreenState
    extends State<ManageSkillsServicesScreen> {
  String _selectedCategory = 'Plumbing & Drainage';
  final TextEditingController _hourlyRateController = TextEditingController(
    text: '600',
  );
  final TextEditingController _newSkillController = TextEditingController();

  bool _isEmergencyReady = true;

  static const Map<String, List<String>> _skillsByCategory = {
    'Plumbing & Drainage': [
      'Pipe Leak Diagnostic & Rapid Sealing',
      'Drainage Unclogging & Jetting',
      'Bathroom Fixture Installation',
      'Water Heater / Geyser Diagnostic',
      'PEX & PVC Pipe Welding',
    ],
    'HVAC Maintenance': ['Heating & AC'],
    'Electrical Repair': ['Electrical Wiring', 'Circuit Breaker'],
    'Carpentry & Roofing': ['Carpentry'],
    'Appliance Installation': ['Appliance Installation'],
    'Painting': ['Painting'],
  };
  List<String> _skills = List<String>.from(
    _skillsByCategory['Plumbing & Drainage']!,
  );

  final List<ServiceItem> _offeredServices = [
    ServiceItem(
      title: 'Emergency Pipe Leak Repair',
      duration: '1 hr',
      priceNpr: 1250,
    ),
    ServiceItem(
      title: 'Full Bathroom Plumbing Inspection',
      duration: '1.5 hrs',
      priceNpr: 900,
    ),
    ServiceItem(
      title: 'Clogged Sink & Trap Cleaning',
      duration: '45 mins',
      priceNpr: 750,
    ),
  ];

  String? _hourlyRateError;
  String? _skillInputError;
  bool _simulateSaveError = false;
  bool _isSaving = false;
  bool _isLoadingTechnicianSkills = true;

  final List<String> _categories = [
    'Plumbing & Drainage',
    'HVAC Maintenance',
    'Electrical Repair',
    'Carpentry & Roofing',
    'Appliance Installation',
    'Painting',
  ];

  @override
  void initState() {
    super.initState();
    _loadTechnicianSkills();
  }

  Future<void> _loadTechnicianSkills() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _isLoadingTechnicianSkills = false);
      return;
    }

    final technicianViewModel = context.read<TechnicianViewModel>();
    await technicianViewModel.loadTechnicianProfile(uid);
    if (!mounted) return;

    final profile = technicianViewModel.currentTechnicianProfile;
    if (profile == null) {
      setState(() => _isLoadingTechnicianSkills = false);
      return;
    }

    final canonicalServiceIds = profile.serviceIds
        .map(ServiceIdHelper.fromName)
        .toSet();
    final matchingCategories = _categories.where(
      (category) =>
          canonicalServiceIds.contains(ServiceIdHelper.fromName(category)),
    );
    setState(() {
      if (matchingCategories.isNotEmpty) {
        _selectedCategory = matchingCategories.first;
        _skills = List<String>.from(
          _skillsByCategory[_selectedCategory] ?? const [],
        );
      }
      _isLoadingTechnicianSkills = false;
    });
  }

  @override
  void dispose() {
    _hourlyRateController.dispose();
    _newSkillController.dispose();
    super.dispose();
  }

  void _addSkill() {
    setState(() {
      _skillInputError = null;
    });

    final skillText = _newSkillController.text.trim();

    if (skillText.isEmpty) {
      setState(() {
        _skillInputError = 'Please enter a skill title before adding.';
      });
      return;
    }

    if (_skills.contains(skillText)) {
      setState(() {
        _skillInputError = 'This skill is already in your profile list.';
      });
      return;
    }

    setState(() {
      _skills.add(skillText);
      _newSkillController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Skill "$skillText" added to selected skills.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _removeSkill(String skill) {
    if (_skills.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must keep at least 1 core skill in your profile.'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _skills.remove(skill);
    });
  }

  void _openAddServiceDialog() {
    final titleController = TextEditingController();
    final durationController = TextEditingController(text: '1 hr');
    final priceController = TextEditingController();
    String? dialogError;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.add_task_rounded,
                    color: Color(0xFF0066FF),
                    size: 24,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Add Offered Service',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Service Title *',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Toilet Flush Tank Repair',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: Color(0xFFF8FAFC),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    'Estimated Duration *',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: durationController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. 45 mins',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: Color(0xFFF8FAFC),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    'Service Price (NPR) *',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'e.g. 850',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: Color(0xFFF8FAFC),
                      border: OutlineInputBorder(),
                    ),
                  ),

                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                  ),
                  onPressed: () {
                    final title = titleController.text.trim();
                    final duration = durationController.text.trim();
                    final priceText = priceController.text.trim();

                    if (title.isEmpty ||
                        duration.isEmpty ||
                        priceText.isEmpty) {
                      setModalState(
                        () => dialogError = 'All fields are required.',
                      );
                      return;
                    }

                    final price = double.tryParse(priceText);
                    if (price == null || price <= 0) {
                      setModalState(
                        () =>
                            dialogError = 'Enter a valid service price in NPR.',
                      );
                      return;
                    }

                    setState(() {
                      _offeredServices.add(
                        ServiceItem(
                          title: title,
                          duration: duration,
                          priceNpr: price,
                        ),
                      );
                    });

                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Service "$title" added to profile.'),
                      ),
                    );
                  },
                  child: const Text(
                    'Add Service',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveProfileChanges() async {
    setState(() {
      _hourlyRateError = null;
    });

    final rateText = _hourlyRateController.text.trim();

    if (rateText.isEmpty) {
      setState(() {
        _hourlyRateError = 'Hourly rate cannot be empty.';
      });
      return;
    }

    final rate = double.tryParse(rateText);
    if (rate == null || rate <= 0) {
      setState(() {
        _hourlyRateError = 'Enter a valid hourly rate greater than NPR 0.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
    });

    if (_simulateSaveError) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showErrorDialog(
        'Failed to Save Profile',
        'Network connection interrupted while saving technician skills. Please check connectivity and try again.',
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showErrorDialog(
        'Unable to Save Skills',
        'Please sign in as a technician before saving skills.',
      );
      return;
    }

    final technicianViewModel = context.read<TechnicianViewModel>();
    final saved = await technicianViewModel.addTechnicianSkills(
      uid: uid,
      skillLabels: _skills,
      serviceCategory: _selectedCategory,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!saved) {
      _showErrorDialog(
        'Failed to Save Profile',
        technicianViewModel.errorMessage ?? 'Unable to save technician skills.',
      );
      return;
    }
    _showSuccessConfirmation();
  }

  void _showSuccessConfirmation() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16A34A),
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Technician Skills Saved!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Selected skills were saved as canonical service IDs. Existing technician skills were preserved.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Done & Return to Profile',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFDC2626),
                size: 28,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF475569),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0066FF),
              ),
              onPressed: () {
                Navigator.pop(context);
                _saveProfileChanges();
              },
              child: const Text(
                'Retry Saving',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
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
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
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
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text(
                  'US-29 Profile',
                  style: TextStyle(
                    color: Color(0xFF0066FF),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0x1F0066FF),
                    child: const Icon(
                      Icons.engineering_rounded,
                      color: Color(0xFF0066FF),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Navam Shrestha',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Independent Master Plumber • ⭐ 4.9 Rating',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified,
                          size: 12,
                          color: Color(0xFF16A34A),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Authorized',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'SPECIALIZATION & SERVICE RATE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Primary Category',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedCategory,
                        items: _categories.map((cat) {
                          return DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedCategory = val;
                              _skills = List<String>.from(
                                _skillsByCategory[val] ?? const [],
                              );
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Standard Hourly Rate (NPR) *',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _hourlyRateController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      prefixText: 'NPR ',
                      prefixStyle: const TextStyle(
                        color: Color(0xFF0066FF),
                        fontWeight: FontWeight.bold,
                      ),
                      suffixText: '/ hr',
                      errorText: _hourlyRateError,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      const Icon(
                        Icons.bolt,
                        color: Color(0xFFEF4444),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '24/7 SOS Emergency Ready',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Accept instant 45-min arrival requests',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isEmergencyReady,
                        activeTrackColor: const Color(0xFFBFDBFE),
                        activeThumbColor: const Color(0xFF0066FF),
                        onChanged: (val) =>
                            setState(() => _isEmergencyReady = val),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'SKILLS & COMPETENCIES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newSkillController,
                          decoration: InputDecoration(
                            hintText: 'Add new skill (e.g. Gas Leak Repair)',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0066FF),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _addSkill,
                        child: const Text(
                          'Add',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (_skillInputError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _skillInputError!,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _skills.map((skill) {
                      return Chip(
                        backgroundColor: const Color(0xFFEFF6FF),
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        label: Text(
                          skill,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF0066FF),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        deleteIcon: const Icon(
                          Icons.cancel,
                          size: 16,
                          color: Color(0xFF0066FF),
                        ),
                        onDeleted: () => _removeSkill(skill),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'OFFERED SERVICES & PACKAGES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.5,
                  ),
                ),
                GestureDetector(
                  onTap: _openAddServiceDialog,
                  child: const Row(
                    children: [
                      Icon(Icons.add, size: 16, color: Color(0xFF0066FF)),
                      SizedBox(width: 4),
                      Text(
                        'Add Service',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0066FF),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Column(
              children: _offeredServices.map((service) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.plumbing,
                          color: Color(0xFF0066FF),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              service.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Est. Duration: ${service.duration}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'NPR ${service.priceNpr.toInt()}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0066FF),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.bug_report_outlined,
                    color: Color(0xFFD97706),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Simulate Save Error (Criteria 5)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB45309),
                          ),
                        ),
                        Text(
                          'Test error handling when profile save fails',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _simulateSaveError,
                    activeTrackColor: const Color(0xFFFDE68A),
                    onChanged: (val) =>
                        setState(() => _simulateSaveError = val),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0066FF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: _isSaving || _isLoadingTechnicianSkills
                    ? null
                    : _saveProfileChanges,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Save Skills & Services Profile',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.check, color: Colors.white, size: 18),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
