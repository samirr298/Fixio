import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../booking/history_date_filter.dart';
import 'emergency_eta_estimate.dart';
import 'emergency_request_stream.dart';

const emergencyActiveStatuses = {
  'pending',
  'assigned',
  'accepted',
  'en_route',
  'arrived',
  'in_progress',
};

List<EmergencyRequestModel> activeEmergencyRequests(
  Iterable<EmergencyRequestModel> requests,
) {
  return requests
      .where(
        (request) =>
            emergencyActiveStatuses.contains(request.status.toLowerCase()),
      )
      .toList(growable: false);
}

List<EmergencyRequestModel> emergencyHistoryRequests(
  Iterable<EmergencyRequestModel> requests,
) {
  return requests
      .where(
        (request) =>
            !emergencyActiveStatuses.contains(request.status.toLowerCase()),
      )
      .toList(growable: false);
}

class CustomerEmergencyHistoryScreen extends StatefulWidget {
  const CustomerEmergencyHistoryScreen({
    super.key,
    this.customerId,
    this.embedded = false,
  });

  final String? customerId;
  final bool embedded;

  @override
  State<CustomerEmergencyHistoryScreen> createState() =>
      _CustomerEmergencyHistoryScreenState();
}

class _CustomerEmergencyHistoryScreenState
    extends State<CustomerEmergencyHistoryScreen> {
  DateTime _selectedDate = historyDateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final id = widget.customerId ?? FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: const Text('Emergency Requests')),
      body: id == null
          ? const Center(child: Text('Sign in to view emergency requests.'))
          : StreamBuilder<List<EmergencyRequestModel>>(
              stream: context
                  .read<EmergencyViewModel>()
                  .watchCustomerEmergencyRequests(id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Unable to load emergency requests.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final requests = [...?snapshot.data]
                  ..sort((a, b) {
                    final aTime =
                        a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                    final bTime =
                        b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                    return bTime.compareTo(aTime);
                  });
                if (requests.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No emergency requests yet.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final activeStatuses = {
                  'pending',
                  'assigned',
                  'accepted',
                  'en_route',
                  'arrived',
                  'in_progress',
                };
                final active = requests.where(
                  (request) =>
                      activeStatuses.contains(request.status.toLowerCase()),
                );
                final history = requests
                    .where(
                      (request) =>
                          !activeStatuses.contains(
                            request.status.toLowerCase(),
                          ) &&
                          isOnHistoryDate(request.createdAt, _selectedDate),
                    )
                    .toList();
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (active.isNotEmpty) ...[
                      Text(
                        'Active',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      ...active.map(
                        (request) => _EmergencyRequestCard(request: request),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      'History',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    HistoryDateFilter(
                      selectedDate: _selectedDate,
                      onDateChanged: (date) =>
                          setState(() => _selectedDate = date),
                    ),
                    const SizedBox(height: 8),
                    if (history.isEmpty)
                      const Text('No previous emergency requests.')
                    else
                      ...history.map(
                        (request) => _EmergencyRequestCard(request: request),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _EmergencyRequestCard extends StatelessWidget {
  const _EmergencyRequestCard({required this.request});

  final EmergencyRequestModel request;

  @override
  Widget build(BuildContext context) {
    final technicianId = request.assignedTechnicianId;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFFFFFBFB),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFFECACA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    request.category.isEmpty
                        ? 'Emergency request'
                        : request.category,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.emergency_rounded,
                        size: 13,
                        color: Color(0xFFB91C1C),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'SOS',
                        style: TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(emergencyStatusLabel(request.status)),
            if (request.createdAt != null)
              Text(
                emergencyTimestampLabel(context, request.createdAt),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (technicianId != null)
              FutureBuilder(
                future: context
                    .read<TechnicianViewModel>()
                    .getTechnicianProfile(technicianId),
                builder: (context, snapshot) {
                  final name = snapshot.data?.name.trim();
                  return Text(
                    name == null || name.isEmpty
                        ? 'Technician assigned'
                        : 'Technician: $name',
                  );
                },
              ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        EmergencyEtaEstimateScreen(requestId: request.id),
                  ),
                ),
                child: const Text('View Emergency'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
