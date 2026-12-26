import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class PricingBreakdownCard extends StatelessWidget {
  const PricingBreakdownCard({
    super.key,
    this.snapshot,
    this.fallbackNpr,
    this.title = 'Estimated service price',
  });

  final Map<String, dynamic>? snapshot;
  final double? fallbackNpr;
  final String title;

  static String _formatPaisa(num paisa) {
    final value = paisa.abs();
    final npr = value / 100;
    final decimals = value % 100 == 0 ? 0 : 2;
    return '${paisa < 0 ? '−' : ''}NPR ${npr.toStringAsFixed(decimals)}';
  }

  @override
  Widget build(BuildContext context) {
    final data = snapshot;
    final totalPaisa = data?['totalPaisa'];
    final components = data?['components'];
    final rows = components is List
        ? components.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : const <Map<String, dynamic>>[];
    if ((totalPaisa is! num || !totalPaisa.isFinite) &&
        (fallbackNpr == null || !fallbackNpr!.isFinite)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            if (rows.isEmpty && fallbackNpr != null)
              _PriceRow(
                label: 'Current estimate',
                value: 'NPR ${fallbackNpr!.toStringAsFixed(2)}',
                emphasized: true,
              ),
            for (final row in rows)
              if (row['label'] is String && row['amountPaisa'] is num)
                _PriceRow(
                  label: row['label'] as String,
                  value: _formatPaisa(row['amountPaisa'] as num),
                ),
            if (totalPaisa is num && totalPaisa.isFinite) ...[
              const Divider(height: 20),
              _PriceRow(
                label: 'Estimated total',
                value: _formatPaisa(totalPaisa),
                emphasized: true,
              ),
            ] else if (fallbackNpr != null && rows.isNotEmpty) ...[
              const Divider(height: 20),
              _PriceRow(
                label: 'Estimated total',
                value: 'NPR ${fallbackNpr!.toStringAsFixed(2)}',
                emphasized: true,
              ),
            ],
            if (data?['distance'] is Map &&
                (data!['distance'] as Map)['method'] ==
                    'straight_line_approximation') ...[
              const SizedBox(height: 8),
              Text(
                'Travel distance is an approximate straight-line estimate.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (data?['customerBudgetPaisa'] is num) ...[
              const SizedBox(height: 8),
              Text(
                'Customer proposed budget: '
                '${_formatPaisa(data!['customerBudgetPaisa'] as num)}'
                '${data['withinBudget'] == true ? ' • Within budget' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Estimate only; final amount may change only through the approved workflow.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style, textAlign: TextAlign.end),
        ],
      ),
    );
  }
}
