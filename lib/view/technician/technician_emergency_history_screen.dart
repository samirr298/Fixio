import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../emergency/emergency_request_stream.dart';

class TechnicianEmergencyHistoryScreen extends StatelessWidget {
  const TechnicianEmergencyHistoryScreen({super.key, required this.technicianId});

  final String technicianId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Work History')),
      body: StreamBuilder<List<EmergencyRequestModel>>(
        stream: context
            .read<EmergencyViewModel>()
            .watchTechnicianEmergencyRequests(technicianId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Unable to load assigned work history.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final jobs = [...?snapshot.data]
              .where((request) =>
                  request.assignedTechnicianId == technicianId)
              .toList()
            ..sort((a, b) {
              final aTime = a.updatedAt ?? a.createdAt ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              final bTime = b.updatedAt ?? b.createdAt ??
                  DateTime.fromMillisecondsSinceEpoch(0);
              return bTime.compareTo(aTime);
            });
          if (jobs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No accepted or completed emergency jobs.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: jobs.length,
            itemBuilder: (context, index) {
              final job = jobs[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  isThreeLine: true,
                  title: Text(
                    job.category.isEmpty ? 'Emergency job' : job.category,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${emergencyStatusLabel(job.status)}\n'
                    '${job.createdAt == null ? 'Request date unavailable' : emergencyTimestampLabel(context, job.createdAt)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _TechnicianEmergencyDetail(request: job),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TechnicianEmergencyDetail extends StatelessWidget {
  const _TechnicianEmergencyDetail({required this.request});

  final EmergencyRequestModel request;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency Job')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            request.category.isEmpty ? 'Emergency job' : request.category,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Status'),
            subtitle: Text(emergencyStatusLabel(request.status)),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Customer'),
            subtitle: Text(request.customerName.isEmpty
                ? 'Customer name unavailable'
                : request.customerName),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Request date'),
            subtitle: Text(request.createdAt == null
                ? 'Not provided'
                : emergencyTimestampLabel(context, request.createdAt)),
          ),
          if (request.status.toLowerCase() == 'completed')
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Completion/update date'),
              subtitle: Text(request.updatedAt == null
                  ? 'Not provided'
                  : emergencyTimestampLabel(context, request.updatedAt)),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Description'),
            subtitle: Text(request.description.isEmpty
                ? 'Description unavailable'
                : request.description),
          ),
        ],
      ),
    );
  }
}
