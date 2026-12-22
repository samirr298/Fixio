import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../viewmodel/emergency_viewmodel.dart';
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
              if (request.dispatchStatus != null &&
                  request.dispatchStatus != 'assigned')
                ListTile(
                  leading: const Icon(Icons.person_search_outlined),
                  title: const Text('Dispatch status'),
                  subtitle: Text(
                    request.dispatchStatus == 'no_eligible_technician'
                        ? 'No eligible technician is currently available nearby.'
                        : request.dispatchStatus == 'unsupported_category'
                        ? 'This category is not supported for dispatch.'
                        : request.dispatchStatus!,
                  ),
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
        if (!const {
          'completed',
          'cancelled',
        }.contains(request.status.toLowerCase()))
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Cancel Emergency'),
            onPressed: () => _confirmCancellation(context, request),
          ),
        if (request.status.toLowerCase() == 'pending')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () => _retryDispatch(context, request),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry Dispatch'),
            ),
          ),
        const SizedBox(height: 8),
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

  Future<void> _confirmCancellation(
    BuildContext context,
    EmergencyRequestModel request,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel emergency?'),
        content: const Text(
          'This will change the request status to cancelled and retain it in emergency history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel Emergency'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final success = await context
        .read<EmergencyViewModel>()
        .updateEmergencyStatus(request.id, 'cancelled');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Emergency cancelled.'
              : context.read<EmergencyViewModel>().errorMessage ??
                    'Unable to cancel emergency.',
        ),
      ),
    );
  }

  Future<void> _retryDispatch(
    BuildContext context,
    EmergencyRequestModel request,
  ) async {
    final viewModel = context.read<EmergencyViewModel>();
    final success = await viewModel.retryEmergencyDispatch(request.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Dispatch retry completed.'
              : viewModel.errorMessage ?? 'Unable to retry dispatch.',
        ),
      ),
    );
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
