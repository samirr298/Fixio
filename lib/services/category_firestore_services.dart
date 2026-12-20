import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fixio/model/service_category_model.dart';
import 'package:flutter/foundation.dart';

class CategoryFirestoreServices {
  final FirebaseFirestore _firestore;

  CategoryFirestoreServices({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<ServiceCategory>> getCategories() async {
    debugPrint('1. Fetching categories from Firestore');

    final snapshot = await _firestore.collection('service_categories').get();

    debugPrint('2. Documents found: ${snapshot.docs.length}');

    final categories = snapshot.docs.map((doc) {
      return ServiceCategory.fromMap(doc.id, doc.data());
    });
    return ServiceCategory.deduplicateByTitle(categories);
  }

  Future<String> addCategory(ServiceCategory category) async {
    final title = category.title.trim();
    final normalizedTitle = ServiceCategory.normalizeTitle(title);
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(
        category.title,
        'category.title',
        'Category title cannot be empty',
      );
    }

    final categories = _firestore.collection('service_categories');
    final existingCategories = await categories.get();
    final hasDuplicate = existingCategories.docs.any((document) {
      final existingTitle = document.data()['title'];
      return existingTitle is String &&
          ServiceCategory.normalizeTitle(existingTitle) == normalizedTitle;
    });
    if (hasDuplicate) {
      throw StateError('A category with this title already exists.');
    }

    final docRef = categories.doc();

    await docRef.set(
      ServiceCategory(
        id: docRef.id,
        title: title,
        icon: category.icon,
        subServices: category.subServices,
        isPopular: category.isPopular,
      ).toMap(),
    );

    return docRef.id;
  }
}
