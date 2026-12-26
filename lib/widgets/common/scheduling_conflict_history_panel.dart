import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/scheduling_conflict_model.dart';
import '../../viewmodel/booking_viewmodel.dart';

class SchedulingConflictHistoryPanel extends StatelessWidget {
  const SchedulingConflictHistoryPanel({
    super.key,
    required this.bookingId,
    required this.participantId,
    required this.isTechnician,
  });

  final String bookingId;
  final String participantId;
  final bool isTechnician;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<SchedulingConflictModel>>(
        stream: context.read<BookingViewModel>().watchSchedulingConflicts(
          bookingId,
          participantId: participantId,
          isTechnician: isTechnician,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Unable to load scheduling history.',
                style: TextStyle(color: Color(0xFFB91C1C)),
              ),
            );
          }
          final conflicts = snapshot.data ?? const <SchedulingConflictModel>[];
          if (conflicts.isEmpty) return const SizedBox.shrink();
          return Card(
            margin: const EdgeInsets.only(top: 12),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Scheduling history',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  for (final conflict in conflicts)
                    _ConflictHistoryEntry(conflict: conflict),
                ],
              ),
            ),
          );
        },
      );
}

class _ConflictHistoryEntry extends StatelessWidget {
  const _ConflictHistoryEntry({required this.conflict});

  final SchedulingConflictModel conflict;

  @override
  Widget build(BuildContext context) {
    final status = conflict.status.trim().replaceAll('_', ' ');
    final date = conflict.createdAt;
    final createdLabel = date == null
        ? 'Date unavailable'
        : MaterialLocalizations.of(context).formatMediumDate(date.toLocal());
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${status.isEmpty ? 'Status unavailable' : status} • $createdLabel',
            style: const TextStyle(
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
          ),
          if (conflict.reason.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(conflict.reason),
            ),
          if (conflict.proposedDateKey != null && conflict.proposedTime != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                'Proposed time: ${conflict.proposedDateKey} at '
                '${conflict.proposedTime}',
              ),
            ),
          const Divider(height: 18),
        ],
      ),
    );
  }
}
