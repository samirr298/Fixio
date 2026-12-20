import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../model/emergency_request_model.dart';
import '../../model/technician_directory_profile.dart';
import '../../repository/technician_repository.dart';
import 'emergency_request_stream.dart';

typedef EmergencyPhoneLauncher = Future<bool> Function(Uri uri);

class ContactEmergencyTechnicianScreen extends StatefulWidget {
  final String? requestId;
  final EmergencyPhoneLauncher? phoneLauncher;

  const ContactEmergencyTechnicianScreen({
    super.key,
    this.requestId,
    this.phoneLauncher,
  });

  @override
  State<ContactEmergencyTechnicianScreen> createState() =>
      _ContactEmergencyTechnicianScreenState();
}

class _ContactEmergencyTechnicianScreenState
    extends State<ContactEmergencyTechnicianScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contact emergency technician')),
      body: widget.requestId == null || widget.requestId!.trim().isEmpty
          ? const _InformationMessage(
              title: 'Emergency request required',
              message: 'Open contact from a specific emergency request to view its assigned technician.',
            )
          : EmergencyRequestStream(
              requestId: widget.requestId!,
              builder: (context, request) => _requestBody(context, request),
            ),
    );
  }

  Widget _requestBody(BuildContext context, EmergencyRequestModel request) {
    final technicianId = request.assignedTechnicianId?.trim();
    if (technicianId == null || technicianId.isEmpty) {
      return const _InformationMessage(
        title: 'No technician assigned',
        message: 'Contact details are available only after a technician is assigned to this request.',
      );
    }

    return FutureBuilder<AssignedTechnicianProfile>(
      future: context.read<TechnicianRepository>().getAssignedTechnicianProfile(
        technicianId: technicianId,
        emergencyRequestId: request.id,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const _InformationMessage(
            title: 'Contact details unavailable',
            message: 'Unable to load the assigned technician profile.',
          );
        }

        final technician = snapshot.data;
        if (technician == null) {
          return const _InformationMessage(
            title: 'Contact details unavailable',
            message: 'No profile was found for the assigned technician.',
          );
        }
        return _technicianContact(context, technician);
      },
    );
  }

  Widget _technicianContact(
    BuildContext context,
    AssignedTechnicianProfile technician,
  ) {
    final phone = technician.phone?.trim() ?? '';
    final phoneUri = _phoneUri(phone);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Card(
          margin: const EdgeInsets.all(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person_outline, size: 40),
                const SizedBox(height: 12),
                Text(
                  technician.name.trim().isEmpty
                      ? 'Assigned technician'
                      : technician.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(phone.isEmpty ? 'Phone number unavailable' : phone),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: phoneUri == null ? null : () => _call(phoneUri),
                  icon: const Icon(Icons.call),
                  label: const Text('Call technician'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Calls use your device phone app. In-app messaging is not available.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _call(Uri uri) async {
    try {
      final launch = widget.phoneLauncher ?? launchUrl;
      final opened = await launch(uri);
      if (!mounted || opened) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the phone app.')),
      );
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to start a phone call.')),
      );
    }
  }

  Uri? _phoneUri(String phone) {
    final normalized = phone.replaceAll(RegExp(r'[\s().-]'), '');
    if (!RegExp(r'^\+?[0-9]{6,15}$').hasMatch(normalized)) return null;
    return Uri(scheme: 'tel', path: normalized);
  }
}

class _InformationMessage extends StatelessWidget {
  final String title;
  final String message;

  const _InformationMessage({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
