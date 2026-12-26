import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../viewmodel/emergency_viewmodel.dart';

typedef EmergencyRequestBuilder = Widget Function(
  BuildContext context,
  EmergencyRequestModel request,
);

class EmergencyRequestStream extends StatefulWidget {
  final String requestId;
  final EmergencyRequestBuilder builder;

  const EmergencyRequestStream({
    super.key,
    required this.requestId,
    required this.builder,
  });

  @override
  State<EmergencyRequestStream> createState() => _EmergencyRequestStreamState();
}

class _EmergencyRequestStreamState extends State<EmergencyRequestStream> {
  late Stream<EmergencyRequestModel?> _requestStream;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant EmergencyRequestStream oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestId != widget.requestId) _subscribe();
  }

  void _subscribe() {
    try {
      _requestStream = context
          .read<EmergencyViewModel>()
          .watchCustomerEmergencyRequest(widget.requestId);
    } catch (error, stackTrace) {
      _requestStream = Stream.error(error, stackTrace);
    }
  }

  void _retry() {
    setState(_subscribe);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<EmergencyRequestModel?>(
      stream: _requestStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Unable to load this emergency request. Check your connection and try again.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  TextButton(onPressed: _retry, child: const Text('Try again')),
                ],
              ),
            ),
          );
        }

        final request = snapshot.data;
        if (request == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'This emergency request is unavailable or could not be found.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return widget.builder(context, request);
      },
    );
  }
}

String emergencyStatusLabel(String status) {
  switch (status.trim().toLowerCase()) {
    case 'pending':
      return 'Awaiting technician';
    case 'pending_price_confirmation':
      return 'Price change needs your approval';
    case 'assigned':
      return 'Technician assigned';
    case 'accepted':
      return 'Technician accepted the request';
    case 'en_route':
    case 'en route':
      return 'Technician en route';
    case 'arrived':
      return 'Technician arrived';
    case 'completed':
      return 'Completed';
    case 'cancelled':
      return 'Cancelled';
    default:
      return status.trim().isEmpty ? 'Status unavailable' : status;
  }
}

String emergencyTimestampLabel(BuildContext context, DateTime? timestamp) {
  if (timestamp == null) return 'Not provided';
  final local = timestamp.toLocal();
  final time = TimeOfDay.fromDateTime(local);
  return '${MaterialLocalizations.of(context).formatMediumDate(local)} at '
      '${MaterialLocalizations.of(context).formatTimeOfDay(time)}';
}
