import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/emergency_request_model.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../booking/customer_additional_charge_card.dart';
import '../rating/rate_emergency_service_screen.dart';
import '../../widgets/common/pricing_breakdown_card.dart';
import 'contact_emergency_technician_screen.dart';
import 'escalate_delayed_request_screen.dart';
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
        AdditionalChargeRequestsPanel(
          emergencyRequestId: request.id,
          baseAmountNpr: request.estimatedCostNpr,
          currentUserId: request.customerId,
        ),
        if (request.status.toLowerCase() == 'completed' &&
            request.assignedTechnicianId != null &&
            !request.isRated)
          _FeatureButton(
            icon: Icons.star_outline_rounded,
            label: 'Rate completed service',
            onPressed: () => _open(
              context,
              RateEmergencyServiceScreen(
                orderId: request.id,
                technicianId: request.assignedTechnicianId!,
                technicianName: 'Assigned technician',
                serviceTitle: request.category,
              ),
            ),
          ),
        if (request.isRated)
          ListTile(
            leading: const Icon(
              Icons.rate_review_outlined,
              color: Color(0xFF2563EB),
            ),
            title: const Text('Review submitted'),
            subtitle: Text(
              request.rating == null
                  ? 'Your review is private while awaiting moderation.'
                  : 'Your rating: ${request.rating} out of 5 · awaiting moderation.',
            ),
            trailing: request.assignedTechnicianId == null
                ? null
                : const Icon(Icons.chevron_right),
            onTap: request.assignedTechnicianId == null
                ? null
                : () => _open(
                    context,
                    RateEmergencyServiceScreen(
                      orderId: request.id,
                      technicianId: request.assignedTechnicianId!,
                      technicianName: 'Assigned technician',
                      serviceTitle: request.category,
                      readOnly: true,
                    ),
                  ),
          ),
        if (const {
          'pending',
          'assigned',
          'accepted',
          'en_route',
          'arrived',
          'in_progress',
        }.contains(request.status.toLowerCase()))
          if (request.escalationStatus == 'open')
            const ListTile(
              leading: Icon(Icons.support_agent, color: Color(0xFF2563EB)),
              title: Text('Escalation sent to emergency support'),
              subtitle: Text(
                'No response time has been specified. Check this request for updates.',
              ),
            )
          else
            _FeatureButton(
              icon: Icons.report_problem_outlined,
              label: 'Escalate a delayed or unresponsive request',
              onPressed: () => _open(
                context,
                EscalateDelayedRequestScreen(
                  orderId: request.id,
                  technicianName: request.assignedTechnicianId == null
                      ? 'No technician assigned'
                      : 'Assigned technician',
                  serviceTitle: request.category,
                  currentStatus: request.status,
                ),
              ),
            ),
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
                    _emergencyDispatchStatusLabel(request.dispatchStatus!),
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
              if (cost == null &&
                  request.status.toLowerCase() != 'pending_price_confirmation')
                const ListTile(
                  leading: Icon(Icons.payments_outlined),
                  title: Text('Approximate service estimate'),
                  subtitle: Text('Not provided'),
                ),
            ],
          ),
        ),
        if (request.status.toLowerCase() == 'pending_price_confirmation')
          _EmergencyPriceConfirmationCard(request: request),
        const SizedBox(height: 8),
        const Text(
          'Emergency pricing uses trusted technician rates and active platform rules. Any additional work requires your approval.',
          style: TextStyle(color: Colors.black54),
        ),
        if (request.estimatedCostNpr != null)
          PricingBreakdownCard(
            snapshot: request.pricingSnapshot,
            fallbackNpr: request.estimatedCostNpr,
            title: 'Approximate service estimate',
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
        if (request.assignedTechnicianId != null) ...[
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
        ],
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

String _emergencyDispatchStatusLabel(String status) => switch (status) {
  'no_eligible_technician' =>
    'No eligible technician is currently available nearby.',
  'unsupported_category' => 'This category is not supported for dispatch.',
  'price_confirmation_required' => 'A revised estimate needs your approval.',
  'customer_declined_price' => 'You declined the proposed estimate. Dispatch is checking other eligible technicians.',
  'invalid_pricing_quote' => 'This pricing estimate expired or did not match the request. Request a new estimate.',
  _ => status,
};

class _EmergencyPriceConfirmationCard extends StatelessWidget {
  const _EmergencyPriceConfirmationCard({required this.request});

  final EmergencyRequestModel request;

  @override
  Widget build(BuildContext context) {
    final snapshot = request.pendingPricingSnapshot;
    final totalPaisa = snapshot?['totalPaisa'];
    final totalNpr = totalPaisa is num ? totalPaisa / 100 : null;
    final range = request.pendingPricingQuoteRangePaisa;
    final minimumPaisa = range?['minimumPaisa'];
    final maximumPaisa = range?['maximumPaisa'];

    return Consumer<EmergencyViewModel>(
      builder: (context, viewModel, _) => Card(
        color: Theme.of(context).colorScheme.errorContainer
            .withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Review updated emergency price',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'The assigned technician’s estimate is outside the range shown before you submitted the request. Review the estimate before continuing.',
              ),
              if (minimumPaisa is num && maximumPaisa is num) ...[
                const SizedBox(height: 8),
                Text(
                  'Earlier estimate: NPR ${(minimumPaisa / 100).toStringAsFixed(2)} – ${(maximumPaisa / 100).toStringAsFixed(2)}',
                ),
              ],
              if (snapshot != null)
                PricingBreakdownCard(
                  snapshot: snapshot,
                  fallbackNpr: totalNpr?.toDouble(),
                  title: 'Proposed service estimate',
                ),
              if (viewModel.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  viewModel.errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: viewModel.isRespondingToPriceConfirmation
                          ? null
                          : () => _respond(context, viewModel, 'decline'),
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: viewModel.isRespondingToPriceConfirmation
                          ? null
                          : () => _respond(context, viewModel, 'accept'),
                      child: viewModel.isRespondingToPriceConfirmation
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Accept price'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _respond(
    BuildContext context,
    EmergencyViewModel viewModel,
    String decision,
  ) async {
    final result = await viewModel.respondToEmergencyPriceConfirmation(
      requestId: request.id,
      decision: decision,
    );
    if (!context.mounted) return;
    final message = result == 'assigned'
        ? 'Updated price accepted and technician assigned.'
        : result == 'declined'
        ? 'Updated price declined. The request will be offered to another eligible technician.'
        : result == 'price_changed'
        ? 'The estimate changed. Review the updated amount before deciding.'
        : viewModel.errorMessage ?? 'Unable to save your price decision.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
