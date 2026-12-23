import 'package:flutter/material.dart';
import 'package:galli_maps_package/galli_maps_package.dart';
import 'package:provider/provider.dart';

import '../../constants/app_config.dart';
import '../../model/emergency_request_model.dart';
import '../../model/emergency_technician_location.dart';
import '../../model/technician_directory_profile.dart';
import '../../repository/technician_repository.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../technician_profile/technician_profile_screen.dart';
import 'emergency_live_map.dart';
import 'emergency_request_stream.dart';

class TrackTechnicianArrivalScreen extends StatelessWidget {
  final String requestId;

  const TrackTechnicianArrivalScreen({super.key, required this.requestId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Track technician arrival')),
      body: EmergencyRequestStream(
        requestId: requestId,
        builder: (context, request) => _TrackingBody(request: request),
      ),
    );
  }
}

class _TrackingBody extends StatelessWidget {
  final EmergencyRequestModel request;

  const _TrackingBody({required this.request});

  @override
  Widget build(BuildContext context) {
    final technicianId = request.assignedTechnicianId?.trim();
    final emergencyViewModel = context.watch<EmergencyViewModel>();
    final canRetryDispatch =
        request.dispatchStatus == null ||
        request.dispatchStatus == 'no_eligible_technician';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          request.category.isEmpty ? 'Emergency request' : request.category,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Request status'),
          subtitle: Text(
            '${emergencyStatusLabel(request.status)}\n'
            '${emergencyTrackingMessage(request.status)}',
          ),
        ),
        if (technicianId == null || technicianId.isEmpty)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.hourglass_empty),
                  title: const Text('Waiting for technician assignment'),
                  subtitle: Text(
                    _dispatchWaitingMessage(request.dispatchStatus),
                  ),
                ),
                if (canRetryDispatch)
                  TextButton.icon(
                    onPressed: emergencyViewModel.isRetryingDispatch
                        ? null
                        : () => _retryDispatch(context, request.id),
                    icon: emergencyViewModel.isRetryingDispatch
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: const Text('Retry technician search'),
                  ),
              ],
            ),
          )
        else
          _AssignedTechnicianDetails(
            requestId: request.id,
            technicianId: technicianId,
            serviceName: request.category,
          ),
        const SizedBox(height: 12),
        _TechnicianLocationCard(request: request),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Request last updated'),
          subtitle: Text(emergencyTimestampLabel(context, request.updatedAt)),
        ),
        if (request.estimatedEtaMinutes != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Backend-provided approximate ETA'),
            subtitle: Text(
              '~${request.estimatedEtaMinutes!.toStringAsFixed(0)} minutes',
            ),
          )
        else
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Estimated arrival'),
            subtitle: Text('Not provided'),
          ),
      ],
    );
  }

  String _dispatchWaitingMessage(String? dispatchStatus) {
    switch (dispatchStatus) {
      case 'no_eligible_technician':
        return 'No nearby technician currently meets the approval, availability, service, and coverage requirements. Your request is saved; retry later.';
      case 'unsupported_category':
        return 'This emergency category is not supported by technician dispatch.';
      case 'invalid_request':
        return 'Dispatch could not validate the request information.';
      default:
        return 'No technician has been assigned to this request yet.';
    }
  }

  Future<void> _retryDispatch(BuildContext context, String requestId) async {
    final viewModel = context.read<EmergencyViewModel>();
    final succeeded = await viewModel.retryEmergencyDispatch(requestId);
    if (!context.mounted) return;

    final message = succeeded
        ? 'Dispatch check completed. This screen updates when assignment changes.'
        : viewModel.errorMessage ?? 'Unable to retry technician dispatch.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _TechnicianLocationCard extends StatelessWidget {
  final EmergencyRequestModel request;

  const _TechnicianLocationCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final technicianId = request.assignedTechnicianId?.trim();
    if (technicianId == null || technicianId.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.my_location),
          title: Text('Technician location unavailable'),
          subtitle: Text('Location sharing starts after a technician accepts.'),
        ),
      );
    }
    if (request.status == 'completed' || request.status == 'cancelled') {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.location_disabled),
          title: Text('Technician tracking has stopped'),
          subtitle: Text(
            'Live location is unavailable for a finished request.',
          ),
        ),
      );
    }
    if (!const {'accepted', 'en_route', 'arrived'}.contains(request.status)) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.hourglass_empty),
          title: Text('Waiting for technician location'),
          subtitle: Text('Location sharing is not active yet.'),
        ),
      );
    }

    return StreamBuilder<EmergencyTechnicianLocation?>(
      stream: context
          .read<EmergencyViewModel>()
          .watchEmergencyTechnicianLocation(request.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.location_disabled),
              title: Text('Technician location unavailable'),
              subtitle: Text(
                'Live location could not be read. It may be denied, disconnected, or the last update may have expired.',
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: ListTile(
              leading: CircularProgressIndicator(),
              title: Text('Loading technician location'),
            ),
          );
        }

        final location = snapshot.data;
        if (location == null ||
            location.technicianId != technicianId ||
            !location.isFreshAt(DateTime.now())) {
          final updated = location?.updatedAt;
          return Card(
            child: ListTile(
              leading: const Icon(Icons.location_disabled),
              title: Text(
                location == null
                    ? 'Waiting for a GPS update'
                    : 'Technician location is stale',
              ),
              subtitle: Text(
                updated == null
                    ? 'No recent live location is available.'
                    : 'Last location update: ${emergencyTimestampLabel(context, updated)}',
              ),
            ),
          );
        }

        return Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.my_location),
                title: const Text('Current technician location'),
                subtitle: Text(
                  '${location.latitude.toStringAsFixed(5)}, '
                  '${location.longitude.toStringAsFixed(5)}\n'
                  'Updated ${emergencyTimestampLabel(context, location.updatedAt)}',
                ),
              ),
              if (!request.hasValidCoordinates)
                const ListTile(
                  leading: Icon(Icons.location_disabled),
                  title: Text('Customer coordinates unavailable'),
                  subtitle: Text(
                    'A map cannot be shown because this request has no valid saved location.',
                  ),
                )
              else if (AppConfig.galliMapsAccessToken.trim().isEmpty ||
                  !GalliMaps.isInitialized)
                const ListTile(
                  leading: Icon(Icons.map_outlined),
                  title: Text('Map is not configured'),
                  subtitle: Text(
                    'Set GALLI_MAPS_ACCESS_TOKEN to display tracking markers.',
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: EmergencyLiveMap(
                    request: request,
                    technicianId: technicianId,
                    technicianLocation: location,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AssignedTechnicianDetails extends StatelessWidget {
  final String requestId;
  final String technicianId;
  final String serviceName;

  const _AssignedTechnicianDetails({
    required this.requestId,
    required this.technicianId,
    required this.serviceName,
  });

  @override
  Widget build(BuildContext context) {
    final technicianRepository = context.read<TechnicianRepository>();
    return FutureBuilder<AssignedTechnicianProfile>(
      future: technicianRepository.getAssignedTechnicianProfile(
        technicianId: technicianId,
        emergencyRequestId: requestId,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: ListTile(
              leading: CircularProgressIndicator(),
              title: Text('Loading assigned technician details'),
            ),
          );
        }
        if (snapshot.hasError) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Technician details unavailable'),
              subtitle: Text('Unable to load the assigned technician profile.'),
            ),
          );
        }

        final technician = snapshot.data;
        if (technician == null) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Technician details unavailable'),
              subtitle: Text(
                'No technician profile was found for this assignment.',
              ),
            ),
          );
        }

        return Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(
              technician.name.trim().isEmpty
                  ? 'Technician name unavailable'
                  : technician.name,
            ),
            subtitle: Text(
              'Service: $serviceName\n'
              '${technician.phone?.trim().isNotEmpty == true ? technician.phone! : 'Contact information unavailable'}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => AssignedTechnicianProfileScreen(
                  technicianId: technicianId,
                  emergencyRequestId: requestId,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
