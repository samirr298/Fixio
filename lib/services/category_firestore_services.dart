import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fixio/model/service_category_model.dart';
import 'package:flutter/foundation.dart';

class CategoryFirestoreServices {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<ServiceCategory>> getCategories() async {
    debugPrint('1. Fetching categories from Firestore');

    final snapshot = await _firestore
        .collection('service_categories')
        .get();

    debugPrint('2. Documents found: ${snapshot.docs.length}');

    return snapshot.docs.map((doc) {
      debugPrint('3. Document data: ${doc.data()}');

      return ServiceCategory.fromMap(
        doc.id,
        doc.data(),
      );
    }).toList();
  }

  Future<String> addCategory(ServiceCategory category) async {
    debugPrint('1. Starting Firestore add');

    final docRef = _firestore
        .collection('service_categories')
        .doc();

    debugPrint('2. Document reference created');

    await docRef.set(category.toMap());

    debugPrint('3. Category successfully saved');

    return docRef.id;
  }
}
