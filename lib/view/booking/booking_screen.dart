import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../model/service_problem_model.dart';
import '../../repository/service_repository.dart';
import '../../services/location_service.dart';
import '../../utils/service_catalogue.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/booking_viewmodel.dart';
import 'schedule_estimate_screen.dart';
import 'service_selection_dialog.dart';

class CreateBookingScreen extends StatefulWidget {
  final String? initialServiceName;
  final String? preferredTechnicianId;

  const CreateBookingScreen({
    super.key,
    this.initialServiceName,
    this.preferredTechnicianId,
  });

  @override
  State<CreateBookingScreen> createState() => _CreateBookingScreenState();
}

class _CreateBookingScreenState extends State<CreateBookingScreen> {
  final TextEditingController _issueController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _gateCodeController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();

  int _charCount = 0;
  bool _showError = false;
  bool _isLocating = false;
  bool _isLoadingServices = false;
  String? _selectedServiceName;
  List<ServiceProblem> _serviceProblems = const [];
  ServiceProblem? _selectedProblem;
  List<XFile> _problemPhotos = [];
  bool _isLoadingProblems = false;
  String? _problemLoadError;

  @override
  void initState() {
    super.initState();
    _selectedServiceName = widget.initialServiceName;
    if (_selectedServiceName != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadProblems(_selectedServiceName!);
      });
    }
    _issueController.addListener(() {
      setState(() {
        _charCount = _issueController.text.length;
        if (_issueController.text.trim().length >= 10 && _showError) {
          _showError = false;
        }
      });
    });
  }

  @override
  void dispose() {
    _issueController.dispose();
    _addressController.dispose();
    _gateCodeController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  bool get _serviceRequiresProblem =>
      _selectedServiceName != null &&
      const {
        'plumbing',
        'electrical',
        'heating_ac',
        'appliances',
      }.contains(ServiceIdHelper.fromName(_selectedServiceName!));

  Future<void> _loadProblems(String serviceName) async {
    final serviceId = ServiceIdHelper.fromName(serviceName);
    setState(() {
      _serviceProblems = const [];
      _selectedProblem = null;
      _problemPhotos = [];
      _problemLoadError = null;
      _isLoadingProblems = const {
        'plumbing',
        'electrical',
        'heating_ac',
        'appliances',
      }.contains(serviceId);
    });
    if (!_isLoadingProblems) return;
    try {
      final problems = await context
          .read<BookingViewModel>()
          .getServiceProblems(serviceId);
      if (!mounted || _selectedServiceName != serviceName) return;
      setState(() {
        _serviceProblems = problems;
        if (problems.isEmpty) {
          _problemLoadError =
              'Problem types are not configured for this service.';
        }
      });
    } catch (error) {
      if (!mounted || _selectedServiceName != serviceName) return;
      setState(
        () => _problemLoadError = 'Unable to load problem types: $error',
      );
    } finally {
      if (mounted && _selectedServiceName == serviceName) {
        setState(() => _isLoadingProblems = false);
      }
    }
  }

  int? _parseCustomerBudgetPaisa() {
    final value = _budgetController.text.trim();
    if (value.isEmpty) return null;
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) {
      throw ArgumentError('Enter a valid NPR budget with up to two decimals.');
    }
    final parts = value.split('.');
    final wholeRupees = int.tryParse(parts.first);
    if (wholeRupees == null || wholeRupees > 90071992547409) {
      throw ArgumentError('The proposed budget is too large.');
    }
    final paisa = parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0'));
    final amount = wholeRupees * 100 + paisa;
    if (amount > 9007199254740991) {
      throw ArgumentError('The proposed budget is too large.');
    }
    return amount;
  }

  Future<void> _handleContinueToSchedule() async {
    if (_selectedServiceName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a service to continue.')),
      );
      return;
    }
    if (_serviceRequiresProblem &&
        (_selectedProblem == null ||
            _isLoadingProblems ||
            _problemLoadError != null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _problemLoadError ?? 'Select a problem type before continuing.',
          ),
        ),
      );
      return;
    }

    final text = _issueController.text.trim();
    if (text.length < 10) {
      setState(() => _showError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Please describe the issue (minimum 10 characters) before continuing.",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    final address = _addressController.text.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the service address.')),
      );
      return;
    }

    int? customerBudgetPaisa;
    try {
      customerBudgetPaisa = _parseCustomerBudgetPaisa();
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message.toString())));
      return;
    }

    setState(() => _isLocating = true);
    try {
      final position = await LocationService().getCurrentLocation();
      if (!mounted) return;
      final draft = BookingDraft(
        serviceName: _selectedServiceName!,
        description: text,
        address: address,
        accessNotes: _gateCodeController.text,
        latitude: position.latitude,
        longitude: position.longitude,
        preferredTechnicianId: widget.preferredTechnicianId,
        customerBudgetPaisa: customerBudgetPaisa,
        problemId: _selectedProblem?.id,
        problemName: _selectedProblem?.name,
      );
      draft.validate();
      final bookingCreated = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => ScheduleEstimateScreen(
            draft: draft,
            problemPhotos: List.unmodifiable(_problemPhotos),
          ),
        ),
      );
      if (bookingCreated == true && mounted) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to verify your location: $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _selectService() async {
    setState(() => _isLoadingServices = true);
    try {
      final services = await context.read<ServiceRepository>().getServices();
      if (!mounted) return;
      final availableServices = ServiceCatalogue.activeCanonicalServices(
        services,
      );
      if (availableServices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No active services are available.')),
        );
        return;
      }

      final serviceName = await showCanonicalServiceSelectionDialog(
        context,
        services: availableServices,
      );
      if (!mounted || serviceName == null) return;
      setState(() => _selectedServiceName = serviceName);
      await _loadProblems(serviceName);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to load services: $error')),
      );
    } finally {
      if (mounted) setState(() => _isLoadingServices = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildServiceCard(),
            _buildProblemSelection(),
            if (widget.preferredTechnicianId != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text(
                  'Your saved technician gets the first offer if they are still saved and eligible. If they do not respond, you can offer the request to other technicians from My Bookings.',
                  style: TextStyle(
                    color: Color(0xFF1E3A8A),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            _buildIssueDescriptionSection(),
            if (_selectedProblem?.id.endsWith('_other') == true)
              _buildProblemPhotoPicker(),
            const SizedBox(height: 20),
            _buildServiceAddressSection(),
            const SizedBox(height: 20),
            _buildGuaranteeFooter(),
            const SizedBox(height: 40),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black87),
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
            "Booking Details",
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            "STEP 1 OF 3",
            style: TextStyle(
              color: Colors.blue,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
      actions: [const SizedBox(width: 8)],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(4.0),
        child: LinearProgressIndicator(
          value: 1 / 3,
          backgroundColor: Colors.grey.shade200,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
        ),
      ),
    );
  }

  Widget _buildServiceCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                "SERVICE REQUEST",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _isLoadingServices ? null : _selectService,
              borderRadius: BorderRadius.circular(12),
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.home_repair_service_outlined,
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Selected service',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _selectedServiceName ?? 'Choose a service',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isLoadingServices)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProblemSelection() {
    if (!_serviceRequiresProblem) return const SizedBox.shrink();
    if (_isLoadingProblems) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: LinearProgressIndicator(),
      );
    }
    if (_problemLoadError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          _problemLoadError!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DropdownButtonFormField<ServiceProblem>(
        initialValue: _selectedProblem,
        decoration: const InputDecoration(
          labelText: 'Problem type',
          border: OutlineInputBorder(),
        ),
        items: _serviceProblems
            .map(
              (problem) =>
                  DropdownMenuItem(value: problem, child: Text(problem.name)),
            )
            .toList(growable: false),
        onChanged: (problem) => setState(() {
          _selectedProblem = problem;
          _problemPhotos = [];
        }),
      ),
    );
  }

  Widget _buildProblemPhotoPicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 10),
      const Text(
        'Photos (optional)',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      Row(
        children: [
          TextButton.icon(
            onPressed: _problemPhotos.length >= 5
                ? null
                : () => _pickProblemPhotos(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Gallery'),
          ),
          TextButton.icon(
            onPressed: _problemPhotos.length >= 5
                ? null
                : () => _pickProblemPhotos(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Camera'),
          ),
          const Text('Up to 5 · 8 MB each', style: TextStyle(fontSize: 11)),
        ],
      ),
      if (_problemPhotos.isNotEmpty)
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _problemPhotos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(_problemPhotos[index].path),
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        setState(() => _problemPhotos.removeAt(index)),
                    icon: const Icon(Icons.cancel, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Future<void> _pickProblemPhotos(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final selected = source == ImageSource.gallery
          ? await picker.pickMultiImage()
          : <XFile>[];
      if (source == ImageSource.camera) {
        final image = await picker.pickImage(source: ImageSource.camera);
        if (image != null) selected.add(image);
      }
      if (!mounted || selected.isEmpty) return;
      final remaining = 5 - _problemPhotos.length;
      setState(() => _problemPhotos.addAll(selected.take(remaining)));
      if (selected.length > remaining) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Only five photos can be attached.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to select photos: $error')),
      );
    }
  }

  Widget _buildIssueDescriptionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: "Describe the Issue ",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  TextSpan(
                    text: "*",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              "Diagnostic input",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _showError ? Colors.red.shade600 : Colors.grey.shade300,
              width: _showError ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              TextField(
                controller: _issueController,
                maxLength: 500,
                maxLines: 4,
                buildCounter: (
                  context, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null, // Custom counter inside box below
                decoration: const InputDecoration(
                  hintText: "E.g. Kitchen sink pipe leaking under the cabinet, water dripping consistently...",
                  hintStyle: TextStyle(color: Colors.black38, fontSize: 13),
                  contentPadding: EdgeInsets.all(12),
                  border: InputBorder.none,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: 8.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Colors.blue.shade700,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          const Flexible(
                            child: Text(
                              "AI will evaluate issue scope",
                              style: TextStyle(
                                color: Color(0xFF1D4ED8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      "$_charCount/500",
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_showError)
          Padding(
            padding: const EdgeInsets.only(top: 6.0, left: 4.0),
            child: Text(
              "Please provide a brief description of the issue.",
              style: TextStyle(color: Colors.red.shade600, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildServiceAddressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Service Address *",
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          "Enter the address where the service is needed. Your current GPS location is used for technician distance matching.",
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _addressController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Street, building, unit, and locality',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Access / Gate Instructions (optional)",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _gateCodeController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText:
                      'Add any instructions for reaching the service location',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Optional budget (NPR)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _budgetController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  hintText: 'For reference only',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.payments_outlined),
                  helperText: 'Your budget is shared with eligible technicians; it does not change the estimate.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGuaranteeFooter() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Icon(Icons.shield_outlined, color: Colors.blue.shade700, size: 16),
        Text(
          "Fixio Guarantee: Certified Pros & Upfront Quotes",
          style: TextStyle(
            fontSize: 11,
            color: Colors.blue.shade900,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final estimate = Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "ESTIMATE",
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    "Pending",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            );
            final button = SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isLocating ? null : _handleContinueToSchedule,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        _isLocating
                            ? "Getting location..."
                            : "Continue to Schedule",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (_isLocating)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    else
                      const Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
              ),
            );
            if (constraints.maxWidth < 360) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [estimate, const SizedBox(height: 8), button],
              );
            }
            return Row(
              children: [
                estimate,
                const SizedBox(width: 12),
                Expanded(child: button),
              ],
            );
          },
        ),
      ),
    );
  }
}
