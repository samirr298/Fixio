import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/service_category_model.dart';
import 'package:fixio/services/category_firestore_services.dart';

void main() {
  test(
    'category reads merge duplicate titles and unique sub-services',
    () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('service_categories').doc('plumbing-one').set({
        'title': 'Plumbing',
        'icon': 'plumbing',
        'subServices': ['Pipe Repair', 'Drain Cleaning'],
        'isPopular': false,
      });
      await firestore.collection('service_categories').doc('plumbing-two').set({
        'title': ' plumbing ',
        'icon': 'bolt',
        'subServices': ['pipe repair', 'Fixture Installation'],
        'isPopular': true,
      });

      final categories = await CategoryFirestoreServices(firestore: firestore)
          .getCategories();

      expect(categories, hasLength(1));
      expect(categories.single.title.trim().toLowerCase(), 'plumbing');
      expect(categories.single.subServices, hasLength(3));
      expect(
        categories.single.subServices
            .map(ServiceCategory.normalizeTitle)
            .toSet(),
        {'pipe repair', 'drain cleaning', 'fixture installation'},
      );
      expect(categories.single.isPopular, isTrue);
    },
  );

  test(
    'adding a category with an existing title writes no duplicate',
    () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('service_categories').doc('plumbing-one').set({
        'title': 'Plumbing',
        'icon': 'plumbing',
        'subServices': <String>[],
        'isPopular': false,
      });

      final service = CategoryFirestoreServices(firestore: firestore);
      await expectLater(
        service.addCategory(
          ServiceCategory(
            id: '',
            title: '  PLUMBING  ',
            icon: 'plumbing',
            subServices: const [],
            isPopular: false,
          ),
        ),
        throwsA(isA<StateError>()),
      );

      final documents = await firestore.collection('service_categories').get();
      expect(documents.docs, hasLength(1));
    },
  );

  test('adding a new category still creates a Firestore document', () async {
    final firestore = FakeFirebaseFirestore();
    final service = CategoryFirestoreServices(firestore: firestore);

    final id = await service.addCategory(
      ServiceCategory(
        id: '',
        title: 'Heating & AC',
        icon: 'ac_unit',
        subServices: const ['AC repair'],
        isPopular: false,
      ),
    );

    final document = await firestore
        .collection('service_categories')
        .doc(id)
        .get();
    expect(document.exists, isTrue);
    expect(document.data()?['title'], 'Heating & AC');
  });
}
