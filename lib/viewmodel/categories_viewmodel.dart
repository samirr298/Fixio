import 'package:flutter/material.dart';

import '../model/service_category_model.dart';
import '../repository/category_repository.dart';
import '../repository/category_repository_impl.dart';
import '../services/category_firestore_services.dart';

class CategoryViewModel extends ChangeNotifier {
  final CategoryRepository _categoryRepository;

  CategoryViewModel({CategoryRepository? categoryRepository})
    : _categoryRepository =
          categoryRepository ??
          CategoryRepositoryImpl(CategoryFirestoreServices());

  List<ServiceCategory> categories = [];

  bool isLoading = false;
  bool isAddingCategory = false;

  String? errorMessage;

  Future<void> loadCategories() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      categories = ServiceCategory.deduplicateByTitle(
        await _categoryRepository.getCategories(),
      );
    } catch (e) {
      errorMessage = 'Unable to load categories. Please try again.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addCategory(ServiceCategory category) async {
    isAddingCategory = true;
    errorMessage = null;
    notifyListeners();

    try {
      final categoryId = await _categoryRepository.addCategory(category);

      final savedCategory = ServiceCategory(
        id: categoryId,
        title: category.title,
        icon: category.icon,
        subServices: category.subServices,
        isPopular: category.isPopular,
      );

      categories = ServiceCategory.deduplicateByTitle([
        ...categories,
        savedCategory,
      ]);

      return true;
    } catch (e) {
      debugPrint('ADD CATEGORY ERROR: $e');

      errorMessage = e is StateError
          ? e.message.toString()
          : 'Unable to add category. Please try again.';
      return false;
    } finally {
      isAddingCategory = false;
      notifyListeners();
    }
  }
}
