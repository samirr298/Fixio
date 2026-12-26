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

  static const _stages = [
    'Requested',
    'Accepted',
    'In progress',
    'Technician completed',
    'Customer confirmed',
  ];

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status.trim().toLowerCase();
    if (normalizedStatus == 'cancelled') {
      return const _TerminalNotice(
        label: 'Booking cancelled',
        color: Color(0xFFB91C1C),
      );
    }
    if (normalizedStatus == 'disputed') {
      return const _TerminalNotice(
        label: 'Customer reported a problem; follow-up is needed',
        color: Color(0xFFB45309),
      );
    }

    final currentStage = switch (normalizedStatus) {
      'completed' => 4,
      'completion_pending_customer' => 3,
      'in_progress' => 2,
      'accepted' || 'confirmed' || 'en_route' || 'arrived' => 1,
      _ => 0,
    };
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Booking progress',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < _stages.length; index++)
              _ProgressStage(
                label: _stages[index],
                isComplete: index < currentStage,
                isCurrent: index == currentStage,
                isCompleteOverride:
                    index == 3 && technicianCompleted ||
                    index == 4 && customerCompleted,
                isLast: index == _stages.length - 1,
              ),
            if (normalizedStatus == 'completion_pending_customer')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Waiting for the customer to confirm or report a problem.',
                  style: TextStyle(color: Color(0xFF475569), fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgressStage extends StatelessWidget {
  const _ProgressStage({
    required this.label,
    required this.isComplete,
    required this.isCurrent,
    required this.isCompleteOverride,
    required this.isLast,
  });

  final String label;
  final bool isComplete;
  final bool isCurrent;
  final bool isCompleteOverride;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final complete = isComplete || isCompleteOverride;
    final color = complete || isCurrent
        ? const Color(0xFF15803D)
        : const Color(0xFF94A3B8);
    return SizedBox(
      height: isLast ? 34 : 42,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Align(
              alignment: Alignment.topCenter,
              child: Icon(
                complete
                    ? Icons.check_circle
                    : isCurrent
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 19,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TerminalNotice extends StatelessWidget {
  const _TerminalNotice({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        Icon(Icons.info_outline, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
