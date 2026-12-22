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
}
