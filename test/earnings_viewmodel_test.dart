import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/services/earnings_firestore_service.dart';
import 'package:fixio/viewmodel/earnings_viewmodel.dart';

void main() {
  test(
    'loading empty earnings does not create sample payment records',
    () async {
      final firestore = FakeFirebaseFirestore();
      final viewModel = EarningsViewModel(
        earningsService: EarningsFirestoreService(firestore: firestore),
      );

      await viewModel.loadEarnings('tech-1');

      expect(viewModel.allRecords, isEmpty);
      expect(viewModel.errorMessage, isNull);
      expect((await firestore.collection('payments').get()).docs, isEmpty);
      viewModel.dispose();
    },
  );

  test(
    'includes confirmed cash in totals but keeps pending amounts separate',
    () async {
      final firestore = FakeFirebaseFirestore();
      final now = DateTime.now();
      await firestore.collection('payments').doc('confirmed-cash').set({
        'technicianId': 'tech-1',
        'bookingId': 'booking-1',
        'grossAmount': 500,
        'platformFee': 0,
        'netAmount': 500,
        'paymentStatus': 'cash_confirmed',
        'paymentMethod': 'Cash on Completion',
        'completedAt': now,
      });
      await firestore.collection('payments').doc('pending-cash').set({
        'technicianId': 'tech-1',
        'bookingId': 'booking-2',
        'grossAmount': 250,
        'platformFee': 0,
        'netAmount': 250,
        'paymentStatus': 'pending',
        'paymentMethod': 'Cash on Completion',
        'completedAt': now,
      });
      final viewModel = EarningsViewModel(
        earningsService: EarningsFirestoreService(firestore: firestore),
      );

      await viewModel.loadEarnings('tech-1');

      expect(viewModel.totalGrossEarnings, 500);
      expect(viewModel.totalNetEarnings, 500);
      expect(viewModel.totalPendingEarnings, 250);
      expect(viewModel.completedJobsCount, 1);
      viewModel.dispose();
    },
  );
}
