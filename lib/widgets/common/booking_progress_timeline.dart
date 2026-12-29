import 'package:flutter/material.dart';

class BookingProgressTimeline extends StatelessWidget {
  const BookingProgressTimeline({
    super.key,
    required this.status,
    required this.technicianCompleted,
    required this.customerCompleted,
  });

  final String status;
  final bool technicianCompleted;
  final bool customerCompleted;

  static const _stages = ['Requested', 'Accepted', 'Started', 'Complete'];

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.trim().toLowerCase();
    if (normalizedStatus == 'cancelled') {
      return const _TerminalNotice(
        label: 'Booking cancelled',
        icon: Icons.cancel_outlined,
      );
    }
    if (normalizedStatus == 'disputed') {
      return const _TerminalNotice(
        label: 'Customer reported a problem; follow-up is needed',
        icon: Icons.report_problem_outlined,
      );
    }

    final currentStage = switch (normalizedStatus) {
      'completed' => 3,
      'completion_pending_customer' => 2,
      'in_progress' => 2,
      'accepted' || 'confirmed' || 'en_route' || 'arrived' => 1,
      _ => 0,
    };
    final theme = Theme.of(context);
    final activeColor = theme.colorScheme.primary;
    final complete = normalizedStatus == 'completed' || customerCompleted;
    final stageLabel = complete
        ? _stages.last
        : normalizedStatus == 'completion_pending_customer'
        ? 'Awaiting customer confirmation'
        : _stages[currentStage];

    return Semantics(
      label: 'Booking progress. $stageLabel.',
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Booking progress',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (var index = 0; index < _stages.length; index++)
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              if (index > 0)
                                Expanded(
                                  child: Container(
                                    height: 2,
                                    color: index <= currentStage
                                        ? activeColor
                                        : theme.colorScheme.outlineVariant,
                                  ),
                                ),
                              _ProgressStep(
                                label: _stages[index],
                                active: index <= currentStage,
                                complete:
                                    index < currentStage ||
                                    index == 2 && technicianCompleted ||
                                    index == 3 &&
                                        (customerCompleted ||
                                            normalizedStatus == 'completed'),
                                current: index == currentStage && !complete,
                              ),
                              if (index < _stages.length - 1)
                                Expanded(
                                  child: Container(
                                    height: 2,
                                    color: index < currentStage
                                        ? activeColor
                                        : theme.colorScheme.outlineVariant,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _stages[index],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: index <= currentStage
                                  ? activeColor
                                  : theme.colorScheme.onSurfaceVariant,
                              fontWeight: index == currentStage && !complete
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (normalizedStatus == 'completion_pending_customer')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Waiting for you to confirm the completed work or report a problem.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressStep extends StatelessWidget {
  const _ProgressStep({
    required this.label,
    required this.active,
    required this.complete,
    required this.current,
  });

  final String label;
  final bool active;
  final bool complete;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = active
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: label,
      child: Icon(
        complete
            ? Icons.check_circle
            : current
            ? Icons.radio_button_checked
            : Icons.radio_button_unchecked,
        size: 20,
        color: color,
      ),
    );
  }
}

class _TerminalNotice extends StatelessWidget {
  const _TerminalNotice({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
