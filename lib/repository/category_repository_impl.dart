import '../model/service_category_model.dart';
import '../services/category_firestore_services.dart';
import 'category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  final CategoryFirestoreServices _categoryFirestoreService;

  CategoryRepositoryImpl(this._categoryFirestoreService);

  @override
  Future<List<ServiceCategory>> getCategories() async {
    return await _categoryFirestoreService.getCategories();
  }
  @override
  Future<String> addCategory(ServiceCategory category) async {
    return await _categoryFirestoreService.addCategory(category);
  }
}