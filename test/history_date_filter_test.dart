import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/view/booking/history_date_filter.dart';

void main() {
  group('history date filtering', () {
    test('matches timestamps on the selected calendar day', () {
      final selectedDate = DateTime(2026, 12, 22);

      expect(
        isOnHistoryDate(DateTime(2026, 12, 22, 23, 59), selectedDate),
        isTrue,
      );
      expect(
        isOnHistoryDate(DateTime(2026, 12, 21, 23, 59), selectedDate),
        isFalse,
      );
    });

    test('excludes records without a date', () {
      expect(isOnHistoryDate(null, DateTime(2026, 12, 22)), isFalse);
    });

    test('normalizes selected dates to local calendar day', () {
      expect(
        historyDateOnly(DateTime(2026, 12, 22, 15, 30)),
        DateTime(2026, 12, 22),
      );
    });
  });
}
