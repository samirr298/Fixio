import 'package:flutter/material.dart';

DateTime historyDateOnly(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool isOnHistoryDate(DateTime? date, DateTime selectedDate) {
  if (date == null) return false;
  final day = historyDateOnly(date);
  final selected = historyDateOnly(selectedDate);
  return day == selected;
}

class HistoryDateFilter extends StatelessWidget {
  const HistoryDateFilter({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;

  Future<void> _selectDate(BuildContext context) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null) onDateChanged(historyDateOnly(selected));
  }

  @override
  Widget build(BuildContext context) {
    final today = historyDateOnly(DateTime.now());
    final isToday = historyDateOnly(selectedDate) == today;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _selectDate(context),
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(
                MaterialLocalizations.of(context)
                    .formatMediumDate(selectedDate),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!isToday)
            TextButton(
              onPressed: () => onDateChanged(today),
              child: const Text('Today'),
            ),
        ],
      ),
    );
  }
}
