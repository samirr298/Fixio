import 'package:flutter/material.dart';

import '../../model/emergency_request_model.dart';
import 'contact_emergency_technician_screen.dart';
import 'emergency_request_stream.dart';
import 'receive_emergency_updates_screen.dart';
import 'track_technician_arrival.dart';

class EmergencyEtaEstimateScreen extends StatelessWidget {
  final String requestId;

  const EmergencyEtaEstimateScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency estimate')),
      body: EmergencyRequestStream(
        requestId: requestId,
        builder: (context, request) => _EmergencyEstimateBody(request: request),
      ),
    );
  }
}

class _EmergencyEstimateBody extends StatelessWidget {
  final EmergencyRequestModel request;

  const _EmergencyEstimateBody({required this.request});

  @override
  Widget build(BuildContext context) {
    final eta = request.estimatedEtaMinutes;
    final cost = request.estimatedCostNpr;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          request.category.isEmpty ? 'Emergency request' : request.category,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          request.description.isEmpty
              ? 'Description unavailable'
              : request.description,
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Request status'),
                subtitle: Text(emergencyStatusLabel(request.status)),
              ),
              if (request.assignedAt != null)
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1_outlined),
                  title: const Text('Technician assigned at'),
                  subtitle: Text(
                    emergencyTimestampLabel(context, request.assignedAt),
                  ),
                ),
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Emergency address'),
                subtitle: Text(
                  request.address.isEmpty
                      ? 'Address unavailable'
                      : request.address,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.access_time),
                title: const Text('Estimated arrival'),
                subtitle: Text(
                  eta == null
                      ? 'Not provided'
                      : '~${eta.toStringAsFixed(0)} minutes',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Approximate service estimate'),
                subtitle: Text(
                  cost == null
                      ? 'Not provided'
                      : 'NPR ${cost.toStringAsFixed(0)}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'ETA and cost are shown only when provided by a trusted backend. Any cost shown is approximate, not a confirmed charge. This app does not calculate either value.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 20),
        _FeatureButton(
          icon: Icons.directions,
          label: 'Track technician arrival',
          onPressed: () => _open(
            context,
            TrackTechnicianArrivalScreen(requestId: request.id),
          ),
        ),
        _FeatureButton(
          icon: Icons.phone_outlined,
          label: 'Contact assigned technician',
          onPressed: () => _open(
            context,
            ContactEmergencyTechnicianScreen(requestId: request.id),
          ),
        ),
        _FeatureButton(
          icon: Icons.notifications_outlined,
          label: 'View emergency updates',
          onPressed: () => _open(
            context,
            ReceiveEmergencyUpdatesScreen(requestId: request.id),
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }
}

class _FeatureButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const _FeatureButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(16),
        ),
      ),
    );
  }
}
