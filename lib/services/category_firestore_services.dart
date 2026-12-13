import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fixio/model/service_category_model.dart';

class CategoryFirestoreServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<ServiceCategory>> getCategories() async {
    print('1. Fetching categories from Firestore');

    final snapshot = await _firestore
        .collection('service_categories')
        .get();

    print('2. Documents found: ${snapshot.docs.length}');

    return snapshot.docs.map((doc) {
      print('3. Document data: ${doc.data()}');

      return ServiceCategory.fromMap(
        doc.id,
        doc.data(),
      );
    }).toList();
  }
  Future<String> addCategory(ServiceCategory category) async {
    print('1. Starting Firestore add');

    final docRef = _firestore
        .collection('service_categories')
        .doc();

    print('2. Document reference created');

    await docRef.set(category.toMap());

    print('3. Category successfully saved');

    return docRef.id;
  }
}