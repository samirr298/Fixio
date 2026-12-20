import 'package:flutter/material.dart';

import '../../model/emergency_request_model.dart';
import 'emergency_request_stream.dart';

class ReceiveEmergencyUpdatesScreen extends StatelessWidget {
  final String requestId;

  const ReceiveEmergencyUpdatesScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency updates')),
      body: EmergencyRequestStream(
        requestId: requestId,
        builder: (context, request) => _EmergencyUpdatesBody(request: request),
      ),
    );
  }
}

class _EmergencyUpdatesBody extends StatelessWidget {
  final EmergencyRequestModel request;

  const _EmergencyUpdatesBody({required this.request});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          request.category.isEmpty ? 'Emergency request' : request.category,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Current request status'),
            subtitle: Text(emergencyStatusLabel(request.status)),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Request created'),
          subtitle: Text(emergencyTimestampLabel(context, request.createdAt)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Request last updated'),
          subtitle: Text(emergencyTimestampLabel(context, request.updatedAt)),
        ),
        const SizedBox(height: 8),
        const Text(
          'This screen listens to this request’s Firestore status while connected. Push notifications, SMS alerts, and a historical notification feed are not configured.',
          style: TextStyle(color: Colors.black54),
        ),
      ],
    );
  }
}
